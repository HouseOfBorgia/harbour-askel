#ifndef STEPSENSOR_H
#define STEPSENSOR_H

#include <QObject>
#include <QDBusMessage>
#include <QVariantList>
#include <functional>

class QLocalSocket;

/*
 * Minimal client for the sensorfwd (com.nokia.SensorService) step counter
 * plugin, talking plain D-Bus on the system bus:
 *
 *   SensorManager.loadPlugin("stepcountersensor")
 *   SensorManager.requestSensor("stepcountersensor", pid)  -> session id
 *   StepCounterSensor.setStandbyOverride(session, true)
 *   StepCounterSensor.start(session)
 *   StepCounterSensor.steps()                              -> cumulative count
 *
 * sensorfwd also requires every session to connect to its data socket
 * (/run/sensord.sock) and send the session id within ~10 s, otherwise the
 * session is dropped and the sensor stops. We connect, then discard the
 * stream and keep reading the value over D-Bus.
 *
 * The hardware counter is cumulative, so StepTracker turns readings into
 * per-day / per-hour deltas.
 */
class StepSensor : public QObject
{
    Q_OBJECT
public:
    enum State { Stopped, Starting, Running, Failed };
    Q_ENUM(State)

    explicit StepSensor(QObject *parent = nullptr);
    ~StepSensor() override;

    State state() const { return m_state; }
    QString lastError() const { return m_error; }
    int sessionId() const { return m_session; }
    QString replySignature() const { return m_signature; }
    quint64 lastRaw() const { return m_lastRaw; }
    quint64 lastTimestamp() const { return m_lastTimestamp; }

public slots:
    void start();
    void stop();
    void poll();

signals:
    void stateChanged();
    void stepsRead(quint64 raw, quint64 timestamp);
    void diagnosticsChanged();

private:
    void setState(State state, const QString &error = QString());
    void asyncCall(const QString &path, const QString &interface,
                   const QString &method, const QVariantList &args,
                   std::function<void(const QDBusMessage &)> onReply,
                   bool failOnError = true);
    void releaseSession(bool blocking);
    void connectSocket();
    void onSocketLost();

    State m_state = Stopped;
    QString m_error;
    int m_session = -1;
    QString m_signature;
    quint64 m_lastRaw = 0;
    quint64 m_lastTimestamp = 0;
    bool m_pollPending = false;
    QLocalSocket *m_socket = nullptr;
};

#endif // STEPSENSOR_H
