// SPDX-License-Identifier: GPL-3.0-or-later
#include "themeicon.h"

#include <KIconEngine>
#include <KIconLoader>

ThemeIcon::ThemeIcon(QObject *parent)
    : QObject(parent)
{
    connect(KIconLoader::global(), &KIconLoader::iconChanged, this, &ThemeIcon::iconChanged);
    connect(KIconLoader::global(), &KIconLoader::iconLoaderSettingsChanged, this, &ThemeIcon::iconChanged);
}

void ThemeIcon::setName(const QString &name)
{
    if (m_name == name)
        return;
    m_name = name;
    Q_EMIT iconChanged();
}

void ThemeIcon::setSize(int size)
{
    if (m_size == size)
        return;
    m_size = size;
    Q_EMIT iconChanged();
}

QIcon ThemeIcon::icon() const
{
    // A negative number is a size here, not a group of icons.
    const QString file = KIconLoader::global()->iconPath(m_name, -m_size, true);
    // Only a vector picture can be drawn at any size.
    if (!file.endsWith(QLatin1String(".svg")) && !file.endsWith(QLatin1String(".svgz")))
        return QIcon::fromTheme(m_name);
    // KDE's own engine gives it the colours of the colour scheme.
    return QIcon(new KIconEngine(file, KIconLoader::global()));
}
