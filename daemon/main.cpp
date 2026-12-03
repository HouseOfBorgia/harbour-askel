#include <QCoreApplication>

#include "stepcollector.h"

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    // Same names as the app, so both use the app's data and config dirs.
    app.setOrganizationName(QStringLiteral("fi.askel"));
    app.setApplicationName(QStringLiteral("askel"));

    StepCollector collector;
    collector.start();
    return app.exec();
}
