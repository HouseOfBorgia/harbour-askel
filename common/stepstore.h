#ifndef STEPSTORE_H
#define STEPSTORE_H

#include <QDate>
#include <QDateTime>
#include <QSqlDatabase>
#include <QString>

/*
 * Storage shared by the app and the background daemon.
 *
 *   days(day, steps, goal)        one row per calendar day
 *   hours(day, hour, steps)       hourly breakdown
 *   meta(key, value)              daemon state: sensor status, baseline, heartbeat
 *
 * The daemon is the only writer of step counts. The app writes goals, resets
 * and demo data. WAL mode plus a busy timeout lets both processes use the
 * file at the same time.
 *
 * Both processes set organization "fi.askel" / application "askel", matching
 * [X-Sailjail] in the .desktop file, so the paths below are the app's
 * sandbox-visible data and config directories.
 */
namespace Askel {

QString configFile();   // ~/.config/fi.askel/askel/askel.conf
QString dbFile();       // ~/.local/share/fi.askel/askel/steps.sqlite

// meta keys written by the daemon
namespace Meta {
const char *const State = "daemon/state";            // starting | running | failed
const char *const Error = "daemon/error";
const char *const Heartbeat = "daemon/heartbeat";    // ISO date-time, local
const char *const LastEvent = "daemon/lastEvent";    // ISO date-time of last sensor event
const char *const LastRaw = "sensor/lastRaw";
const char *const LastRawTime = "sensor/lastRawTime";
const char *const Version = "daemon/version";
}

class StepStore
{
public:
    StepStore() = default;
    ~StepStore();

    bool open(const QString &connectionName);
    bool isOpen() const { return m_db.isOpen(); }
    QSqlDatabase &db() { return m_db; }
    const QSqlDatabase &db() const { return m_db; }

    static QString key(const QDate &d) { return d.toString(Qt::ISODate); }

    void ensureDayRow(const QDate &d, int goal);
    void addSteps(const QDateTime &when, int steps, int goal);

    QString meta(const char *key, const QString &fallback = QString()) const;
    void setMeta(const char *key, const QString &value);

private:
    QSqlDatabase m_db;
    QString m_connection;
};

} // namespace Askel

#endif // STEPSTORE_H
