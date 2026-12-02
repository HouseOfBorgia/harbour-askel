#include "steptracker.h"

#include <QDebug>
#include <QDir>
#include <QLocale>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QtMath>

namespace {
// Single-letter label; some locales return the short name as "narrow".
QString narrowName(const QString &narrow, const QString &shortName)
{
    if (narrow.length() <= 2)
        return narrow;
    return shortName.left(1).toUpper();
}

const int FastPollMs = 3000;
const int SlowPollMs = 60000;
const int MaxStepsPerSecond = 4;   // sanity limit for a single delta

QString configFile()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/askel.conf");
}

QString dbFile()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/steps.sqlite");
}

void exec(QSqlQuery &q)
{
    if (!q.exec())
        qWarning() << "StepTracker SQL error:" << q.lastError().text() << q.lastQuery();
}
} // namespace

StepTracker::StepTracker(QObject *parent)
    : QObject(parent)
    , m_settings(configFile(), QSettings::IniFormat)
    , m_hourly(24, 0)
{
    m_goal = qBound(500, m_settings.value(QStringLiteral("goal"), 10000).toInt(), 100000);
    m_strideCm = m_settings.value(QStringLiteral("strideCm"), 75).toInt();
    m_weightKg = m_settings.value(QStringLiteral("weightKg"), 70).toInt();
    m_imperial = m_settings.value(QStringLiteral("imperial"), false).toBool();
    m_paletteIndex = m_settings.value(QStringLiteral("palette"), 0).toInt();
    m_keepCounting = m_settings.value(QStringLiteral("keepCounting"), true).toBool();
    m_celebratedDay = m_settings.value(QStringLiteral("celebratedDay")).toString();
    m_hasLastRaw = m_settings.contains(QStringLiteral("sensor/lastRaw"));
    m_lastRaw = m_settings.value(QStringLiteral("sensor/lastRaw")).toULongLong();
    m_lastRawTime = m_settings.value(QStringLiteral("sensor/lastRawTime")).toDateTime();

    openDatabase();
    loadToday();
    recomputeStreak();

    m_sensor.setReleaseOnExit(!m_keepCounting);
    connect(&m_sensor, &StepSensor::stateChanged, this, &StepTracker::sensorChanged);
    connect(&m_sensor, &StepSensor::diagnosticsChanged, this, &StepTracker::sensorChanged);
    connect(&m_sensor, &StepSensor::stepsRead, this, &StepTracker::onStepsRead);

    connect(&m_pollTimer, &QTimer::timeout, this, &StepTracker::onTick);
    updatePollInterval();
    m_pollTimer.start();

    m_sensor.start();
}

StepTracker::~StepTracker()
{
    m_settings.sync();
    if (m_db.isOpen())
        m_db.close();
}

// ---------------------------------------------------------------- storage

void StepTracker::openDatabase()
{
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"));
    m_db.setDatabaseName(dbFile());
    if (!m_db.open()) {
        qWarning() << "StepTracker: cannot open database" << m_db.lastError().text();
        return;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("CREATE TABLE IF NOT EXISTS days ("
                             "day TEXT PRIMARY KEY, steps INTEGER NOT NULL DEFAULT 0, "
                             "goal INTEGER NOT NULL DEFAULT 10000)"));
    exec(q);
    q.prepare(QStringLiteral("CREATE TABLE IF NOT EXISTS hours ("
                             "day TEXT NOT NULL, hour INTEGER NOT NULL, "
                             "steps INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(day, hour))"));
    exec(q);
}

void StepTracker::ensureDayRow(const QDate &d, int goal)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR IGNORE INTO days(day, steps, goal) VALUES(?, 0, ?)"));
    q.addBindValue(key(d));
    q.addBindValue(goal);
    exec(q);
}

