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

#include "stepsensor.h"

class StepTracker : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int todaySteps READ todaySteps NOTIFY todayChanged)
    Q_PROPERTY(QVariantList todayHourly READ todayHourly NOTIFY todayChanged)
    Q_PROPERTY(QString todayKey READ todayKey NOTIFY todayChanged)
    Q_PROPERTY(int goal READ goal WRITE setGoal NOTIFY goalChanged)
    Q_PROPERTY(int streak READ streak NOTIFY historyChanged)
    Q_PROPERTY(int strideCm READ strideCm WRITE setStrideCm NOTIFY settingsChanged)
    Q_PROPERTY(int weightKg READ weightKg WRITE setWeightKg NOTIFY settingsChanged)
    Q_PROPERTY(bool imperial READ imperial WRITE setImperial NOTIFY settingsChanged)
    Q_PROPERTY(int paletteIndex READ paletteIndex WRITE setPaletteIndex NOTIFY settingsChanged)
    Q_PROPERTY(bool keepCounting READ keepCounting WRITE setKeepCounting NOTIFY settingsChanged)
    Q_PROPERTY(QString celebratedDay READ celebratedDay WRITE setCelebratedDay NOTIFY settingsChanged)
    Q_PROPERTY(bool fastPolling READ fastPolling WRITE setFastPolling NOTIFY fastPollingChanged)
    Q_PROPERTY(int sensorState READ sensorState NOTIFY sensorChanged)
    Q_PROPERTY(QString sensorStatus READ sensorStatus NOTIFY sensorChanged)
    Q_PROPERTY(QString diagnostics READ diagnostics NOTIFY sensorChanged)

public:
    enum PeriodKind { Week = 0, Month = 1, Year = 2 };
    Q_ENUM(PeriodKind)

    explicit StepTracker(QObject *parent = nullptr);
    ~StepTracker() override;

    int todaySteps() const { return m_todaySteps; }
    QVariantList todayHourly() const;
    QString todayKey() const { return key(m_today); }

    int goal() const { return m_goal; }
    void setGoal(int goal);
    int streak() const { return m_streak; }

    int strideCm() const { return m_strideCm; }
    void setStrideCm(int cm);
    int weightKg() const { return m_weightKg; }
    void setWeightKg(int kg);
    bool imperial() const { return m_imperial; }
    void setImperial(bool imperial);
    int paletteIndex() const { return m_paletteIndex; }
    void setPaletteIndex(int index);
    bool keepCounting() const { return m_keepCounting; }
    void setKeepCounting(bool keep);
    QString celebratedDay() const { return m_celebratedDay; }
    void setCelebratedDay(const QString &day);

    bool fastPolling() const { return m_fastPolling; }
    void setFastPolling(bool fast);

    int sensorState() const { return m_sensor.state(); }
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
    Q_INVOKABLE void restartSensor();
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
    static QString key(const QDate &d) { return d.toString(Qt::ISODate); }

    void openDatabase();
    void loadToday();
    void ensureDayRow(const QDate &d, int goal);
    void addSteps(const QDateTime &when, int steps);
    void onStepsRead(quint64 raw, quint64 timestamp);
    void onTick();
    void recomputeStreak();
    void updatePollInterval();
    QDate firstRecordedDay() const;
    QVariantMap dayItem(const QDate &d, int steps, int goal) const;
    QHash<QString, QPair<int, int>> loadRange(const QDate &from, const QDate &to) const;

    QSettings m_settings;
    QSqlDatabase m_db;
    StepSensor m_sensor;
    QTimer m_pollTimer;

    QDate m_today;
    int m_todaySteps = 0;
    QVector<int> m_hourly;

    int m_goal = 10000;
    int m_streak = 0;
    int m_strideCm = 75;
    int m_weightKg = 70;
    bool m_imperial = false;
    int m_paletteIndex = 0;
    bool m_keepCounting = true;
    QString m_celebratedDay;
    bool m_fastPolling = true;

    bool m_hasLastRaw = false;
    quint64 m_lastRaw = 0;
    QDateTime m_lastRawTime;
};

#endif // STEPTRACKER_H
