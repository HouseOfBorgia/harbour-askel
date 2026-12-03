#ifndef STEPTRACKER_H
#define STEPTRACKER_H

#include <QDate>
#include <QDateTime>
#include <QObject>
#include <QSettings>
#include <QSqlDatabase>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

#include "stepstore.h"

class StepTracker : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int todaySteps READ todaySteps NOTIFY todayChanged)
    Q_PROPERTY(QVariantList todayHourly READ todayHourly NOTIFY todayChanged)
    Q_PROPERTY(QString todayKey READ todayKey NOTIFY todayChanged)
    Q_PROPERTY(int goal READ goal WRITE setGoal NOTIFY goalChanged)
    Q_PROPERTY(int streak READ streak NOTIFY historyChanged)
    Q_PROPERTY(int strideCm READ strideCm NOTIFY settingsChanged)                 // effective
    Q_PROPERTY(int strideSource READ strideSource WRITE setStrideSource NOTIFY settingsChanged)
    Q_PROPERTY(int heightCm READ heightCm WRITE setHeightCm NOTIFY settingsChanged)
    Q_PROPERTY(int manualStrideCm READ manualStrideCm WRITE setManualStrideCm NOTIFY settingsChanged)
    Q_PROPERTY(int heightStrideCm READ heightStrideCm NOTIFY settingsChanged)
    Q_PROPERTY(int calibratedStrideCm READ calibratedStrideCm NOTIFY settingsChanged)
    Q_PROPERTY(QString calibratedOn READ calibratedOn NOTIFY settingsChanged)
    Q_PROPERTY(bool countingEnabled READ countingEnabled WRITE setCountingEnabled NOTIFY settingsChanged)
    Q_PROPERTY(bool serviceInstalled READ serviceInstalled NOTIFY sensorChanged)
    Q_PROPERTY(int weightKg READ weightKg WRITE setWeightKg NOTIFY settingsChanged)
    Q_PROPERTY(bool imperial READ imperial WRITE setImperial NOTIFY settingsChanged)
    Q_PROPERTY(int paletteIndex READ paletteIndex WRITE setPaletteIndex NOTIFY settingsChanged)
    Q_PROPERTY(QString celebratedDay READ celebratedDay WRITE setCelebratedDay NOTIFY settingsChanged)
    Q_PROPERTY(bool fastPolling READ fastPolling WRITE setFastPolling NOTIFY fastPollingChanged)
    Q_PROPERTY(int sensorState READ sensorState NOTIFY sensorChanged)
    Q_PROPERTY(QString sensorStatus READ sensorStatus NOTIFY sensorChanged)
    Q_PROPERTY(QString diagnostics READ diagnostics NOTIFY sensorChanged)

public:
    enum PeriodKind { Week = 0, Month = 1, Year = 2 };
    Q_ENUM(PeriodKind)
    // Values are used in QML: >= 3 means steps are not being counted.
    enum SensorState { Starting = 1, Running = 2, Failed = 3, NotRunning = 4,
                       Paused = 5, NotInstalled = 6 };
    enum StrideSource { FromHeight = 0, Manual = 1, Calibrated = 2 };
    Q_ENUM(StrideSource)
    Q_ENUM(SensorState)

    explicit StepTracker(QObject *parent = nullptr);
    ~StepTracker() override;

    int todaySteps() const { return m_todaySteps; }
    QVariantList todayHourly() const;
    QString todayKey() const { return key(m_today); }

    int goal() const { return m_goal; }
    void setGoal(int goal);
    int streak() const { return m_streak; }

    int strideCm() const;
    int strideSource() const { return m_strideSource; }
    void setStrideSource(int source);
    int heightCm() const { return m_heightCm; }
    void setHeightCm(int cm);
    int manualStrideCm() const { return m_manualStrideCm; }
    void setManualStrideCm(int cm);
    int heightStrideCm() const { return qRound(m_heightCm * 0.415); }
    int calibratedStrideCm() const { return m_calibratedStrideCm; }
    QString calibratedOn() const { return m_calibratedOn; }
    Q_INVOKABLE void saveCalibration(int strideCm);
    bool countingEnabled() const { return m_countingEnabled; }
    void setCountingEnabled(bool enabled);
    bool serviceInstalled() const { return m_serviceInstalled; }
    int weightKg() const { return m_weightKg; }
    void setWeightKg(int kg);
    bool imperial() const { return m_imperial; }
    void setImperial(bool imperial);
    int paletteIndex() const { return m_paletteIndex; }
    void setPaletteIndex(int index);
    QString celebratedDay() const { return m_celebratedDay; }
    void setCelebratedDay(const QString &day);

    bool fastPolling() const { return m_fastPolling; }
    void setFastPolling(bool fast);

    int sensorState() const { return m_sensorState; }
    QString sensorStatus() const;
    QString diagnostics() const;

    // History for charts. kind: Week / Month / Year, offset: 0 = current,
    // -1 = previous, ...
    Q_INVOKABLE QVariantMap period(int kind, int offset) const;
    // A single day with hourly breakdown, key is yyyy-MM-dd.
    Q_INVOKABLE QVariantMap day(const QString &dayKey) const;
    // The last `count` days ending today, oldest first.
    Q_INVOKABLE QVariantList recentDays(int count) const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void resetAll();
    Q_INVOKABLE int generateDemoData();

signals:
    void todayChanged();
    void goalChanged();
    void historyChanged();
    void settingsChanged();
    void fastPollingChanged();
    void sensorChanged();

private:
    static QString key(const QDate &d) { return Askel::StepStore::key(d); }

    void loadToday();
    void onTick();
    void readDaemonStatus();
    void recomputeStreak();
    void updatePollInterval();
    QDate firstRecordedDay() const;
    QVariantMap dayItem(const QDate &d, int steps, int goal) const;
    QHash<QString, QPair<int, int>> loadRange(const QDate &from, const QDate &to) const;

    QSettings m_settings;
    Askel::StepStore m_store;
    QSqlDatabase m_db;          // handle to m_store's connection
    QTimer m_pollTimer;

    QDate m_today;
    int m_todaySteps = 0;
    QVector<int> m_hourly;
    bool m_loaded = false;

    int m_goal = 10000;
    int m_streak = 0;
    int m_strideSource = FromHeight;
    int m_heightCm = 170;
    int m_manualStrideCm = 75;
    int m_calibratedStrideCm = 0;
    QString m_calibratedOn;
    bool m_countingEnabled = true;
    bool m_serviceInstalled = false;
    int m_weightKg = 70;
    bool m_imperial = false;
    int m_paletteIndex = 0;
    QString m_celebratedDay;
    bool m_fastPolling = true;

    // daemon status, from the meta table
    int m_sensorState = NotRunning;
    QString m_daemonError;
    QString m_heartbeat;
    QString m_lastEvent;
    QString m_lastRaw;
    QString m_daemonVersion;
};

#endif // STEPTRACKER_H