void StepTracker::loadToday()
{
    m_today = QDate::currentDate();
    ensureDayRow(m_today, m_goal);

    m_todaySteps = 0;
    m_hourly.fill(0);

    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("SELECT steps FROM days WHERE day = ?"));
    q.addBindValue(key(m_today));
    exec(q);
    if (q.next())
        m_todaySteps = q.value(0).toInt();

    q.prepare(QStringLiteral("SELECT hour, steps FROM hours WHERE day = ?"));
    q.addBindValue(key(m_today));
    exec(q);
    while (q.next()) {
        const int h = q.value(0).toInt();
        if (h >= 0 && h < 24)
            m_hourly[h] = q.value(1).toInt();
    }
    emit todayChanged();
}

void StepTracker::addSteps(const QDateTime &when, int steps)
{
    if (steps <= 0)
        return;
    const QDate d = when.date();
    const int hour = when.time().hour();
    ensureDayRow(d, m_goal);

    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE days SET steps = steps + ? WHERE day = ?"));
    q.addBindValue(steps);
    q.addBindValue(key(d));
    exec(q);
    q.prepare(QStringLiteral("INSERT OR IGNORE INTO hours(day, hour, steps) VALUES(?, ?, 0)"));
    q.addBindValue(key(d));
    q.addBindValue(hour);
    exec(q);
    q.prepare(QStringLiteral("UPDATE hours SET steps = steps + ? WHERE day = ? AND hour = ?"));
    q.addBindValue(steps);
    q.addBindValue(key(d));
    q.addBindValue(hour);
    exec(q);
    m_db.commit();

    if (d == m_today) {
        const bool wasMet = m_todaySteps >= m_goal;
        m_todaySteps += steps;
        m_hourly[hour] += steps;
        emit todayChanged();
        if (!wasMet && m_todaySteps >= m_goal)
            recomputeStreak();
    }
    emit historyChanged();
}

QHash<QString, QPair<int, int>> StepTracker::loadRange(const QDate &from, const QDate &to) const
{
    QHash<QString, QPair<int, int>> result;
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("SELECT day, steps, goal FROM days WHERE day >= ? AND day <= ?"));
    q.addBindValue(key(from));
    q.addBindValue(key(to));
    if (!q.exec())
        return result;
    while (q.next())
        result.insert(q.value(0).toString(), qMakePair(q.value(1).toInt(), q.value(2).toInt()));
    return result;
}

QDate StepTracker::firstRecordedDay() const
{
    QSqlQuery q(m_db);
    if (q.exec(QStringLiteral("SELECT MIN(day) FROM days")) && q.next() && !q.value(0).isNull())
        return QDate::fromString(q.value(0).toString(), Qt::ISODate);
    return m_today;
}

// ---------------------------------------------------------------- sensor

void StepTracker::onStepsRead(quint64 raw, quint64 timestamp)
{
    const QDateTime now = QDateTime::currentDateTime();

    // Sensor returns 0 before its first real sample; ignore that so a later
    // since-boot value is not mistaken for a burst of new steps.
    if (raw == 0 && (timestamp == 0 || m_hasLastRaw))
        return;

    if (!m_hasLastRaw) {
        // First reading ever: establish the baseline.
        m_hasLastRaw = true;
    } else {
        qint64 delta;
        if (raw >= m_lastRaw)
            delta = qint64(raw - m_lastRaw);
        else
            delta = qint64(raw);          // counter was reset (reboot / sensord restart)

        const qint64 elapsed = m_lastRawTime.isValid()
                ? qMax<qint64>(1, m_lastRawTime.secsTo(now)) : 3600;
        const qint64 limit = qMax<qint64>(200, elapsed * MaxStepsPerSecond);
        if (delta > limit) {
            qWarning() << "StepTracker: implausible jump of" << delta
                       << "steps in" << elapsed << "s, rebaselining";
        } else if (delta > 0) {
            if (QDate::currentDate() != m_today)
                loadToday();
            addSteps(now, int(delta));
        }
    }

    m_lastRaw = raw;
    m_lastRawTime = now;
    m_settings.setValue(QStringLiteral("sensor/lastRaw"), raw);
    m_settings.setValue(QStringLiteral("sensor/lastRawTime"), now);
}

void StepTracker::onTick()
{
    if (QDate::currentDate() != m_today) {
        loadToday();
        recomputeStreak();
        emit historyChanged();
    }
    if (m_sensor.state() == StepSensor::Running)
        m_sensor.poll();
}

