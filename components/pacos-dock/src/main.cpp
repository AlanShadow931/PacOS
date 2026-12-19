// SPDX-License-Identifier: GPL-3.0-or-later
#include <QApplication>
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    // QApplication, not QGuiApplication: the task context menus are QMenus.
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("pacos-dock"));
    app.setOrganizationDomain(QStringLiteral("pacos.local"));
    app.setDesktopFileName(QStringLiteral("local.pacos.dock"));
    app.setQuitOnLastWindowClosed(false);

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("org.pacos.dockapp", "Main");
    return app.exec();
}
