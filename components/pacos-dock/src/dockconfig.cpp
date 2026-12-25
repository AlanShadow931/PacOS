// SPDX-License-Identifier: GPL-3.0-or-later
#include "dockconfig.h"

#include <KConfig>
#include <KDesktopFile>
#include <KWaylandExtras>
#include <KWindowSystem>
#include <kconfig_version.h>
#include <kwindowsystem_version.h>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDesktopServices>
#include <QDir>
#include <QFutureWatcher>
#include <QGuiApplication>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTimer>

#include <memory>

// KConfig 6.33 split sync() into syncNow() and syncLater(); older
// Frameworks, still shipped by most distributions, only have sync().
static void writeNow(KConfigGroup &group)
{
#if KCONFIG_VERSION >= QT_VERSION_CHECK(6, 33, 0)
    group.syncNow();
#else
    group.sync();
#endif
}

static void writeLater(KConfigGroup &group)
{
#if KCONFIG_VERSION >= QT_VERSION_CHECK(6, 33, 0)
    group.syncLater();
#else
    group.sync();
#endif
}

// The desktop file's name from a launcher URL, such as
// applications:org.kde.kate.desktop or file:///usr/share/applications/...
static QString desktopId(const QString &url)
{
    QString id = url;
    id.remove(QRegularExpression(QStringLiteral("^(applications:|file://)")));
    return id.section(QLatin1Char('/'), -1).section(QLatin1Char('?'), 0, 0);
}

static KConfigGroup recentState()
{
    const QString state = qEnvironmentVariable("XDG_STATE_HOME", QDir::homePath() + QStringLiteral("/.local/state"));
    return KConfigGroup(KSharedConfig::openConfig(state + QStringLiteral("/pacos/dockrc"), KConfig::SimpleConfig), QStringLiteral("Recent"));
}

DockConfig::DockConfig(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("pacos-dockrc")))
    , m_group(m_config, QStringLiteral("General"))
{
    if (!m_group.hasKey("launchers"))
        importFromPlasmoid();

    // The PacOS page in System Settings writes here with notification;
    // apply its changes at once.
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &names) {
        if (group.name() != QLatin1String("General"))
            return;
        for (const QByteArray &name : names) {
            if (name == "launchers") Q_EMIT launchersChanged();
            else if (name == "iconSize") Q_EMIT iconSizeChanged();
            else if (name == "magnificationSize") Q_EMIT magnificationSizeChanged();
            else if (name == "visibility") Q_EMIT visibilityChanged();
            else if (name == "launcherCategories") Q_EMIT launcherCategoriesChanged();
            else if (name == "glassOpacity") Q_EMIT glassOpacityChanged();
            else if (name == "glassHighlight") Q_EMIT glassHighlightChanged();
            else if (name == "position") Q_EMIT positionChanged();
            else if (name == "showRecent") Q_EMIT showRecentChanged();
            else if (name == "showDownloads") Q_EMIT showDownloadsChanged();
            else if (name == "downloadsView") Q_EMIT downloadsViewChanged();
            else if (name == "showIndicators") Q_EMIT showIndicatorsChanged();
            else if (name == "iconPlates") Q_EMIT iconPlatesChanged();
        }
    });

    m_decorationWatcher = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("pacosdecorationrc")));
    connect(m_decorationWatcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == QLatin1String("General"))
            Q_EMIT cornerRadiusChanged();
    });
}

int DockConfig::glassOpacity() const
{
    return std::clamp(m_group.readEntry("glassOpacity", 60), 20, 100);
}

void DockConfig::setGlassOpacity(int opacity)
{
    if (write("glassOpacity", opacity))
        Q_EMIT glassOpacityChanged();
}

int DockConfig::glassHighlight() const
{
    return std::clamp(m_group.readEntry("glassHighlight", 100), 0, 200);
}

QString DockConfig::spacePrefix() const
{
    const KConfigGroup group(KSharedConfig::openConfig(QStringLiteral("kwinrc")), QStringLiteral("Script-pacos-spaces"));
    return group.readEntry("SpacePrefix", QString());
}

void DockConfig::openSettings() const
{
    QProcess::startDetached(QStringLiteral("systemsettings"), {QStringLiteral("kcm_pacos_dock")});
}

bool DockConfig::launchApp(const QString &url) const
{
    QString id = desktopId(url);
    id.remove(QRegularExpression(QStringLiteral("\\.desktop$")));
    if (id.isEmpty())
        return false;
    return QProcess::startDetached(QStringLiteral("kstart"), {QStringLiteral("--application"), id});
}