void StepTracker::refresh()
{
    onTick();
    if (m_sensor.state() == StepSensor::Failed || m_sensor.state() == StepSensor::Stopped)
        m_sensor.start();
}

void StepTracker::restartSensor()
{
    m_sensor.stop();
    m_sensor.start();
}

void StepTracker::updatePollInterval()
{
    m_pollTimer.setInterval(m_fastPolling ? FastPollMs : SlowPollMs);
}

QString StepTracker::sensorStatus() const
{
    switch (m_sensor.state()) {
    case StepSensor::Stopped:  return tr("Stopped");
    case StepSensor::Starting: return tr("Connecting to sensor…");
    case StepSensor::Running:  return tr("Counting");
    case StepSensor::Failed:   return tr("Step sensor unavailable");
    }
    return QString();
}

QString StepTracker::diagnostics() const
{
    QStringList lines;
    lines << tr("Session: %1").arg(m_sensor.sessionId());
    if (!m_sensor.replySignature().isEmpty())
        lines << tr("Reply signature: %1").arg(m_sensor.replySignature());
    lines << tr("Raw counter: %1").arg(m_sensor.lastRaw());
    if (m_sensor.lastTimestamp())
        lines << tr("Sensor timestamp: %1").arg(m_sensor.lastTimestamp());
    if (!m_sensor.lastError().isEmpty())
        lines << tr("Last error: %1").arg(m_sensor.lastError());
    return lines.join(QLatin1Char('\n'));
}

// ---------------------------------------------------------------- settings

void StepTracker::setGoal(int goal)
{
    goal = qBound(500, goal, 100000);
    if (goal == m_goal)
        return;
    m_goal = goal;
    m_settings.setValue(QStringLiteral("goal"), goal);
    // Today's goal follows the setting; past days keep the goal they had.
    ensureDayRow(m_today, goal);
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE days SET goal = ? WHERE day = ?"));
    q.addBindValue(goal);
    q.addBindValue(key(m_today));
    exec(q);
    emit goalChanged();
    recomputeStreak();
    emit historyChanged();
}

void StepTracker::setStrideCm(int cm)
{
    cm = qBound(30, cm, 150);
    if (cm == m_strideCm) return;
    m_strideCm = cm;
    m_settings.setValue(QStringLiteral("strideCm"), cm);
    emit settingsChanged();
}

void StepTracker::setWeightKg(int kg)
{
    kg = qBound(30, kg, 250);
    if (kg == m_weightKg) return;
    m_weightKg = kg;
    m_settings.setValue(QStringLiteral("weightKg"), kg);
    emit settingsChanged();
}

void StepTracker::setImperial(bool imperial)
{
    if (imperial == m_imperial) return;
    m_imperial = imperial;
    m_settings.setValue(QStringLiteral("imperial"), imperial);
    emit settingsChanged();
}

void StepTracker::setPaletteIndex(int index)
{
    if (index == m_paletteIndex) return;
    m_paletteIndex = index;
    m_settings.setValue(QStringLiteral("palette"), index);
    emit settingsChanged();
}

void StepTracker::setKeepCounting(bool keep)
{
    if (keep == m_keepCounting) return;
    m_keepCounting = keep;
    m_sensor.setReleaseOnExit(!keep);
    m_settings.setValue(QStringLiteral("keepCounting"), keep);
    emit settingsChanged();
}

void StepTracker::setCelebratedDay(const QString &day)
{
    if (day == m_celebratedDay) return;
    m_celebratedDay = day;
    m_settings.setValue(QStringLiteral("celebratedDay"), day);
    emit settingsChanged();
}

void StepTracker::setFastPolling(bool fast)
{
    if (fast == m_fastPolling) return;
    m_fastPolling = fast;
    updatePollInterval();
    emit fastPollingChanged();
    if (fast)
        onTick();
}

// ---------------------------------------------------------------- history

