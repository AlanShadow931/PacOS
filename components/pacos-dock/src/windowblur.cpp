// SPDX-License-Identifier: GPL-3.0-or-later
#include "windowblur.h"

#include <KWindowEffects>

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
        region = m_mask.isEmpty() ? QRegion(mapRectToScene(boundingRect()).toAlignedRect())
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
