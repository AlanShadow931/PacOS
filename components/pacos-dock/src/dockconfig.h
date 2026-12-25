// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KConfigGroup>
#include <KConfigWatcher>
#include <KSharedConfig>
#include <QObject>
#include <QStringList>
#include <QUrl>
#include <QVariantList>
#include <QWindow>
#include <QtQml/qqmlregistration.h>

// Settings of the standalone Dock, kept in ~/.config/pacos-dockrc.
// On first start the pinned apps and sizes are taken over from the
// PacOS Dock plasmoid, so switching keeps the same Dock.
class DockConfig : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QStringList launchers READ launchers WRITE setLaunchers NOTIFY launchersChanged)
    Q_PROPERTY(int iconSize READ iconSize WRITE setIconSize NOTIFY iconSizeChanged)
    Q_PROPERTY(int magnificationSize READ magnificationSize WRITE setMagnificationSize NOTIFY magnificationSizeChanged)
    // "spaces": shown, with windows kept clear of it, except on a PacOS
    // Spaces desktop (a maximized window's own desktop), where it hides;
    // "always": shown everywhere; "autohide": hidden until the pointer
    // reaches the screen edge.
    Q_PROPERTY(QString visibility READ visibility WRITE setVisibility NOTIFY visibilityChanged)
    Q_PROPERTY(bool launcherCategories READ launcherCategories WRITE setLauncherCategories NOTIFY launcherCategoriesChanged)
    // Screen edge the Dock sits on: "bottom", "left" or "right".
    Q_PROPERTY(QString position READ position NOTIFY positionChanged)
    // Recently used apps after the pinned ones, as macOS shows them.
    Q_PROPERTY(bool showRecent READ showRecent NOTIFY showRecentChanged)
    // The newest downloads beside the Trash, and how they open: "grid" or
    // "fan". A Dock on a side edge always opens the grid.
    Q_PROPERTY(bool showDownloads READ showDownloads WRITE setShowDownloads NOTIFY showDownloadsChanged)
    Q_PROPERTY(QString downloadsView READ downloadsView NOTIFY downloadsViewChanged)
    // A dot under the icon of each open app.
    Q_PROPERTY(bool showIndicators READ showIndicators NOTIFY showIndicatorsChanged)
    // App icons on plates of the PacOS icons' shape, in the Dock and the launchpad.
    Q_PROPERTY(bool iconPlates READ iconPlates NOTIFY iconPlatesChanged)
    // Opacity of the Dock and launchpad glass, in percent (20-100).
    Q_PROPERTY(int glassOpacity READ glassOpacity WRITE setGlassOpacity NOTIFY glassOpacityChanged)
    // Strength of the frosted glass sheen and light rim, in percent (0-200).
    Q_PROPERTY(int glassHighlight READ glassHighlight NOTIFY glassHighlightChanged)
    // Corner radius of the PacOS window decoration (pacosdecorationrc), so
    // the launchpad's corners match the windows'. Follows changes to that file.
    Q_PROPERTY(int cornerRadius READ cornerRadius NOTIFY cornerRadiusChanged)
    // Name prefix of PacOS Spaces desktops, as install.sh set it for the
    // PacOS Spaces script in kwinrc.
    Q_PROPERTY(QString spacePrefix READ spacePrefix CONSTANT)

public:
    explicit DockConfig(QObject *parent = nullptr);

    QStringList launchers() const;
    void setLaunchers(const QStringList &launchers);
    int iconSize() const;
    void setIconSize(int size);
    int magnificationSize() const;
    void setMagnificationSize(int size);
    QString visibility() const;
    void setVisibility(const QString &visibility);
    bool launcherCategories() const;
    void setLauncherCategories(bool categories);
    QString position() const;
    bool showRecent() const;
    bool showDownloads() const;
    void setShowDownloads(bool show);
    QString downloadsView() const;
    bool showIndicators() const;
    bool iconPlates() const;
    int glassOpacity() const;
    void setGlassOpacity(int opacity);
    int glassHighlight() const;
    int cornerRadius() const;
    QString spacePrefix() const;
    // Opens the Dock page of System Settings.
    Q_INVOKABLE void openSettings() const;
    // Starts an app from its launcher URL (applications:<id>.desktop or a
    // desktop file), for an app the recent-use history does not list.
    Q_INVOKABLE bool launchApp(const QString &url) const;
    // Whether the app's desktop file keeps it out of menus.
    Q_INVOKABLE bool isHiddenApp(const QString &url) const;
    // The recent apps of the last session, newest first, as {url, label,
    // icon}, without those that are no longer installed. Plasma's history
    // lists only apps started from Plasma, so the Dock keeps its own list,
    // in ~/.local/state/pacos/dockrc.
    Q_INVOKABLE QVariantList savedRecent() const;
    Q_INVOKABLE void saveRecent(const QStringList &urls) const;
    // Opens a file or folder with its default app. The window, which has to
    // stay until the app is started, lets that app come to the front.
    Q_INVOKABLE void openFile(const QUrl &url, QWindow *window) const;
    // Lays the given windows out side by side (KWin's Present Windows), if
    // that effect is on. The ids are the task manager's.
    Q_INVOKABLE bool canShowWindows() const;
    Q_INVOKABLE void showWindows(const QVariantList &ids) const;

Q_SIGNALS:
    void launchersChanged();
    void iconSizeChanged();
    void magnificationSizeChanged();
    void visibilityChanged();
    void launcherCategoriesChanged();
    void positionChanged();
    void showRecentChanged();
    void showDownloadsChanged();
    void downloadsViewChanged();
    void showIndicatorsChanged();
    void iconPlatesChanged();
    void glassOpacityChanged();
    void glassHighlightChanged();
    void cornerRadiusChanged();

private:
    void importFromPlasmoid();
    template<typename T>
    bool write(const char *key, const T &value);

    KSharedConfig::Ptr m_config;
    KConfigGroup m_group;
    KConfigWatcher::Ptr m_watcher;
    KConfigWatcher::Ptr m_decorationWatcher;
};
