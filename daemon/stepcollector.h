#ifndef STEPCOLLECTOR_H
#define STEPCOLLECTOR_H

#include <QDateTime>
#include <QDBusServiceWatcher>
#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>

#include "stepstore.h"

class StepCounterSensorChannelInterface;
class Unsigned;

/*
 * Keeps a sensorfwd step counter session open for the whole user session and
 * turns the cumulative hardware count into per-day / per-hour steps.
 *
 * The phone's sensor hub counts while the CPU sleeps and delivers batched
 * events on wake-up. Every event carries a monotonic timestamp, which is used
 * to credit steps to the hour they were taken rather than when they arrived.
 *
 * The app can switch counting off ("counting/enabled" in its config file);
 * the daemon then releases the sensor and idles until it is switched on.
 */
class StepCollector : public QObject
{
    Q_OBJECT
public:
    explicit StepCollector(QObject *parent = nullptr);
    ~StepCollector() override;

    void start();
    void markStopped();   // on clean exit

private:
    void connectSensor();
    void applyEnabledSetting();
    bool countingEnabled() const;
    void watchConfig();
    void disconnectSensor();
    void fail(const QString &error);
    void setState(const QString &state, const QString &error = QString());
    void onSteps(const Unsigned &value);
    void handleReading(quint64 raw, quint64 timestamp);
    void heartbeat();
    int currentGoal() const;

    Askel::StepStore m_store;
    StepCounterSensorChannelInterface *m_iface = nullptr;
    QDBusServiceWatcher m_watcher;
    QTimer m_retryTimer;
    QTimer m_heartbeatTimer;
    QFileSystemWatcher m_configWatcher;
    QTimer m_configDebounce;
    bool m_paused = false;

    bool m_hasLastRaw = false;
    quint64 m_lastRaw = 0;
    QDateTime m_lastRawTime;    // when the previous reading arrived
    QDateTime m_lastMeasured;   // when the previous reading was measured
};

#endif // STEPCOLLECTOR_H
