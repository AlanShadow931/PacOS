// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QIcon>
#include <QObject>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

// Gives app icons of every shape the one of the PacOS icons, as macOS does:
// an icon goes on a flat plate, a full shape of one colour gives the plate that
// colour, and one that is a rounded square by itself only takes the plate's
// size and corners. The PacOS icons stay as they are.
class IconPlates : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Counts the changes of the icon theme. Read it where an icon is set, so
    // the icon is set anew: its name is still the same.
    Q_PROPERTY(int theme READ theme NOTIFY themeChanged)

public:
    explicit IconPlates(QObject *parent = nullptr);
    int theme() const { return m_theme; }
    // The icon, given as an icon or its name: in that shape at every size, or
    // as it is.
    Q_INVOKABLE QIcon plated(const QVariant &icon) const;
    Q_INVOKABLE QIcon plain(const QVariant &icon) const;

Q_SIGNALS:
    void themeChanged();

private:
    int m_theme = 0;
};
