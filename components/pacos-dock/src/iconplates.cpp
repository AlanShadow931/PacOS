// SPDX-License-Identifier: GPL-3.0-or-later
#include "iconplates.h"

#include <KIconLoader>
#include <QHash>
#include <QIconEngine>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <QPixmap>

#include <algorithm>
#include <cmath>

namespace
{
// The plate of the PacOS icons, as in scripts/draw-icons.py: 92 of the 96
// units of an icon, with corners that ease into the sides.
constexpr qreal Grid = 96, Edge = 2, Side = Grid - 2 * Edge, Corner = 27, Control = 7.2;
const QColor Paper(0xf4, 0xf5, 0xfa), Navy(0x2c, 0x31, 0x45);
// The room a picture leaves to the plate's edge on every side. The plate less
// that room is a square with round corners, which hold a circle of this radius.
constexpr qreal Room = 5.5, Reach = Side / 2 - Room, Round = 22 - Room;

QPainterPath platePath(qreal size)
{
    const qreal a = Edge, b = Grid - Edge;
    QPainterPath path;
    path.moveTo(a + Corner, a);
    path.lineTo(b - Corner, a);
    path.cubicTo(b - Control, a, b, a + Control, b, a + Corner);
    path.lineTo(b, b - Corner);
    path.cubicTo(b, b - Control, b - Control, b, b - Corner, b);
    path.lineTo(a + Corner, b);
    path.cubicTo(a + Control, b, a, b - Control, a, b - Corner);
    path.lineTo(a, a + Corner);
    path.cubicTo(a, a + Control, a + Control, a, a + Corner, a);
    return QTransform::fromScale(size / Grid, size / Grid).map(path);
}

// What an icon looks like, measured once for each icon theme.
struct Look {
    enum Kind { Leave, Square, Other } kind = Leave;
    QRectF box; // of the visible part, from 0 to 1
    QColor plate, plateEnd; // at the top and the bottom of that part
    qreal size = 0; // of the whole icon, in units of the grid
};

// The corners of the smallest shape without dents that holds the points, which
// come sorted by y and then by x.
QList<QPointF> outline(const QList<QPointF> &points)
{
    QList<QPointF> hull;
    const auto turn = [](QPointF o, QPointF a, QPointF b) {
        return (a.x() - o.x()) * (b.y() - o.y()) - (a.y() - o.y()) * (b.x() - o.x());
    };
    const auto side = [&](auto from, auto to) {
        const qsizetype start = hull.size();
        for (auto p = from; p != to; ++p) {
            while (hull.size() >= start + 2 && turn(hull[hull.size() - 2], hull.last(), *p) >= 0)
                hull.removeLast();
            hull.append(*p);
        }
        hull.removeLast();
    };
    side(points.cbegin(), points.cend());
    side(points.crbegin(), points.crend());
    return hull;
}

qreal areaOf(const QList<QPointF> &shape)
{
    qreal area = 0;
    for (qsizetype i = 0; i < shape.size(); ++i) {
        const QPointF a = shape[i], b = shape[(i + 1) % shape.size()];
        area += a.x() * b.y() - a.y() * b.x();
    }
    return std::abs(area) / 2;
}

// The largest factor at which the shape, around its middle, keeps its room to
// the plate's edge, at the corners too.
qreal fit(const QList<QPointF> &shape, QPointF middle)
{
    const auto fits = [&](qreal k) {
        return std::all_of(shape.cbegin(), shape.cend(), [&](QPointF p) {
            const qreal x = std::abs(p.x() - middle.x()) * k, y = std::abs(p.y() - middle.y()) * k;
            const qreal cx = x - (Reach - Round), cy = y - (Reach - Round);
            return x <= Reach && y <= Reach && (cx <= 0 || cy <= 0 || std::hypot(cx, cy) <= Round);
        });
    };
    qreal low = 0, high = Grid;
    for (int i = 0; i < 24; ++i) {
        const qreal k = (low + high) / 2;
        (fits(k) ? low : high) = k;
    }
    return low;
}

// Whether the picture is a badge: a full shape such as a disc, of one colour
// (or one that changes from top to bottom) along its edge, with something on
// it. That colour then covers the plate, and the shape goes up in it.
bool badge(const QImage &image, const QList<QPointF> &shape, QPointF middle, qint64 solid, Look &look)
{
    const qreal wide = look.box.width(), high = look.box.height();
    if (std::min(wide, high) < 0.6 * std::max(wide, high) || solid < 0.94 * areaOf(shape))
        return false;
    // The colour along the edge, a little inside it.
    QList<std::pair<qreal, QColor>> edge;
    for (qsizetype i = 0; i < shape.size(); ++i) {
        const QPointF a = shape[i], b = shape[(i + 1) % shape.size()];
        const int steps = std::max(1, int(std::hypot(b.x() - a.x(), b.y() - a.y()) / 2));
        for (int step = 0; step < steps; ++step) {
            const QPointF p = middle + (a + (b - a) * step / steps - middle) * 0.94;
            const QColor c = image.pixelColor(p.toPoint());
            if (c.alpha() > 200)
                edge.append({p.y(), c});
        }
    }
    if (edge.size() < 20)
        return false;
    // The straight line nearest to each channel, from top to bottom; then once
    // more without the places where the picture itself meets the edge.
    qreal at[3], slope[3], my = 0;
    const auto level = [&](int i, qreal y) { return std::clamp(at[i] + slope[i] * (y - my), 0.0, 255.0); };
    const auto away = [&](const QColor &c, qreal y) {
        return std::hypot(c.red() - level(0, y), c.green() - level(1, y), c.blue() - level(2, y));
    };
    const qsizetype all = edge.size();
    for (int pass = 0; pass < 2; ++pass) {
        if (pass)
            edge.removeIf([&](const auto &e) { return away(e.second, e.first) > 60; });
        if (edge.size() < 0.93 * all)
            return false;
        const qreal n = edge.size();
        qreal yy = 0;
        my = 0;
        for (const auto &e : edge)
            my += e.first / n;
        for (const auto &e : edge)
            yy += (e.first - my) * (e.first - my);
        for (int i = 0; i < 3; ++i) {
            const auto channel = [i](const QColor &c) { return i == 0 ? c.red() : i == 1 ? c.green() : c.blue(); };
            at[i] = slope[i] = 0;
            for (const auto &e : edge)
                at[i] += channel(e.second) / n;
            for (const auto &e : edge)
                slope[i] += (e.first - my) * (channel(e.second) - at[i]) / yy;
        }
    }
    qreal off = 0;
    for (const auto &e : edge)
        off += std::pow(away(e.second, e.first), 2) / edge.size();
    // A white edge gives the plate it would have anyway.
    if (std::sqrt(off) > 30 || std::min({at[0], at[1], at[2]}) > 215)
        return false;
    // Something has to stand out from that colour.
    qint64 other = 0;
    for (int y = 0; y < image.height(); ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < image.width(); ++x)
            other += qAlpha(row[x]) >= 80 && std::abs(qRed(row[x]) - level(0, y)) + std::abs(qGreen(row[x]) - level(1, y)) + std::abs(qBlue(row[x]) - level(2, y)) > 120;
    }
    if (other < 0.03 * solid)
        return false;
    const qreal half = middle.y() - shape.first().y();
    look.plate = QColor(level(0, middle.y() - half), level(1, middle.y() - half), level(2, middle.y() - half));
    look.plateEnd = QColor(level(0, middle.y() + half), level(1, middle.y() + half), level(2, middle.y() + half));
    return true;
}