void StepTracker::recomputeStreak()
{
    const QDate from = m_today.addDays(-730);
    const auto data = loadRange(from, m_today);
    int streak = 0;
    QDate d = m_today.addDays(-1);
    while (d >= from) {
        const auto it = data.constFind(key(d));
        if (it == data.constEnd() || it->first < it->second)
            break;
        ++streak;
        d = d.addDays(-1);
    }
    if (m_todaySteps >= m_goal)
        ++streak;
    if (streak != m_streak) {
        m_streak = streak;
        emit historyChanged();
    }
}

QVariantList StepTracker::todayHourly() const
{
    QVariantList list;
    for (int v : m_hourly)
        list << v;
    return list;
}

QVariantMap StepTracker::dayItem(const QDate &d, int steps, int goal) const
{
    const QLocale locale;
    QVariantMap m;
    m.insert(QStringLiteral("key"), key(d));
    m.insert(QStringLiteral("steps"), steps);
    m.insert(QStringLiteral("goal"), goal);
    m.insert(QStringLiteral("progress"), goal > 0 ? double(steps) / goal : 0.0);
    m.insert(QStringLiteral("dayNumber"), d.day());
    m.insert(QStringLiteral("narrow"), narrowName(locale.standaloneDayName(d.dayOfWeek(), QLocale::NarrowFormat),
                                                  locale.standaloneDayName(d.dayOfWeek(), QLocale::ShortFormat)));
    m.insert(QStringLiteral("short"), locale.standaloneDayName(d.dayOfWeek(), QLocale::ShortFormat));
    m.insert(QStringLiteral("label"), locale.toString(d, QStringLiteral("ddd d MMM")));
    m.insert(QStringLiteral("longLabel"), locale.toString(d, QLocale::LongFormat));
    m.insert(QStringLiteral("isToday"), d == m_today);
    m.insert(QStringLiteral("isFuture"), d > m_today);
    return m;
}

QVariantList StepTracker::recentDays(int count) const
{
    const QDate from = m_today.addDays(-(count - 1));
    const auto data = loadRange(from, m_today);
    QVariantList list;
    for (QDate d = from; d <= m_today; d = d.addDays(1)) {
        const auto it = data.constFind(key(d));
        const int steps = d == m_today ? m_todaySteps : (it != data.constEnd() ? it->first : 0);
        const int goal = it != data.constEnd() ? it->second : m_goal;
        list << dayItem(d, steps, d == m_today ? m_goal : goal);
    }
    return list;
}

