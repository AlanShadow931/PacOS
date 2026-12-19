// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KConfigGroup>
#include <KSharedConfig>
#include <QObject>
#include <QStringList>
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
    Q_PROPERTY(bool autoHide READ autoHide WRITE setAutoHide NOTIFY autoHideChanged)
    Q_PROPERTY(bool launcherCategories READ launcherCategories WRITE setLauncherCategories NOTIFY launcherCategoriesChanged)

public:
    explicit DockConfig(QObject *parent = nullptr);

    QStringList launchers() const;
    void setLaunchers(const QStringList &launchers);
    int iconSize() const;
    void setIconSize(int size);
    int magnificationSize() const;
    void setMagnificationSize(int size);
    bool autoHide() const;
    void setAutoHide(bool autoHide);
    bool launcherCategories() const;
    void setLauncherCategories(bool categories);

Q_SIGNALS:
    void launchersChanged();
    void iconSizeChanged();
    void magnificationSizeChanged();
    void autoHideChanged();
    void launcherCategoriesChanged();

private:
    void importFromPlasmoid();
    template<typename T>
    bool write(const char *key, const T &value);

    KSharedConfig::Ptr m_config;
    KConfigGroup m_group;
};
