// SPDX-License-Identifier: GPL-3.0-or-later
#include "glass.h"

#include <KLocalizedQmlContext>
#include <KLocalizedString>
#include <QApplication>
#include <QDBusConnection>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QScreen>
#include <QTimer>

#include <algorithm>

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

    // Switching to a text console removes every output. KWin then dismisses
    // the Dock's layer surface and the window closes; show it again on the
    // primary screen once an output is back.
    auto *dock = engine.rootObjects().isEmpty() ? nullptr
        : qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
    if (dock) {
        auto restore = [dock] {
            QTimer::singleShot(500, dock, [dock] {
                QScreen *screen = QGuiApplication::primaryScreen();
                if (!screen || screen->name().isEmpty() || dock->isVisible())
                    return;
                dock->setScreen(screen);
                dock->show();
            });
        };
        QObject::connect(&app, &QGuiApplication::screenAdded, dock, restore);
        QObject::connect(&app, &QGuiApplication::primaryScreenChanged, dock, restore);
        QObject::connect(dock, &QWindow::visibleChanged, dock, [restore](bool visible) {
            if (!visible)
                restore();
        });
    }
    // Own a D-Bus name while the launchpad, the downloads or the question
    // before emptying the Trash are open. Their surfaces take the keyboard but
    // are no tasks, so the App name widget in the top bar would otherwise take
    // them for the desktop and name the file manager.
    QList<QWindow *> popups;
    for (const QString &name : {QStringLiteral("pacosLaunchpad"), QStringLiteral("pacosDownloads"), QStringLiteral("pacosEmptyTrash")}) {
        if (auto *popup = dock ? dock->findChild<QWindow *>(name) : nullptr)
            popups << popup;
    }
    if (auto *alert = dock ? dock->findChild<QWindow *>(QStringLiteral("pacosEmptyTrash")) : nullptr) {
        QObject::connect(alert, &QWindow::visibleChanged, alert, [alert](bool visible) {
            if (visible)
                castShadow(alert, Glass::current().radius);
        });
    }
    for (QWindow *popup : std::as_const(popups)) {
        QObject::connect(popup, &QWindow::visibleChanged, popup, [popups] {
            const QString name = QStringLiteral("local.pacos.Launchpad");
            if (std::any_of(popups.cbegin(), popups.cend(), [](QWindow *popup) { return popup->isVisible(); }))
                QDBusConnection::sessionBus().registerService(name);
            else
                QDBusConnection::sessionBus().unregisterService(name);
        });
    }
    return app.exec();
}