QVariantMap StepTracker::period(int kind, int offset) const
{
    const QLocale locale;
    QVariantMap result;
    QVariantList items;
    QDate from, to;
    QString title;

    if (kind == Week) {
        const int first = int(locale.firstDayOfWeek());
        const int back = (m_today.dayOfWeek() - first + 7) % 7;
        from = m_today.addDays(-back + offset * 7);
        to = from.addDays(6);
        if (offset == 0)
            title = tr("This week");
        else if (offset == -1)
            title = tr("Last week");
        else
            title = QStringLiteral("%1 – %2").arg(locale.toString(from, QStringLiteral("d MMM")),
                                                  locale.toString(to, QStringLiteral("d MMM yyyy")));
    } else if (kind == Month) {
        from = QDate(m_today.year(), m_today.month(), 1).addMonths(offset);
        to = from.addDays(from.daysInMonth() - 1);
        title = QStringLiteral("%1 %2").arg(locale.standaloneMonthName(from.month()))
                                      .arg(from.year());
    } else {
        from = QDate(m_today.year() + offset, 1, 1);
        to = QDate(from.year(), 12, 31);
        title = QString::number(from.year());
    }

    const auto data = loadRange(from, to);
    const QDate firstDay = firstRecordedDay();
    const QDate countFrom = qMax(from, firstDay);
    const QDate countTo = qMin(to, m_today);
    const int countedDays = countFrom <= countTo ? int(countFrom.daysTo(countTo)) + 1 : 0;

    qint64 total = 0;
    int best = 0, goalsMet = 0, maxValue = 0;
    QString bestLabel;
    int goalSum = 0, goalCount = 0;

    auto stepsFor = [&](const QDate &d, int *goal) {
        const auto it = data.constFind(key(d));
        if (d == m_today) { *goal = m_goal; return m_todaySteps; }
        *goal = it != data.constEnd() ? it->second : m_goal;
        return it != data.constEnd() ? it->first : 0;
    };

    if (kind == Year) {
        for (int month = 1; month <= 12; ++month) {
            const QDate mFrom(from.year(), month, 1);
            const QDate mTo = mFrom.addDays(mFrom.daysInMonth() - 1);
            qint64 mTotal = 0;
            int mGoalSum = 0, mGoalCount = 0, mMet = 0;
            for (QDate d = mFrom; d <= mTo && d <= m_today; d = d.addDays(1)) {
                int g;
                const int s = stepsFor(d, &g);
                mTotal += s;
                if (s > 0 || d >= firstDay) { mGoalSum += g; ++mGoalCount; }
                if (s >= g && s > 0) ++mMet;
                if (s > best) { best = s; bestLabel = locale.toString(d, QStringLiteral("d MMM")); }
            }
            const QDate cFrom = qMax(mFrom, firstDay);
            const QDate cTo = qMin(mTo, m_today);
            const int mDays = cFrom <= cTo ? int(cFrom.daysTo(cTo)) + 1 : 0;
            const int avg = mDays > 0 ? int(mTotal / mDays) : 0;
            const int mGoal = mGoalCount ? mGoalSum / mGoalCount : m_goal;
            total += mTotal;
            goalsMet += mMet;
            goalSum += mGoalSum; goalCount += mGoalCount;
            maxValue = qMax(maxValue, avg);

            QVariantMap m;
            m.insert(QStringLiteral("key"), mFrom.toString(QStringLiteral("yyyy-MM")));
            m.insert(QStringLiteral("steps"), avg);
            m.insert(QStringLiteral("total"), mTotal);
            m.insert(QStringLiteral("goal"), mGoal);
            m.insert(QStringLiteral("progress"), mGoal > 0 ? double(avg) / mGoal : 0.0);
            m.insert(QStringLiteral("narrow"), narrowName(locale.standaloneMonthName(month, QLocale::NarrowFormat),
                                                          locale.standaloneMonthName(month, QLocale::ShortFormat)));
            m.insert(QStringLiteral("short"), locale.standaloneMonthName(month, QLocale::ShortFormat));
            m.insert(QStringLiteral("label"), QStringLiteral("%1 %2").arg(locale.standaloneMonthName(month)).arg(from.year()));
            m.insert(QStringLiteral("isToday"), mFrom.year() == m_today.year() && month == m_today.month());
            m.insert(QStringLiteral("isFuture"), mFrom > m_today);
            items << m;
        }
    } else {
        for (QDate d = from; d <= to; d = d.addDays(1)) {
            int g;
            const int s = d <= m_today ? stepsFor(d, &g) : 0;
            if (d > m_today) g = m_goal;
            total += s;
            if (s > 0 && s >= g) ++goalsMet;
            if (s > best) { best = s; bestLabel = locale.toString(d, QStringLiteral("ddd d MMM")); }
            maxValue = qMax(maxValue, s);
            if (d <= m_today && d >= firstDay) { goalSum += g; ++goalCount; }
            items << dayItem(d, s, g);
        }
    }

    const int avgGoal = goalCount ? goalSum / goalCount : m_goal;
    result.insert(QStringLiteral("title"), title);
    result.insert(QStringLiteral("items"), items);
    result.insert(QStringLiteral("total"), total);
    result.insert(QStringLiteral("average"), countedDays > 0 ? int(total / countedDays) : 0);
    result.insert(QStringLiteral("best"), best);
    result.insert(QStringLiteral("bestLabel"), bestLabel);
    result.insert(QStringLiteral("goalsMet"), goalsMet);
    result.insert(QStringLiteral("countedDays"), countedDays);
    result.insert(QStringLiteral("goal"), kind == Week && offset == 0 ? m_goal : avgGoal);
    result.insert(QStringLiteral("maxValue"), maxValue);
    result.insert(QStringLiteral("hasNext"), offset < 0);
    return result;
}

