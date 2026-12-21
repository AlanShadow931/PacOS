// SPDX-License-Identifier: GPL-3.0-or-later
// The Wallpaper page. System Settings' own Wallpaper page reads only the
// default Plasma desktop's layout file, so under the PacOS shell it shows
// nothing; this one asks plasmashell over D-Bus, whichever shell it runs.
#include <KPluginFactory>
#include <KAboutData>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QDBusArgument>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QRegularExpression>
#include <QScreen>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>

static const QString imagePlugin = QStringLiteral("org.kde.image");
static const QStringList imageFilters = {QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.png"),
                                         QStringLiteral("*.webp"), QStringLiteral("*.avif"), QStringLiteral("*.jxl")};

// A path without file:// and without a trailing slash, so that the forms
// Plasma stores compare equal.
static QString plainPath(const QString &value)
{
    QString path = value.startsWith(QStringLiteral("file:")) ? QUrl(value).toLocalFile() : value;
    while (path.size() > 1 && path.endsWith(QLatin1Char('/')))
        path.chop(1);
    return path;
}

// The image of a wallpaper package to show as its thumbnail: the smallest
// one at least 1280 px wide, or else the widest. Sizes come from the
// WIDTHxHEIGHT file names packages use.
static QString packageImage(const QString &folder)
{
    const QFileInfoList files = QDir(folder).entryInfoList(imageFilters, QDir::Files);
    QString best;
    int bestWidth = 0;
    static const QRegularExpression size(QStringLiteral("^(\\d+)x(\\d+)$"));
    for (const QFileInfo &file : files) {
        const auto match = size.match(file.completeBaseName());
        const int width = match.hasMatch() ? match.captured(1).toInt() : 1280;
        const int height = match.hasMatch() ? match.captured(2).toInt() : 720;
        if (height > width) // portrait, for phones
            continue;
        const bool better = best.isEmpty() || (width >= 1280 && (bestWidth < 1280 || width < bestWidth))
            || (bestWidth < 1280 && width > bestWidth);
        if (better) {
            best = file.absoluteFilePath();
            bestWidth = width;
        }
    }
    return best;
}

class WallpaperKcm : public KQuickConfigModule
{
    Q_OBJECT
    // Each: name, author, path (what Plasma stores), preview and
    // previewDark (image files; previewDark empty when there is none).
    Q_PROPERTY(QVariantList wallpapers READ wallpapers NOTIFY wallpapersChanged)
    Q_PROPERTY(QString selected READ selected NOTIFY selectedChanged)
    // False when plasmashell is not running or the desktop shows something
    // other than an image, such as a slideshow.
    Q_PROPERTY(bool available READ available NOTIFY selectedChanged)

public:
    WallpaperKcm(QObject *parent, const KPluginMetaData &data)
        : KQuickConfigModule(parent, data)
    {
        setButtons(Apply | Default);
    }

    QVariantList wallpapers() const { return m_wallpapers; }
    QString selected() const { return m_selected; }
    bool available() const { return m_available; }

    Q_INVOKABLE void select(const QString &path)
    {
        setSelected(plainPath(path));
    }

    // A picture of the user's own, as on macOS: Add Photo.
    Q_INVOKABLE void addImage(const QUrl &url)
    {
        const QString path = plainPath(url.toLocalFile());
        if (path.isEmpty())
            return;
        addWallpaper(path);
        setSelected(path);
    }

    // The desktop's own settings, for slideshows, the position and the other
    // options of Plasma's image wallpaper.
    Q_INVOKABLE void openDesktopSettings()
    {
        QDBusInterface shell(QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"),
                             QStringLiteral("org.kde.PlasmaShell"));
        shell.call(QStringLiteral("evaluateScript"),
                   QStringLiteral("var d = desktopForScreen(0) || desktops()[0]; if (d) d.showConfigurationInterface();"));
    }

    void load() override
    {
        scan();
        QDBusInterface shell(QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"),
                             QStringLiteral("org.kde.PlasmaShell"));
        const QDBusReply<QVariantMap> reply = shell.call(QStringLiteral("wallpaper"), uint(0));
        QString current;
        m_available = reply.isValid() && reply.value().value(QStringLiteral("wallpaperPlugin")).toString() == imagePlugin;
        if (m_available) {
            current = plainPath(reply.value().value(QStringLiteral("Image")).toString());
            if (!current.isEmpty())
                addWallpaper(current);
        }
        m_saved = current;
        setSelected(current);
        Q_EMIT selectedChanged();
    }

    void save() override
    {
        if (m_selected.isEmpty())
            return;
        QDBusInterface shell(QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"),
                             QStringLiteral("org.kde.PlasmaShell"));
        const QVariantMap parameters{{QStringLiteral("Image"), QUrl::fromLocalFile(m_selected).toString()}};
        // Every screen gets it, as on macOS by default.
        const int screens = std::max<int>(1, QGuiApplication::screens().size());
        for (int screen = 0; screen < screens; ++screen)
            shell.call(QStringLiteral("setWallpaper"), imagePlugin, parameters, uint(screen));
        m_saved = m_selected;
        m_available = true;
        setSelected(m_selected);
        Q_EMIT selectedChanged();
    }

