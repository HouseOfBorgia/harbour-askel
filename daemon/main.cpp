#include <QCoreApplication>
#include <QSocketNotifier>

#include <csignal>
#include <sys/socket.h>
#include <unistd.h>

#include "stepcollector.h"

namespace {
int signalPipe[2] = { -1, -1 };

void onSignal(int)
{
    const char c = 1;
    // write() is async-signal-safe; the event loop picks it up.
    if (::write(signalPipe[0], &c, 1) < 0) { }
}
} // namespace

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    // Same names as the app, so both use the app's data and config dirs.
    app.setOrganizationName(QStringLiteral("fi.askel"));
    app.setApplicationName(QStringLiteral("askel"));

    // Quit cleanly on SIGTERM (systemd stop, uninstall, shutdown) so the
    // daemon can record that it is no longer running.
    if (::socketpair(AF_UNIX, SOCK_STREAM, 0, signalPipe) == 0) {
        auto *notifier = new QSocketNotifier(signalPipe[1], QSocketNotifier::Read, &app);
        QObject::connect(notifier, &QSocketNotifier::activated, &app, [&app]() {
            char c;
            if (::read(signalPipe[1], &c, 1) < 0) { }
            app.quit();
        });
        struct sigaction action = {};
        action.sa_handler = onSignal;
        sigemptyset(&action.sa_mask);
        action.sa_flags = SA_RESTART;
        sigaction(SIGTERM, &action, nullptr);
        sigaction(SIGINT, &action, nullptr);
    }

    StepCollector collector;
    collector.start();
    const int result = app.exec();
    collector.markStopped();
    return result;
}
