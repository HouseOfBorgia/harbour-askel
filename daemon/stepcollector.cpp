#include "stepcollector.h"

#include <QDBusConnection>
#include <QDBusReply>
#include <QDebug>
#include <QFileInfo>
#include <QSettings>

#include <sensormanagerinterface.h>
#include <stepcountersensor_i.h>
#include <datatypes/unsigned.h>
#include <datatypes/utils.h>

namespace {
const QString Service = QStringLiteral("com.nokia.SensorService");
const QString SensorId = QStringLiteral("stepcountersensor");

const int RetryMs = 5 * 60 * 1000;       // retry a failed sensor every 5 min
const int HeartbeatMs = 5 * 60 * 1000;   // tell the app we are alive
const int ReconnectDelayMs = 3000;       // after sensorfwd (re)appears
const quint64 MaxEventAgeUs = 48ull * 3600 * 1000000;  // trust timestamps up to 48 h old
const int MaxStepsPerSecond = 4;         // sanity limit for one delta
} // namespace

StepCollector::StepCollector(QObject *parent)
    : QObject(parent)
    , m_watcher(Service, QDBusConnection::systemBus(),
                QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration)
{
    m_retryTimer.setSingleShot(true);
    m_retryTimer.setInterval(RetryMs);
    connect(&m_retryTimer, &QTimer::timeout, this, &StepCollector::connectSensor);

    m_heartbeatTimer.setInterval(HeartbeatMs);
    connect(&m_heartbeatTimer, &QTimer::timeout, this, &StepCollector::heartbeat);

    // QSettings replaces the file on save, so watch the directory as well.
    m_configDebounce.setSingleShot(true);
    m_configDebounce.setInterval(500);
    connect(&m_configDebounce, &QTimer::timeout, this, &StepCollector::applyEnabledSetting);
    connect(&m_configWatcher, &QFileSystemWatcher::fileChanged, &m_configDebounce,
            static_cast<void (QTimer::*)()>(&QTimer::start));
    connect(&m_configWatcher, &QFileSystemWatcher::directoryChanged, &m_configDebounce,
            static_cast<void (QTimer::*)()>(&QTimer::start));

    connect(&m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, [this]() {
        qInfo() << "sensorfwd went away, waiting for it to return";
        disconnectSensor();
        setState(QStringLiteral("starting"), QStringLiteral("Sensor daemon restarting"));
    });
    connect(&m_watcher, &QDBusServiceWatcher::serviceRegistered, this, [this]() {
        if (m_paused)
            return;
        qInfo() << "sensorfwd is back, reconnecting";
        QTimer::singleShot(ReconnectDelayMs, this, &StepCollector::connectSensor);
    });
}

StepCollector::~StepCollector()
{
    disconnectSensor();
}

void StepCollector::start()
{
    if (!m_store.open(QStringLiteral("daemon"))) {
        qCritical() << "cannot open step database";
        return;
    }
    m_store.setMeta(Askel::Meta::Version, QStringLiteral(ASKEL_VERSION));

    const QString lastRaw = m_store.meta(Askel::Meta::LastRaw);
    m_hasLastRaw = !lastRaw.isEmpty();
    m_lastRaw = lastRaw.toULongLong();
    m_lastRawTime = QDateTime::fromString(m_store.meta(Askel::Meta::LastRawTime), Qt::ISODate);

    m_heartbeatTimer.start();
    watchConfig();
    m_paused = !countingEnabled();
    if (m_paused) {
        qInfo() << "counting is switched off in the app";
        setState(QStringLiteral("paused"));
    } else {
        connectSensor();
    }
}

void StepCollector::markStopped()
{
    m_retryTimer.stop();
    disconnectSensor();
    if (m_store.isOpen())
        setState(QStringLiteral("stopped"));
    qInfo() << "stopped";
}

void StepCollector::watchConfig()
{
    const QString file = Askel::configFile();   // also creates the directory
    const QString dir = QFileInfo(file).absolutePath();
    if (!m_configWatcher.directories().contains(dir))
        m_configWatcher.addPath(dir);
    if (QFileInfo::exists(file) && !m_configWatcher.files().contains(file))
        m_configWatcher.addPath(file);
}

bool StepCollector::countingEnabled() const
{
    QSettings settings(Askel::configFile(), QSettings::IniFormat);
    return settings.value(QStringLiteral("counting/enabled"), true).toBool();
}

void StepCollector::applyEnabledSetting()
{
    watchConfig();   // the file may have been replaced
    const bool enabled = countingEnabled();
    if (enabled && m_paused) {
        qInfo() << "counting switched on";
        m_paused = false;
        // Steps walked while switched off are not counted: start a new baseline.
        m_hasLastRaw = false;
        m_lastMeasured = QDateTime();
        m_store.setMeta(Askel::Meta::LastRaw, QString());
        connectSensor();
    } else if (!enabled && !m_paused) {
        qInfo() << "counting switched off";
        m_paused = true;
        m_retryTimer.stop();
        disconnectSensor();
        setState(QStringLiteral("paused"));
    }
}

