// SPDX-License-Identifier: GPL-3.0-or-later
// Named in QT_QPA_GENERIC_PLUGINS, so every Qt program of the session loads
// this. It does as little as it can: programs without Qt Widgets, the ones the
// session itself depends on and those the user listed are left alone.
#include <QCoreApplication>
#include <QFileInfo>
#include <QGenericPlugin>
#include <QLibraryInfo>
#include <QPluginLoader>
#include <QSettings>
#include <QStandardPaths>

class PacOSAlertsLoader : public QGenericPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "loader.json")

public:
    QObject *create(const QString &key, const QString &) override
    {
        if (key.compare(QLatin1String("pacosalerts"), Qt::CaseInsensitive) != 0)
            return nullptr;
        // Qt warns about a plugin that returns nothing.
        auto *handle = new QObject;
        if (wanted()) {
            const bool agent = QCoreApplication::applicationFilePath().endsWith(QLatin1String("/polkit-kde-authentication-agent-1"));
            QPluginLoader loader(agent ? QStringLiteral("pacos/pacosalerts_auth") : QStringLiteral("pacos/pacosalerts_widgets"));
            loader.instance();
        }
        return handle;
    }

private:
    static bool wanted()
    {
        if (!qApp->inherits("QApplication"))
            return false;
        // An app that brings its own Qt must not mix it with the system's
        // KDE libraries.
        if (QFileInfo(QLibraryInfo::path(QLibraryInfo::PluginsPath)).canonicalFilePath() != QFileInfo(QStringLiteral(QT_PLUGINS)).canonicalFilePath())
            return false;
        const QString program = QFileInfo(QCoreApplication::applicationFilePath()).fileName();
        static const QStringList session = {
            QStringLiteral("kwin_wayland"), QStringLiteral("kwin_x11"), QStringLiteral("plasmashell"),
            QStringLiteral("ksmserver"), QStringLiteral("kscreenlocker_greet"), QStringLiteral("kded6"),
            QStringLiteral("sddm-greeter-qt6"), QStringLiteral("plasma-login-greeter"),
        };
        if (session.contains(program))
            return false;
        const QSettings settings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/pacosalertsrc"),
                                 QSettings::IniFormat);
        return !settings.value(QStringLiteral("ExcludedApps")).toStringList().contains(program, Qt::CaseInsensitive);
    }
};

#include "loader.moc"