bool DockConfig::isHiddenApp(const QString &url) const
{
    const QString path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, desktopId(url));
    return path.endsWith(QLatin1String(".desktop")) && KDesktopFile(path).noDisplay();
}

// "Do not remember" in System Settings › Recent Files counts for the Dock too.
static bool remembersApps()
{
    const KConfigGroup history(KSharedConfig::openConfig(QStringLiteral("kactivitymanagerd-pluginsrc")),
                               QStringLiteral("Plugin-org.kde.ActivityManager.Resources.Scoring"));
    return history.readEntry("what-to-remember", 0) != 2;
}

QVariantList DockConfig::savedRecent() const
{
    QVariantList apps;
    if (!remembersApps())
        return apps;
    const QStringList ids = recentState().readEntry("apps", QStringList());
    for (const QString &id : ids) {
        const QString path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, id);
        if (path.isEmpty())
            continue;
        const KDesktopFile app(path);
        apps << QVariantMap{{QStringLiteral("url"), QString(QStringLiteral("applications:") + id)},
                            {QStringLiteral("label"), app.readName()},
                            {QStringLiteral("icon"), app.readIcon()}};
    }
    return apps;
}

void DockConfig::saveRecent(const QStringList &urls) const
{
    QStringList ids;
    if (remembersApps()) {
        for (const QString &url : urls) {
            const QString id = desktopId(url);
            if (id.endsWith(QLatin1String(".desktop")) && !ids.contains(id))
                ids << id;
        }
    }
    KConfigGroup group = recentState();
    if (group.readEntry("apps", QStringList()) == ids)
        return;
    group.writeEntry("apps", ids);
    writeNow(group);
}

// kde-open, not QDesktopServices: that one goes through the desktop portal,
// which asks for an app again and again where several can open the file.
static void startOpening(const QUrl &url, const QString &token)
{
    QProcess process;
    process.setProgram(QStringLiteral("kde-open"));
    process.setArguments({url.toString(QUrl::FullyEncoded)});
    if (!token.isEmpty()) {
        QProcessEnvironment environment = QProcessEnvironment::systemEnvironment();
        environment.insert(QStringLiteral("XDG_ACTIVATION_TOKEN"), token);
        process.setProcessEnvironment(environment);
    }
    if (!process.startDetached())
        QDesktopServices::openUrl(url);
}

void DockConfig::openFile(const QUrl &url, QWindow *window) const
{
    if (!KWindowSystem::isPlatformWayland() || !window || !window->isVisible()) {
        startOpening(url, QString());
        return;
    }
    // Once: with the token, or without it if KWin does not answer.
    auto done = std::make_shared<bool>(false);
    auto start = [url, done](const QString &token) {
        if (*done)
            return;
        *done = true;
        startOpening(url, token);
    };
#if KWINDOWSYSTEM_VERSION >= QT_VERSION_CHECK(6, 19, 0)
    auto *watcher = new QFutureWatcher<QString>(qApp);
    connect(watcher, &QFutureWatcher<QString>::finished, watcher, [watcher, start] {
        start(watcher->future().resultCount() ? watcher->result() : QString());
        watcher->deleteLater();
    });
    watcher->setFuture(KWaylandExtras::xdgActivationToken(window, QString()));
#else
    const quint32 serial = KWaylandExtras::lastInputSerial(window);
    auto *receiver = new QObject(qApp);
    connect(KWaylandExtras::self(), &KWaylandExtras::xdgActivationTokenArrived, receiver,
            [receiver, serial, start](int arrived, const QString &token) {
        if (quint32(arrived) != serial)
            return;
        start(token);
        receiver->deleteLater();
    });
    QTimer::singleShot(2000, receiver, &QObject::deleteLater);
    KWaylandExtras::requestXdgActivationToken(window, serial, QString());
#endif
    QTimer::singleShot(500, qApp, [start] { start(QString()); });
}

static const QString s_windowView = QStringLiteral("org.kde.KWin.Effect.WindowView1");

bool DockConfig::canShowWindows() const
{
    return QDBusConnection::sessionBus().interface()->isServiceRegistered(s_windowView);
}

void DockConfig::showWindows(const QVariantList &ids) const
{
    QStringList handles;
    for (const QVariant &id : ids)
        handles << id.toString();
    QDBusMessage message = QDBusMessage::createMethodCall(s_windowView, QStringLiteral("/org/kde/KWin/Effect/WindowView1"),
                                                          s_windowView, QStringLiteral("activate"));
    message << handles;
    QDBusConnection::sessionBus().asyncCall(message);
}

