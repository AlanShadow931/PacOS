// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

// How many pixels of the screen one unit is in the window this item is in.
// Screen.devicePixelRatio does not say so on a screen scaled by a fraction,
// and windows have a property for it only since Qt 6.11.
class PixelRatio : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(qreal value READ value NOTIFY valueChanged)

public:
    using QQuickItem::QQuickItem;
    qreal value() const { return m_value; }

Q_SIGNALS:
    void valueChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override
    {
        QQuickItem::itemChange(change, data);
        if (change == ItemDevicePixelRatioHasChanged)
            setValue(data.realValue);
        else if (change == ItemSceneChange && data.window)
            setValue(data.window->effectiveDevicePixelRatio());
    }

private:
    void setValue(qreal value)
    {
        if (value <= 0 || qFuzzyCompare(m_value, value))
            return;
        m_value = value;
        Q_EMIT valueChanged();
    }

    qreal m_value = 1;
};
