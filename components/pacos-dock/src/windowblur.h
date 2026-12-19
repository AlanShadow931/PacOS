// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <Plasma/Theme>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegion>
#include <QtQml/qqmlregistration.h>

// Asks KWin to blur (and contrast, as the Plasma theme says) the window
// behind this item. The shape is the given mask, in this item's
// coordinates, or the item with rounded corners of the given radius. It follows
// the item every frame, so it slides along with the Dock.
class WindowBlur : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QRegion mask READ mask WRITE setMask NOTIFY maskChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // Without a mask: the item's rectangle with corners of this radius.
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)

public:
    explicit WindowBlur(QQuickItem *parent = nullptr);
    ~WindowBlur() override;

    QRegion mask() const { return m_mask; }
    void setMask(const QRegion &mask);
    bool active() const { return m_active; }
    void setActive(bool active);
    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);

Q_SIGNALS:
    void maskChanged();
    void activeChanged();
    void radiusChanged();

private:
    void attach(QQuickWindow *window);
    void apply(bool force = false);

    QRegion m_mask;
    bool m_active = true;
    qreal m_radius = 0;
    QRegion m_applied;
    bool m_hasApplied = false;
    QPointer<QQuickWindow> m_window;
    QList<QMetaObject::Connection> m_connections;
    Plasma::Theme m_theme;
};
