#include "stepstore.h"

#include <QDebug>
#include <QDir>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>

namespace Askel {

namespace {
bool run(QSqlQuery &q)
{
    if (q.exec())
        return true;
    qWarning() << "Askel SQL error:" << q.lastError().text() << q.lastQuery();
    return false;
}
} // namespace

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

StepStore::~StepStore()
{
    if (m_db.isOpen())
        m_db.close();
    m_db = QSqlDatabase();
    if (!m_connection.isEmpty())
        QSqlDatabase::removeDatabase(m_connection);
}

bool StepStore::open(const QString &connectionName)
{
    m_connection = connectionName;
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connectionName);
    m_db.setDatabaseName(dbFile());
    m_db.setConnectOptions(QStringLiteral("QSQLITE_BUSY_TIMEOUT=5000"));
    if (!m_db.open()) {
        qWarning() << "Askel: cannot open database" << m_db.lastError().text();
        return false;
    }

    QSqlQuery q(m_db);
    q.exec(QStringLiteral("PRAGMA journal_mode=WAL"));
    q.exec(QStringLiteral("PRAGMA synchronous=NORMAL"));

    q.prepare(QStringLiteral("CREATE TABLE IF NOT EXISTS days ("
                             "day TEXT PRIMARY KEY, steps INTEGER NOT NULL DEFAULT 0, "
                             "goal INTEGER NOT NULL DEFAULT 10000)"));
    run(q);
    q.prepare(QStringLiteral("CREATE TABLE IF NOT EXISTS hours ("
                             "day TEXT NOT NULL, hour INTEGER NOT NULL, "
                             "steps INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(day, hour))"));
    run(q);
    q.prepare(QStringLiteral("CREATE TABLE IF NOT EXISTS meta ("
                             "key TEXT PRIMARY KEY, value TEXT)"));
    run(q);
    return true;
}

void StepStore::ensureDayRow(const QDate &d, int goal)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR IGNORE INTO days(day, steps, goal) VALUES(?, 0, ?)"));
    q.addBindValue(key(d));
    q.addBindValue(goal);
    run(q);
}

void StepStore::addSteps(const QDateTime &when, int steps, int goal)
{
    if (steps <= 0)
        return;
    const QString day = key(when.date());
    const int hour = when.time().hour();

    m_db.transaction();
    ensureDayRow(when.date(), goal);
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE days SET steps = steps + ? WHERE day = ?"));
    q.addBindValue(steps);
    q.addBindValue(day);
    run(q);
    q.prepare(QStringLiteral("INSERT OR IGNORE INTO hours(day, hour, steps) VALUES(?, ?, 0)"));
    q.addBindValue(day);
    q.addBindValue(hour);
    run(q);
    q.prepare(QStringLiteral("UPDATE hours SET steps = steps + ? WHERE day = ? AND hour = ?"));
    q.addBindValue(steps);
    q.addBindValue(day);
    q.addBindValue(hour);
    run(q);
    m_db.commit();
}

QString StepStore::meta(const char *key, const QString &fallback) const
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("SELECT value FROM meta WHERE key = ?"));
    q.addBindValue(QString::fromLatin1(key));
    if (q.exec() && q.next())
        return q.value(0).toString();
    return fallback;
}

void StepStore::setMeta(const char *key, const QString &value)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO meta(key, value) VALUES(?, ?)"));
    q.addBindValue(QString::fromLatin1(key));
    q.addBindValue(value);
    run(q);
}

} // namespace Askel