QVariantMap StepTracker::day(const QString &dayKey) const
{
    const QDate d = QDate::fromString(dayKey, Qt::ISODate);
    int steps = 0, goal = m_goal;
    QVariantList hourly;
    for (int i = 0; i < 24; ++i)
        hourly << 0;

    if (d == m_today) {
        steps = m_todaySteps;
        hourly = todayHourly();
    } else {
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("SELECT steps, goal FROM days WHERE day = ?"));
        q.addBindValue(dayKey);
        if (q.exec() && q.next()) {
            steps = q.value(0).toInt();
            goal = q.value(1).toInt();
        }
        q.prepare(QStringLiteral("SELECT hour, steps FROM hours WHERE day = ?"));
        q.addBindValue(dayKey);
        if (q.exec()) {
            while (q.next()) {
                const int h = q.value(0).toInt();
                if (h >= 0 && h < 24)
                    hourly[h] = q.value(1).toInt();
            }
        }
    }
    QVariantMap m = dayItem(d, steps, goal);
    m.insert(QStringLiteral("hourly"), hourly);
    return m;
}

// ---------------------------------------------------------------- maintenance

void StepTracker::resetAll()
{
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("DELETE FROM hours"));
    q.exec(QStringLiteral("DELETE FROM days"));
    // Keep the raw baseline so steps already counted are not re-added.
    m_celebratedDay.clear();
    m_settings.remove(QStringLiteral("celebratedDay"));
    loadToday();
    recomputeStreak();
    emit historyChanged();
    emit settingsChanged();
}

int StepTracker::generateDemoData()
{
    // Realistic-looking history for screenshots / the emulator.
    static const int weights[24] = { 0, 0, 0, 0, 0, 1, 4, 12, 14, 6, 5, 6,
                                     12, 8, 5, 6, 9, 14, 12, 8, 6, 4, 2, 1 };
    int weightSum = 0;
    for (int w : weights) weightSum += w;

    qsrand(uint(QDateTime::currentMSecsSinceEpoch()));
    int created = 0;
    m_db.transaction();
    for (int back = 1; back <= 400; ++back) {
        const QDate d = m_today.addDays(-back);
        QSqlQuery check(m_db);
        check.prepare(QStringLiteral("SELECT 1 FROM days WHERE day = ?"));
        check.addBindValue(key(d));
        if (check.exec() && check.next())
            continue;

        const bool weekend = d.dayOfWeek() >= 6;
        const double season = 1.0 + 0.18 * qSin((d.dayOfYear() - 100) * 2 * M_PI / 365.0);
        const double base = (weekend ? 8200.0 : 10200.0) * season;
        const double noise = (qrand() % 1000) / 1000.0;
        int steps = int(base * (0.45 + noise * 0.95));
        if (qrand() % 13 == 0) steps = int(steps * 1.7); // the occasional long hike

        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("INSERT INTO days(day, steps, goal) VALUES(?, ?, ?)"));
        q.addBindValue(key(d));
        q.addBindValue(steps);
        q.addBindValue(m_goal);
        exec(q);

        // spread the day over the hours by weight, with some jitter
        double shares[24];
        double shareSum = 0;
        for (int h = 0; h < 24; ++h) {
            shares[h] = weights[h] * (0.6 + (qrand() % 800) / 1000.0);
            shareSum += shares[h];
        }
        int perHour[24];
        int assigned = 0;
        for (int h = 0; h < 24; ++h) {
            perHour[h] = int(steps * shares[h] / shareSum);
            assigned += perHour[h];
        }
        perHour[17] += steps - assigned;   // rounding remainder
        for (int h = 0; h < 24; ++h) {
            if (!perHour[h]) continue;
            q.prepare(QStringLiteral("INSERT INTO hours(day, hour, steps) VALUES(?, ?, ?)"));
            q.addBindValue(key(d));
            q.addBindValue(h);
            q.addBindValue(perHour[h]);
            exec(q);
        }
        ++created;
    }
    m_db.commit();
    recomputeStreak();
    emit historyChanged();
    return created;
}
