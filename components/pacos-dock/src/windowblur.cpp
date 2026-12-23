// SPDX-License-Identifier: GPL-3.0-or-later
#include "windowblur.h"

#include <KWindowEffects>

#include <cmath>

WindowBlur::WindowBlur(QQuickItem *parent)
    : QQuickItem(parent)
{
    connect(this, &QQuickItem::windowChanged, this, &WindowBlur::attach);
    connect(&m_theme, &Plasma::Theme::themeChanged, this, [this] { apply(true); });
}

WindowBlur::~WindowBlur()
{
    attach(nullptr);
}

void WindowBlur::setMask(const QRegion &mask)
{
    if (m_mask == mask)
        return;
    m_mask = mask;
    Q_EMIT maskChanged();
    apply();
}

void WindowBlur::setRadius(qreal radius)
{
    if (qFuzzyCompare(m_radius, radius))
        return;
    m_radius = radius;
    Q_EMIT radiusChanged();
    apply();
}

// A rounded rectangle as a region, one row of pixels at a time.
static QRegion roundedRegion(const QRect &rect, qreal radius)
{
    const qreal r = qMin(radius, qMin(rect.width(), rect.height()) / 2.0);
    if (r < 1)
        return QRegion(rect);
    QRegion region;
    const int rows = int(std::ceil(r));
    for (int i = 0; i < rows; ++i) {
        const qreal dy = r - (i + 0.5);
        const int inset = int(std::round(r - std::sqrt(qMax(0.0, r * r - dy * dy))));
        const int width = rect.width() - 2 * inset;
        region += QRect(rect.left() + inset, rect.top() + i, width, 1);
        region += QRect(rect.left() + inset, rect.bottom() - i, width, 1);
    }
    region += QRect(rect.left(), rect.top() + rows, rect.width(), rect.height() - 2 * rows);
    return region;
}

void WindowBlur::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    Q_EMIT activeChanged();
    apply();
}

void WindowBlur::attach(QQuickWindow *window)
{
    for (const auto &c : std::as_const(m_connections))
        disconnect(c);
    m_connections.clear();
    if (m_window && m_window != window) {
        KWindowEffects::enableBlurBehind(m_window, false);
        KWindowEffects::enableBackgroundContrast(m_window, false);
    }
    m_window = window;
    m_hasApplied = false;
    if (!window)
        return;
    m_connections << connect(window, &QQuickWindow::afterAnimating, this, [this] { apply(); });
    // The effects are attached to the Wayland surface; send them again
    // once it exists.
    m_connections << connect(window, &QWindow::visibleChanged, this, [this] { apply(true); });
    apply(true);
}

void WindowBlur::apply(bool force)
{
    if (!m_window || !m_window->handle())
        return;
    QRegion region;
    if (m_active) {
        const QPoint origin = mapToScene(QPointF(0, 0)).toPoint();
        const QRectF scene = mapRectToScene(boundingRect());
        // The corners shrink with an item that is scaled down. Both sides
        // count together: on a side edge the Dock is turned, and its width
        // is the height here.
        const qreal sides = width() + height();
        const qreal scale = sides > 0 ? (scene.width() + scene.height()) / sides : 1;
        region = m_mask.isEmpty() ? roundedRegion(scene.toAlignedRect(), m_radius * scale)
                                  : m_mask.translated(origin);
        region &= QRect(0, 0, m_window->width(), m_window->height());
    }
    if (!force && m_hasApplied && region == m_applied)
        return;
    m_applied = region;
    m_hasApplied = true;

    // An empty region would mean the whole window to KWin: switch off instead.
    const bool on = !region.isEmpty();
    KWindowEffects::enableBlurBehind(m_window, on && m_theme.blurBehindEnabled(), region);
    KWindowEffects::enableBackgroundContrast(m_window, on && m_theme.backgroundContrastEnabled(),
                                             m_theme.backgroundContrast(), m_theme.backgroundIntensity(),
                                             m_theme.backgroundSaturation(), region);
}
