#include "stepsensor.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDebug>
#include <QLocalSocket>
#include <QTimer>

namespace {
const QString Service = QStringLiteral("com.nokia.SensorService");
const QString ManagerPath = QStringLiteral("/SensorManager");
const QString ManagerIface = QStringLiteral("local.SensorManager");
const QString SensorId = QStringLiteral("stepcountersensor");
const QString SensorPath = QStringLiteral("/SensorManager/stepcountersensor");
const QString SensorIface = QStringLiteral("local.StepCounterSensor");
const QString SocketPath = QStringLiteral("/run/sensord.sock");
const int ReconnectDelayMs = 5000;

// Collect every numeric field of an arbitrary D-Bus value, depth first.
// The steps() reply is typically a struct (timestamp, value), but a plain
// integer is handled too.
void collectNumbers(const QDBusArgument &arg, QList<quint64> &out)
{
    while (!arg.atEnd()) {
        switch (arg.currentType()) {
        case QDBusArgument::BasicType: {
            const QVariant v = arg.asVariant();
            bool ok = false;
            const qulonglong n = v.toULongLong(&ok);
            if (ok)
                out << n;
            break;
        }
        case QDBusArgument::StructureType:
            arg.beginStructure();
            collectNumbers(arg, out);
            arg.endStructure();
            break;
        case QDBusArgument::ArrayType:
            arg.beginArray();
            collectNumbers(arg, out);
            arg.endArray();
            break;
        case QDBusArgument::VariantType: {
            QDBusVariant dv;
            arg >> dv;
            const QVariant inner = dv.variant();
            if (inner.userType() == qMetaTypeId<QDBusArgument>()) {
                collectNumbers(inner.value<QDBusArgument>(), out);
            } else {
                bool ok = false;
                const qulonglong n = inner.toULongLong(&ok);
                if (ok)
                    out << n;
            }
            break;
        }
        default:
            return; // maps etc. are not expected here
        }
    }
}

bool extractSteps(const QVariant &value, quint64 *steps, quint64 *timestamp)
{
    QList<quint64> numbers;
    if (value.userType() == qMetaTypeId<QDBusArgument>()) {
        collectNumbers(value.value<QDBusArgument>(), numbers);
    } else if (value.userType() == qMetaTypeId<QDBusVariant>()) {
        return extractSteps(value.value<QDBusVariant>().variant(), steps, timestamp);
    } else {
        bool ok = false;
        const qulonglong n = value.toULongLong(&ok);
        if (ok)
            numbers << n;
    }
    if (numbers.isEmpty())
        return false;
    // (timestamp, value[, ...]) -> value is the last field.
    *steps = numbers.last();
    *timestamp = numbers.size() > 1 ? numbers.first() : 0;
    return true;
}
} // namespace

StepSensor::StepSensor(QObject *parent)
    : QObject(parent)
{
}

StepSensor::~StepSensor()
{
    if (m_socket)
        m_socket->disconnect(this);
    releaseSession(true);
}

void StepSensor::connectSocket()
{
    if (!m_socket) {
        m_socket = new QLocalSocket(this);
        connect(m_socket, &QLocalSocket::connected, this, [this]() {
            const qint32 session = m_session;
            m_socket->write(reinterpret_cast<const char *>(&session), sizeof(session));
            m_socket->flush();
        });
        // Sample frames are not needed; the value is read over D-Bus.
        connect(m_socket, &QLocalSocket::readyRead, this, [this]() { m_socket->readAll(); });
        connect(m_socket, &QLocalSocket::disconnected, this, &StepSensor::onSocketLost);
        connect(m_socket,
                static_cast<void (QLocalSocket::*)(QLocalSocket::LocalSocketError)>(&QLocalSocket::error),
                this, [this](QLocalSocket::LocalSocketError) {
            if (m_socket->state() != QLocalSocket::ConnectedState)
                onSocketLost();
        });
    }
    m_socket->abort();
    m_socket->connectToServer(SocketPath, QIODevice::ReadWrite);
}

void StepSensor::onSocketLost()
{
    if (m_state != Running && m_state != Starting)
        return;
    // sensorfwd restarted or dropped us: the session is gone, start over.
    m_session = -1;
    setState(Stopped, tr("Connection to sensor daemon lost, reconnecting"));
    QTimer::singleShot(ReconnectDelayMs, this, [this]() {
        if (m_state == Stopped)
            start();
    });
}

void StepSensor::setState(State state, const QString &error)
{
    if (m_state == state && m_error == error)
        return;
    m_state = state;
    m_error = error;
    if (!error.isEmpty())
        qWarning() << "StepSensor:" << error;
    emit stateChanged();
    emit diagnosticsChanged();
}

