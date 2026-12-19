// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Limits where the window containing this item accepts pointer input.
// On Wayland this becomes the surface's input region: outside the given
// rectangles the pointer passes through and the window gets a Leave event.
class WindowInputRegion : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    // Rectangles in this item's coordinates; their union accepts input.
    Q_PROPERTY(QVariantList rects READ rects WRITE setRects NOTIFY rectsChanged)
    // When false the whole window accepts input again.
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

public:
    explicit WindowInputRegion(QQuickItem *parent = nullptr);
    ~WindowInputRegion() override;

    QVariantList rects() const { return m_rects; }
    void setRects(const QVariantList &rects);
    bool active() const { return m_active; }
    void setActive(bool active);

Q_SIGNALS:
    void rectsChanged();
    void activeChanged();

private:
    void attach(QQuickWindow *window);
    void apply();
    QRegion desiredRegion() const;

    QVariantList m_rects;
    bool m_active = true;
    QPointer<QQuickWindow> m_window;
    QList<QMetaObject::Connection> m_connections;
    // The host (Plasma's PanelView) resets the mask on its own; restore ours.
    QTimer m_guard;
};