    void defaults() override
    {
        setSelected(defaultWallpaper());
    }

Q_SIGNALS:
    void wallpapersChanged();
    void selectedChanged();

private:
    // PacOS Dunes, or Plasma's own default without it.
    static QString defaultWallpaper()
    {
        for (const auto &name : {QStringLiteral("wallpapers/PacOS-Dunes"), QStringLiteral("wallpapers/Next")}) {
            const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, name, QStandardPaths::LocateDirectory);
            if (!path.isEmpty())
                return plainPath(path);
        }
        return {};
    }

    void setSelected(const QString &path)
    {
        if (path != m_selected) {
            m_selected = path;
            Q_EMIT selectedChanged();
        }
        setNeedsSave(m_selected != m_saved && !m_selected.isEmpty());
        setRepresentsDefaults(m_selected == defaultWallpaper());
    }

    QVariantMap entryFor(const QString &path) const
    {
        const QFileInfo info(path);
        if (info.isDir()) {
            const QString preview = packageImage(path + QStringLiteral("/contents/images"));
            if (preview.isEmpty())
                return {};
            const KPluginMetaData metadata = KPluginMetaData::fromJsonFile(path + QStringLiteral("/metadata.json"));
            const QString name = metadata.isValid() && !metadata.name().isEmpty() ? metadata.name() : info.fileName();
            const QString author = metadata.isValid() && !metadata.authors().isEmpty() ? metadata.authors().constFirst().name() : QString();
            return {{QStringLiteral("name"), name},
                    {QStringLiteral("author"), author},
                    {QStringLiteral("path"), path},
                    {QStringLiteral("preview"), QUrl::fromLocalFile(preview)},
                    {QStringLiteral("previewDark"), packageImage(path + QStringLiteral("/contents/images_dark")).isEmpty()
                         ? QVariant(QUrl())
                         : QVariant(QUrl::fromLocalFile(packageImage(path + QStringLiteral("/contents/images_dark"))))}};
        }
        if (info.isFile()) {
            return {{QStringLiteral("name"), info.completeBaseName()},
                    {QStringLiteral("author"), QString()},
                    {QStringLiteral("path"), path},
                    {QStringLiteral("preview"), QUrl::fromLocalFile(path)},
                    {QStringLiteral("previewDark"), QUrl()}};
        }
        return {};
    }

    void addWallpaper(const QString &path)
    {
        for (const QVariant &entry : std::as_const(m_wallpapers))
            if (entry.toMap().value(QStringLiteral("path")).toString() == path)
                return;
        const QVariantMap entry = entryFor(path);
        if (entry.isEmpty())
            return;
        m_wallpapers.append(entry);
        Q_EMIT wallpapersChanged();
    }

    // The wallpaper folders of the user and the system, the user's first:
    // PacOS's, then the rest by name.
    void scan()
    {
        QList<QVariantMap> found;
        QStringList seen;
        const QStringList roots = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("wallpapers"),
                                                            QStandardPaths::LocateDirectory);
        for (const QString &root : roots) {
            const QDir dir(root);
            for (const QFileInfo &info : dir.entryInfoList(QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot, QDir::Name)) {
                if (info.isFile() && !QDir::match(imageFilters, info.fileName()))
                    continue;
                // A package in the user's folder hides the system's copy.
                if (seen.contains(info.fileName()))
                    continue;
                const QVariantMap entry = entryFor(plainPath(info.absoluteFilePath()));
                if (entry.isEmpty())
                    continue;
                seen.append(info.fileName());
                found.append(entry);
            }
        }
        std::stable_sort(found.begin(), found.end(), [](const QVariantMap &a, const QVariantMap &b) {
            const bool pacosA = QFileInfo(a.value(QStringLiteral("path")).toString()).fileName().startsWith(QStringLiteral("PacOS-"));
            const bool pacosB = QFileInfo(b.value(QStringLiteral("path")).toString()).fileName().startsWith(QStringLiteral("PacOS-"));
            if (pacosA != pacosB)
                return pacosA;
            return a.value(QStringLiteral("name")).toString().localeAwareCompare(b.value(QStringLiteral("name")).toString()) < 0;
        });
        m_wallpapers.clear();
        for (const QVariantMap &entry : found)
            m_wallpapers.append(entry);
        Q_EMIT wallpapersChanged();
    }

    QVariantList m_wallpapers;
    QString m_selected;
    QString m_saved;
    bool m_available = false;
};

K_PLUGIN_CLASS_WITH_JSON(WallpaperKcm, "kcm_pacos_wallpaper.json")

#include "wallpaper.moc"