void StepSensor::asyncCall(const QString &path, const QString &interface,
                           const QString &method, const QVariantList &args,
                           std::function<void(const QDBusMessage &)> onReply,
                           bool failOnError)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(Service, path, interface, method);
    msg.setArguments(args);
    QDBusPendingCall pending = QDBusConnection::systemBus().asyncCall(msg, 5000);
    auto *watcher = new QDBusPendingCallWatcher(pending, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this,
            [this, method, onReply, failOnError](QDBusPendingCallWatcher *w) {
        const QDBusMessage reply = w->reply();
        w->deleteLater();
        if (reply.type() == QDBusMessage::ErrorMessage) {
            if (failOnError) {
                setState(Failed, QStringLiteral("%1: %2").arg(method, reply.errorMessage()));
                return;
            }
            qWarning() << "StepSensor:" << method << reply.errorMessage();
        }
        onReply(reply);
    });
}

void StepSensor::start()
{
    if (m_state == Starting || m_state == Running)
        return;
    setState(Starting);

    asyncCall(ManagerPath, ManagerIface, QStringLiteral("loadPlugin"), { SensorId },
              [this](const QDBusMessage &reply) {
        if (!reply.arguments().isEmpty() && !reply.arguments().first().toBool()) {
            setState(Failed, tr("Step counter plugin is disabled or missing in sensorfwd"));
            return;
        }
        const qint64 pid = QCoreApplication::applicationPid();
        asyncCall(ManagerPath, ManagerIface, QStringLiteral("requestSensor"),
                  { SensorId, QVariant::fromValue<qint64>(pid) },
                  [this](const QDBusMessage &reply) {
            const int session = reply.arguments().isEmpty() ? -1 : reply.arguments().first().toInt();
            if (session < 0) {
                setState(Failed, tr("Could not open a step counter session"));
                return;
            }
            m_session = session;
            connectSocket();
            // Keep counting while the display is off.
            asyncCall(SensorPath, SensorIface, QStringLiteral("setStandbyOverride"),
                      { m_session, true }, [](const QDBusMessage &) {}, false);
            asyncCall(SensorPath, SensorIface, QStringLiteral("start"), { m_session },
                      [this](const QDBusMessage &) {
                setState(Running);
                poll();
            });
        });
    });
}

void StepSensor::stop()
{
    setState(Stopped);       // before closing so onSocketLost() ignores it
    if (m_socket) {
        m_socket->disconnect(this);
        m_socket->deleteLater();
        m_socket = nullptr;
    }
    releaseSession(false);
}

void StepSensor::releaseSession(bool blocking)
{
    if (m_session < 0)
        return;
    const qint64 pid = QCoreApplication::applicationPid();
    QDBusMessage stopMsg = QDBusMessage::createMethodCall(Service, SensorPath, SensorIface,
                                                          QStringLiteral("stop"));
    stopMsg.setArguments({ m_session });
    QDBusMessage releaseMsg = QDBusMessage::createMethodCall(Service, ManagerPath, ManagerIface,
                                                             QStringLiteral("releaseSensor"));
    releaseMsg.setArguments({ SensorId, m_session, QVariant::fromValue<qint64>(pid) });
    if (blocking) {
        QDBusConnection::systemBus().call(stopMsg, QDBus::Block, 1000);
        QDBusConnection::systemBus().call(releaseMsg, QDBus::Block, 1000);
    } else {
        QDBusConnection::systemBus().asyncCall(stopMsg);
        QDBusConnection::systemBus().asyncCall(releaseMsg);
    }
    m_session = -1;
}

void StepSensor::poll()
{
    if (m_state != Running || m_pollPending)
        return;
    m_pollPending = true;
    asyncCall(SensorPath, SensorIface, QStringLiteral("steps"), {},
              [this](const QDBusMessage &reply) {
        m_pollPending = false;
        if (reply.type() == QDBusMessage::ErrorMessage) {
            m_error = reply.errorMessage();
            emit diagnosticsChanged();
            return;
        }
        if (reply.arguments().isEmpty())
            return;
        m_signature = reply.signature();
        quint64 steps = 0, timestamp = 0;
        if (!extractSteps(reply.arguments().first(), &steps, &timestamp)) {
            qWarning() << "StepSensor: could not parse steps reply, signature" << m_signature;
            emit diagnosticsChanged();
            return;
        }
        m_lastRaw = steps;
        m_lastTimestamp = timestamp;
        emit diagnosticsChanged();
        emit stepsRead(steps, timestamp);
    }, false);
}
