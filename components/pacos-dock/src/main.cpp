// SPDX-License-Identifier: GPL-3.0-or-later
#include <KLocalizedQmlContext>
#include <KLocalizedString>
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

    // Translations: ~/.local/share/locale/<lang>/LC_MESSAGES/pacos.mo, shared
    // with the PacOS plasmoids and System Settings pages.
    KLocalizedString::setApplicationDomain("pacos");

    QQmlApplicationEngine engine;
    KLocalization::setupLocalizedContext(&engine);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("org.pacos.dockapp", "Main");
    return app.exec();
}
