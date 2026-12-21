// SPDX-License-Identifier: GPL-3.0-or-later
#include "dockconfig.h"

#include <KConfig>
#include <kconfig_version.h>
#include <QProcess>
#include <QRegularExpression>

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
            else if (name == "showIndicators") Q_EMIT showIndicatorsChanged();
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
    QString id = url;
    id.remove(QRegularExpression(QStringLiteral("^(applications:|file://)")));
    id = id.section(QLatin1Char('/'), -1).section(QLatin1Char('?'), 0, 0);
    id.remove(QRegularExpression(QStringLiteral("\\.desktop$")));
    if (id.isEmpty())
        return false;
    return QProcess::startDetached(QStringLiteral("kstart"), {QStringLiteral("--application"), id});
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

bool DockConfig::showIndicators() const
{
    return m_group.readEntry("showIndicators", true);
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