int DockConfig::cornerRadius() const
{
    // The same default and bounds as the decoration.
    const KConfigGroup group(m_decorationWatcher->config(), QStringLiteral("General"));
    return qBound(14, group.readEntry("CornerRadius", 22), 40);
}

void DockConfig::importFromPlasmoid()
{
    const QStringList files = {QStringLiteral("plasma-local.pacos.shell-appletsrc"),
                               QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc")};
    for (const QString &file : files) {
        KConfig applets(file, KConfig::SimpleConfig);
        const KConfigGroup containments(&applets, QStringLiteral("Containments"));
        for (const QString &c : containments.groupList()) {
            const KConfigGroup list = containments.group(c).group(QStringLiteral("Applets"));
            for (const QString &a : list.groupList()) {
                const KConfigGroup applet = list.group(a);
                if (applet.readEntry("plugin") != QLatin1String("local.pacos.dock"))
                    continue;
                const KConfigGroup general = applet.group(QStringLiteral("Configuration")).group(QStringLiteral("General"));
                m_group.writeEntry("launchers", general.readEntry("launchers", QStringList()));
                m_group.writeEntry("iconSize", general.readEntry("iconSize", 48));
                m_group.writeEntry("magnificationSize", general.readEntry("magnificationSize", 80));
                m_group.writeEntry("launcherCategories", general.readEntry("launcherCategories", false));
                writeNow(m_group);
                return;
            }
        }
    }
}

template<typename T>
bool DockConfig::write(const char *key, const T &value)
{
    if (m_group.readEntry(key, T()) == value && m_group.hasKey(key))
        return false;
    m_group.writeEntry(key, value);
    writeLater(m_group);
    return true;
}

QStringList DockConfig::launchers() const
{
    return m_group.readEntry("launchers", QStringList());
}

void DockConfig::setLaunchers(const QStringList &launchers)
{
    if (write("launchers", launchers))
        Q_EMIT launchersChanged();
}

int DockConfig::iconSize() const
{
    return std::clamp(m_group.readEntry("iconSize", 48), 32, 64);
}

void DockConfig::setIconSize(int size)
{
    if (write("iconSize", size))
        Q_EMIT iconSizeChanged();
}

int DockConfig::magnificationSize() const
{
    return std::clamp(m_group.readEntry("magnificationSize", 80), 32, 96);
}

void DockConfig::setMagnificationSize(int size)
{
    if (write("magnificationSize", size))
        Q_EMIT magnificationSizeChanged();
}

QString DockConfig::visibility() const
{
    const QString value = m_group.readEntry("visibility", QStringLiteral("spaces"));
    static const QStringList modes = {QStringLiteral("spaces"), QStringLiteral("always"), QStringLiteral("autohide")};
    return modes.contains(value) ? value : QStringLiteral("spaces");
}

void DockConfig::setVisibility(const QString &visibility)
{
    if (write("visibility", visibility))
        Q_EMIT visibilityChanged();
}

QString DockConfig::position() const
{
    const QString value = m_group.readEntry("position", QStringLiteral("bottom"));
    static const QStringList edges = {QStringLiteral("bottom"), QStringLiteral("left"), QStringLiteral("right")};
    return edges.contains(value) ? value : QStringLiteral("bottom");
}

bool DockConfig::showRecent() const
{
    return m_group.readEntry("showRecent", true);
}

bool DockConfig::showDownloads() const
{
    return m_group.readEntry("showDownloads", true);
}

void DockConfig::setShowDownloads(bool show)
{
    if (write("showDownloads", show))
        Q_EMIT showDownloadsChanged();
}

QString DockConfig::downloadsView() const
{
    return m_group.readEntry("downloadsView", QString()) == QLatin1String("fan") ? QStringLiteral("fan") : QStringLiteral("grid");
}

bool DockConfig::showIndicators() const
{
    return m_group.readEntry("showIndicators", true);
}

bool DockConfig::iconPlates() const
{
    return m_group.readEntry("iconPlates", true);
}

bool DockConfig::launcherCategories() const
{
    return m_group.readEntry("launcherCategories", false);
}

void DockConfig::setLauncherCategories(bool categories)
{
    if (write("launcherCategories", categories))
        Q_EMIT launcherCategoriesChanged();
}