Look measure(const QIcon &icon)
{
    constexpr int N = 128;
    const QImage image = icon.pixmap(QSize(N, N), 1.0).toImage().convertToFormat(QImage::Format_ARGB32);
    const int w = image.width(), h = image.height();
    int left = w, top = h, right = -1, bottom = -1;
    qint64 alpha = 0, solid = 0, bright = 0;
    QList<QPointF> ends;
    for (int y = 0; y < h; ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        int first = w, last = -1;
        for (int x = 0; x < w; ++x) {
            const int a = qAlpha(row[x]);
            alpha += a;
            if (a < 80)
                continue;
            first = std::min(first, x);
            last = x;
            top = std::min(top, y);
            bottom = std::max(bottom, y);
            ++solid;
            bright += qGray(row[x]) > 190;
        }
        if (last < 0)
            continue;
        left = std::min(left, first);
        right = std::max(right, last);
        for (int edge : {y, y + 1})
            ends << QPointF(first, edge) << QPointF(last + 1, edge);
    }
    Look look;
    if (right < left)
        return look;
    const int bw = right - left + 1, bh = bottom - top + 1, longest = std::max(w, h);
    // A small icon stays in the middle of the square the engine draws.
    look.box = QRectF((left + (longest - w) / 2.0) / longest, (top + (longest - h) / 2.0) / longest,
                      qreal(bw) / longest, qreal(bh) / longest);
    const bool square = std::abs(bw - bh) <= 0.03 * longest && alpha > 0.9 * 255 * bw * bh;
    if (!square) {
        look.kind = Look::Other;
        std::sort(ends.begin(), ends.end(), [](QPointF a, QPointF b) { return a.y() != b.y() ? a.y() < b.y() : a.x() < b.x(); });
        const QList<QPointF> shape = outline(ends);
        const QPointF middle(left + bw / 2.0, top + bh / 2.0);
        if (badge(image, shape, middle, solid, look)) {
            look.size = Side * 1.01 * longest / std::max(bw, bh);
            return look;
        }
        // A light picture, such as a white symbol, needs a dark plate.
        look.plate = look.plateEnd = bright > solid / 2 ? Navy : Paper;
        look.size = fit(shape, middle) * longest;
        return look;
    }
    if (std::abs(look.box.width() - Side / Grid) < 0.015 && std::abs(look.box.x() - Edge / Grid) < 0.015) {
        // It may have the plate's own shape already: see one corner.
        const auto opaque = [&](qreal x, qreal y) { return image.pixelColor(int(x * w), int(y * h)).alpha() > 128; };
        if (!opaque(0.06, 0.06) && opaque(0.105, 0.105))
            return look;
    }
    look.kind = Look::Square;
    // Its own colour near the edge fills corners rounder than the plate's.
    int r = 0, g = 0, b = 0, n = 0;
    for (int x = left + bw / 4; x < right - bw / 4; ++x) {
        for (int y : {top + bh / 25 + 1, bottom - bh / 25 - 1}) {
            const QColor c = image.pixelColor(x, y);
            r += c.red(), g += c.green(), b += c.blue(), ++n;
        }
    }
    look.plate = look.plateEnd = n ? QColor(r / n, g / n, b / n) : Paper;
    look.size = Side * 1.01 / std::max(look.box.width(), look.box.height());
    return look;
}