void StepCollector::setState(const QString &state, const QString &error)
{
    m_store.setMeta(Askel::Meta::State, state);
    m_store.setMeta(Askel::Meta::Error, error);
    heartbeat();
}

void StepCollector::heartbeat()
{
    m_store.setMeta(Askel::Meta::Heartbeat, QDateTime::currentDateTime().toString(Qt::ISODate));
}

void StepCollector::fail(const QString &error)
{
    qWarning() << "step counter unavailable:" << error;
    disconnectSensor();
    setState(QStringLiteral("failed"), error);
    m_retryTimer.start();
}

void StepCollector::connectSensor()
{
    m_retryTimer.stop();
    if (m_paused)
        return;
    disconnectSensor();
    setState(QStringLiteral("starting"));

    SensorManagerInterface &manager = SensorManagerInterface::instance();
    if (!manager.isValid()) {
        fail(QStringLiteral("Sensor daemon (sensorfwd) is not reachable"));
        return;
    }

    QDBusReply<bool> loaded = manager.loadPlugin(SensorId);
    if (!loaded.isValid()) {
        fail(QStringLiteral("loadPlugin failed: %1").arg(loaded.error().message()));
        return;
    }
    if (!loaded.value()) {
        fail(QStringLiteral("Step counter is disabled or missing in sensorfwd"));
        return;
    }

    manager.registerSensorInterface<StepCounterSensorChannelInterface>(SensorId);
    m_iface = StepCounterSensorChannelInterface::interface(SensorId);
    if (!m_iface || !m_iface->isValid()) {
        const QString why = m_iface ? m_iface->errorString() : manager.errorString();
        fail(QStringLiteral("Could not open step counter session: %1").arg(why));
        return;
    }

    // Keep the sensor running while the display is off.
    m_iface->setStandbyOverride(true);
    connect(m_iface, &StepCounterSensorChannelInterface::StepCounterChanged,
            this, &StepCollector::onSteps);
    m_iface->start();

    setState(QStringLiteral("running"));
    qInfo() << "step counter session" << m_iface->sessionId() << "started";

    // Pick up whatever the hub counted while we were not running.
    const Unsigned initial = m_iface->steps();
    handleReading(initial.UnsignedData().value_, initial.UnsignedData().timestamp_);
}

void StepCollector::disconnectSensor()
{
    if (!m_iface)
        return;
    m_iface->disconnect(this);
    if (m_watcher.connection().interface()->isServiceRegistered(Service)) {
        m_iface->stop();
        m_iface->release();
    }
    delete m_iface;
    m_iface = nullptr;
}

void StepCollector::onSteps(const Unsigned &value)
{
    handleReading(value.UnsignedData().value_, value.UnsignedData().timestamp_);
}

int StepCollector::currentGoal() const
{
    // The app owns the goal; read it fresh so new day rows get the current one.
    QSettings settings(Askel::configFile(), QSettings::IniFormat);
    return qBound(500, settings.value(QStringLiteral("goal"), 10000).toInt(), 100000);
}

void StepCollector::handleReading(quint64 raw, quint64 timestamp)
{
    const QDateTime now = QDateTime::currentDateTime();

    // When the event was measured: sensor timestamps are monotonic µs.
    QDateTime when = now;
    const quint64 nowTs = Utils::getTimeStamp();
    if (timestamp > 0 && timestamp <= nowTs && nowTs - timestamp < MaxEventAgeUs)
        when = now.addMSecs(-qint64((nowTs - timestamp) / 1000));

    // A zero before the first real sample must not look like a reset.
    if (raw == 0 && m_hasLastRaw)
        return;

    m_store.setMeta(Askel::Meta::LastEvent, now.toString(Qt::ISODate));

    if (!m_hasLastRaw) {
        qInfo() << "baseline" << raw;
        m_hasLastRaw = true;
    } else {
        const qint64 delta = raw >= m_lastRaw ? qint64(raw - m_lastRaw)
                                              : qint64(raw);   // counter reset (reboot)
        // Allow for the longer of wall time between arrivals and between
        // measurements, so a batch delivered on wake-up is not rejected.
        qint64 elapsed = m_lastRawTime.isValid() ? m_lastRawTime.secsTo(now) : 3600;
        if (m_lastMeasured.isValid())
            elapsed = qMax(elapsed, m_lastMeasured.secsTo(when));
        elapsed = qMax<qint64>(1, elapsed);
        const qint64 limit = qMax<qint64>(200, elapsed * MaxStepsPerSecond);
        if (delta > limit) {
            qWarning() << "implausible jump of" << delta << "steps in" << elapsed << "s, rebaselining";
        } else if (delta > 0) {
            // Never credit steps to before the previous measurement.
            if (m_lastMeasured.isValid() && when < m_lastMeasured)
                when = m_lastMeasured;
            m_store.addSteps(when, int(delta), currentGoal());
        }
    }

    m_lastRaw = raw;
    m_lastRawTime = now;
    m_lastMeasured = when;
    m_store.setMeta(Askel::Meta::LastRaw, QString::number(raw));
    m_store.setMeta(Askel::Meta::LastRawTime, now.toString(Qt::ISODate));
    heartbeat();
}
