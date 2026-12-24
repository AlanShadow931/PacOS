// SPDX-License-Identifier: GPL-3.0-or-later
#include "glass.h"

#include <KWindowEffects>
#include <KWindowShadow>

#include <QImage>
#include <QPainter>
#include <QSettings>
#include <QStandardPaths>
#include <QWindow>

#include <cmath>

static constexpr int ShadowPad = 36;

Glass Glass::current()
{
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QSettings decoration(config + QStringLiteral("/pacosdecorationrc"), QSettings::IniFormat);
    const QSettings dock(config + QStringLiteral("/pacos-dockrc"), QSettings::IniFormat);
    Glass glass;
    glass.radius = qBound(14, decoration.value(QStringLiteral("CornerRadius"), 22).toInt(), 40);
    glass.opacity = qBound(0.8, dock.value(QStringLiteral("glassOpacity"), 60).toInt() / 100.0, 1.0);
    glass.highlight = qBound(0, dock.value(QStringLiteral("glassHighlight"), 100).toInt(), 200) / 100.0;
    return glass;
}

// A rounded rectangle as a region, one row of pixels at a time.
static QRegion roundedRegion(const QRect &rect, int radius)
{
    QRegion region(rect.adjusted(0, radius, 0, -radius));
    for (int i = 0; i < radius; ++i) {
        const qreal dy = radius - (i + 0.5);
        const int inset = int(std::ceil(radius - std::sqrt(radius * radius - dy * dy)));
        region += QRect(rect.left() + inset, rect.top() + i, rect.width() - 2 * inset, 1);
        region += QRect(rect.left() + inset, rect.bottom() - i, rect.width() - 2 * inset, 1);
    }
    return region;
}

// The shadow of the PacOS window decoration, as the eight pieces around the
// window. Nothing of it is under the glass.
static KWindowShadow *makeShadow(int radius, QObject *parent)
{
    const int corner = ShadowPad + radius;
    const int size = 2 * corner + 1;
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    for (int i = ShadowPad; i >= 1; --i) {
        const qreal t = qreal(i) / ShadowPad;
        p.setBrush(QColor(0, 0, 0, int(0.55 * 0.14 * (1 - t) * (1 - t) * 255)));
        p.drawRoundedRect(QRectF(ShadowPad, ShadowPad + 8, size - 2 * ShadowPad, size - 2 * ShadowPad - 8).adjusted(-i, -i, i, i),
                          radius + i, radius + i);
    }
    p.setCompositionMode(QPainter::CompositionMode_Clear);
    p.setBrush(Qt::black);
    p.drawRoundedRect(QRectF(ShadowPad, ShadowPad, size - 2 * ShadowPad, size - 2 * ShadowPad), radius, radius);
    p.end();

    const auto tile = [&image](int x, int y, int width, int height) {
        auto tile = KWindowShadowTile::Ptr::create();
        tile->setImage(image.copy(x, y, width, height));
        return tile;
    };
    auto *shadow = new KWindowShadow(parent);
    const int far = corner + 1;
    shadow->setTopLeftTile(tile(0, 0, corner, corner));
    shadow->setTopTile(tile(corner, 0, 1, corner));
    shadow->setTopRightTile(tile(far, 0, corner, corner));
    shadow->setRightTile(tile(far, corner, corner, 1));
    shadow->setBottomRightTile(tile(far, far, corner, corner));
    shadow->setBottomTile(tile(corner, far, 1, corner));
    shadow->setBottomLeftTile(tile(0, far, corner, corner));
    shadow->setLeftTile(tile(0, corner, corner, 1));
    shadow->setPadding(QMargins(ShadowPad, ShadowPad, ShadowPad, ShadowPad));
    return shadow;
}

void blurBehind(QWindow *window, int radius)
{
    KWindowEffects::enableBlurBehind(window, true, roundedRegion(QRect(QPoint(0, 0), window->size()), radius));
}

void castShadow(QWindow *window, int radius)
{
    static const QString name = QStringLiteral("pacosAlertShadow");
    delete window->findChild<KWindowShadow *>(name, Qt::FindDirectChildrenOnly);
    auto *shadow = makeShadow(radius, window);
    shadow->setObjectName(name);
    shadow->setWindow(window);
    shadow->create();
}
