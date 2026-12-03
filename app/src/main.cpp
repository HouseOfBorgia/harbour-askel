#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickView>
#include <QScopedPointer>

#include <sailfishapp.h>

#include "steptracker.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    // Must match [X-Sailjail] in the .desktop file: data and config live in
    // ~/.local/share/<org>/<app> and ~/.config/<org>/<app>.
    app->setOrganizationName(QStringLiteral("fi.askel"));
    app->setApplicationName(QStringLiteral("askel"));

    StepTracker tracker;

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty(QStringLiteral("tracker"), &tracker);
    view->setSource(SailfishApp::pathToMainQml());
    view->show();

    return app->exec();
}
