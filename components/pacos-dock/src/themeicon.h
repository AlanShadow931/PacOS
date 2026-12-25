// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QIcon>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// An icon of the icon theme that keeps one picture at every size. A theme may
// draw an icon anew for each size, as Breeze does for the Trash and folders,
// which would then change while the Dock magnifies them. This one is always
// the picture the theme has for the given size.
class ThemeIcon : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString name MEMBER m_name WRITE setName NOTIFY iconChanged)
    Q_PROPERTY(int size MEMBER m_size WRITE setSize NOTIFY iconChanged)
    Q_PROPERTY(QIcon icon READ icon NOTIFY iconChanged)

public:
    explicit ThemeIcon(QObject *parent = nullptr);
    void setName(const QString &name);
    void setSize(int size);
    QIcon icon() const;

Q_SIGNALS:
    void iconChanged();

private:
    QString m_name;
    int m_size = 48;
};