class PlateEngine : public QIconEngine
{
public:
    explicit PlateEngine(const QIcon &icon)
        : m_icon(icon)
    {
    }

    QPixmap pixmap(const QSize &size, QIcon::Mode mode, QIcon::State state) override
    {
        const int side = std::min(size.width(), size.height());
        if (side <= 0)
            return {};
        QIcon icon = m_icon;
        Look look = lookOf(icon);
        if (look.box.isNull()) { // an app whose icon is missing
            icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
            look = lookOf(icon);
        }
        if (look.kind == Look::Leave)
            return icon.pixmap(QSize(side, side), 1.0, mode, state);
        QImage content(side, side, QImage::Format_ARGB32_Premultiplied);
        {
            QPainter painter(&content);
            const qreal half = side * look.size / Grid * look.box.height() / 2;
            QLinearGradient colour(0, side / 2.0 - half, 0, side / 2.0 + half);
            colour.setColorAt(0, look.plate);
            colour.setColorAt(1, look.plateEnd);
            painter.fillRect(content.rect(), colour);
            const int drawn = qRound(side * look.size / Grid);
            const QPixmap picture = icon.pixmap(QSize(drawn, drawn), 1.0, mode, state);
            const QPointF middle = look.box.center() * drawn;
            // An icon with no size this large comes smaller; scale it up.
            const QRect target(qRound(side / 2.0 - middle.x()), qRound(side / 2.0 - middle.y()), drawn, drawn);
            painter.setRenderHint(QPainter::SmoothPixmapTransform);
            painter.drawPixmap(target, picture);
        }
        QPixmap result(side, side);
        result.fill(Qt::transparent);
        QPainter painter(&result);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.fillPath(platePath(side), QBrush(content));
        return result;
    }

    QPixmap scaledPixmap(const QSize &size, QIcon::Mode mode, QIcon::State state, qreal) override
    {
        return pixmap(size, mode, state);
    }

    void paint(QPainter *painter, const QRect &rect, QIcon::Mode mode, QIcon::State state) override
    {
        const qreal ratio = painter->device() ? painter->device()->devicePixelRatio() : 1;
        painter->drawPixmap(rect, pixmap((QSizeF(rect.size()) * ratio).toSize(), mode, state));
    }

    QSize actualSize(const QSize &size, QIcon::Mode, QIcon::State) override { return size; }
    bool isNull() override { return false; }
    QString key() const override { return QStringLiteral("PacOSPlate"); }
    QIconEngine *clone() const override { return new PlateEngine(m_icon); }

private:
    static Look lookOf(const QIcon &icon)
    {
        static QHash<QString, Look> looks;
        const QString name = icon.name();
        const QString key = QIcon::themeName() + QLatin1Char('/') + (name.isEmpty() ? QString::number(icon.cacheKey()) : name);
        const auto known = looks.constFind(key);
        if (known != looks.constEnd())
            return *known;
        if (looks.size() > 500)
            looks.clear();
        return *looks.insert(key, measure(icon));
    }

    QIcon m_icon;
};
}

IconPlates::IconPlates(QObject *parent)
    : QObject(parent)
{
    const auto changed = [this] {
        ++m_theme;
        Q_EMIT themeChanged();
    };
    connect(KIconLoader::global(), &KIconLoader::iconChanged, this, changed);
    connect(KIconLoader::global(), &KIconLoader::iconLoaderSettingsChanged, this, changed);
}

QIcon IconPlates::plain(const QVariant &icon) const
{
    return icon.typeId() == QMetaType::QIcon ? icon.value<QIcon>() : QIcon::fromTheme(icon.toString());
}

QIcon IconPlates::plated(const QVariant &icon) const
{
    return QIcon(new PlateEngine(plain(icon)));
}
