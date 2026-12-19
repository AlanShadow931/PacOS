// SPDX-License-Identifier: GPL-3.0-or-later
#include "windowinputregion.h"

#include <QRectF>
#include <QRegion>

WindowInputRegion::WindowInputRegion(QQuickItem *parent)
    : QQuickItem(parent)
{
    m_guard.setInterval(500);
    connect(&m_guard, &QTimer::timeout, this, &WindowInputRegion::apply);
    connect(this, &QQuickItem::windowChanged, this, &WindowInputRegion::attach);
}

WindowInputRegion::~WindowInputRegion()
{
    attach(nullptr);
}

void WindowInputRegion::setRects(const QVariantList &rects)
{
    if (m_rects == rects)
        return;
    m_rects = rects;
    Q_EMIT rectsChanged();
    apply();
}

void WindowInputRegion::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    Q_EMIT activeChanged();
    apply();
}

void WindowInputRegion::attach(QQuickWindow *window)
{
    for (const auto &c : std::as_const(m_connections))
        disconnect(c);
    m_connections.clear();
    if (m_window && m_window != window)
        m_window->setMask(QRegion());
    m_window = window;
    if (!window) {
        m_guard.stop();
        return;
    }
    // Item positions settle during animation; check once per frame (cheap
    // compare) and on a slow timer for resets that cause no new frame.
    m_connections << connect(window, &QQuickWindow::afterAnimating, this, &WindowInputRegion::apply);
    m_connections << connect(window, &QWindow::widthChanged, this, &WindowInputRegion::apply);
    m_connections << connect(window, &QWindow::heightChanged, this, &WindowInputRegion::apply);
    m_guard.start();
    apply();
}

QRegion WindowInputRegion::desiredRegion() const
{
    if (!m_active || !m_window)
        return {};
    QRegion region;
    for (const QVariant &v : m_rects) {
        const QRectF r = v.toRectF();
        if (r.isEmpty())
            continue;
        region += mapRectToScene(r).toAlignedRect();
    }
    region &= QRect(0, 0, m_window->width(), m_window->height());
    // An empty QRegion means "no mask" (the whole window), which is also
    // the safe answer when nothing is laid out yet.
    return region;
}

void WindowInputRegion::apply()
{
    if (!m_window)
        return;
    const QRegion region = desiredRegion();
    if (m_window->mask() != region)
        m_window->setMask(region);
}
