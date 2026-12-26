// SPDX-License-Identifier: LGPL-2.1-or-later
// PacOS window decoration, concentric in the style of macOS Tahoe: the title
// bar is twice the corner radius tall, so the first traffic light sits at the
// centre of the corner arc, and a thin, even frame lets the client corners
// (rounded by KWin to the same radius) share that centre.
#include "pacosdecoration.h"
#include "pacosbutton.h"

#include <KConfigGroup>
#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KPluginFactory>
#include <KSharedConfig>

#include <QPainter>
#include <QPainterPath>

K_PLUGIN_FACTORY_WITH_JSON(PacOSFactory, "pacos.json", registerPlugin<PacOS::Decoration>(); registerPlugin<PacOS::ThemeProvider>();)

namespace PacOS
{
using KDecoration3::ColorGroup;
using KDecoration3::ColorRole;

static constexpr qreal Frame = 1;
static constexpr qreal MaximizedTitleHeight = 30;
static constexpr qreal MaximizedMargin = 12;
static constexpr qreal ButtonSpacing = 6;
static constexpr int ShadowPad = 36;

Decoration::Decoration(QObject *parent, const QVariantList &args)
    : KDecoration3::Decoration(parent, args)
{
}

ThemeProvider::ThemeProvider(QObject *parent, const QVariantList &)
    : KDecoration3::DecorationThemeProvider(parent)
{
}

QList<KDecoration3::DecorationThemeMetaData> ThemeProvider::themes() const
{
    KDecoration3::DecorationThemeMetaData theme;
    theme.setThemeName(QStringLiteral("PacOS"));
    theme.setVisibleName(QStringLiteral("PacOS"));
    theme.setPluginId(QStringLiteral("org.kde.pacos"));
    theme.setBorderSize(KDecoration3::BorderSize::None);
    return {theme};
}

bool Decoration::init()
{
    m_left = new KDecoration3::DecorationButtonGroup(KDecoration3::DecorationButtonGroup::Position::Left, this, &Button::create);
    m_right = new KDecoration3::DecorationButtonGroup(KDecoration3::DecorationButtonGroup::Position::Right, this, &Button::create);
    m_left->setSpacing(ButtonSpacing);
    m_right->setSpacing(ButtonSpacing);

    auto w = window();
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::heightChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateShadow);
    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, qOverload<>(&Decoration::update));
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, qOverload<>(&Decoration::update));
    connect(w, &KDecoration3::DecoratedWindow::paletteChanged, this, qOverload<>(&Decoration::update));
    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, &Decoration::reconfigure);
    reconfigure();
    return true;
}

void Decoration::reconfigure()
{
    const KConfigGroup group(KSharedConfig::openConfig(QStringLiteral("pacosdecorationrc")), QStringLiteral("General"));
    m_radius = qBound(14, group.readEntry("CornerRadius", 22), 40);
    m_activeShadow = makeShadow(0.55);
    m_inactiveShadow = makeShadow(0.28);
    updateLayout();
    updateShadow();
}

bool Decoration::controlsHovered() const
{
    for (const auto *group : {m_left, m_right}) {
        if (!group)
            continue;
        for (const auto *button : group->buttons()) {
            if (button->isHovered())
                return true;
        }
    }
    return false;
}

qreal Decoration::titleHeight() const
{
    return window()->isMaximized() ? MaximizedTitleHeight : 2 * m_radius;
}

void Decoration::updateLayout()
{
    const bool max = window()->isMaximized();
    const qreal width = window()->width();
    const qreal title = titleHeight();
    const qreal frame = max ? 0 : Frame;
    [[maybe_unused]] const qreal r = max ? 0 : m_radius;
    setBorders(QMarginsF(frame, title, frame, frame));
    setResizeOnlyBorders(max ? QMarginsF() : QMarginsF(5, 5, 5, 5));
#ifdef PACOS_HAVE_BORDER_RADIUS
    // KWin rounds the window contents and draws the outline itself. Before
    // Plasma 6.5 the lower corners stay square (see --inner-corners).
    setBorderRadius(KDecoration3::BorderRadius(r));
    setBorderOutline(KDecoration3::BorderOutline(max ? 0 : 1, QColor(0, 0, 0, 60), KDecoration3::BorderRadius(r)));
#endif
    const qreal outer = width + 2 * frame;
    setTitleBar(QRectF(0, 0, outer, title));

    // The first and last lights are centred on the corner arcs' centres.
    const qreal d = Button::Diameter;
    const qreal centre = title / 2;
    const qreal inset = max ? MaximizedMargin + d / 2 : m_radius;
    m_left->setPos(QPointF(inset - d / 2, centre - d / 2));
    m_right->setPos(QPointF(outer - inset + d / 2 - m_right->geometry().width(), centre - d / 2));
    update();
}

void Decoration::updateShadow()
{
    setShadow(window()->isActive() ? m_activeShadow : m_inactiveShadow);
}

// Before Plasma 6.5 KWin cannot round the window contents, so the lower
// corners of the frame and shadow stay square to meet them.
#ifdef PACOS_HAVE_BORDER_RADIUS
static constexpr bool RoundedBottom = true;
#else
static constexpr bool RoundedBottom = false;
#endif

// A rectangle with corner radius top above and bottom below.
static QPainterPath roundedRect(const QRectF &rect, qreal top, qreal bottom)
{
    QPainterPath path;
    const QRectF r = rect;
    path.moveTo(r.left(), r.top() + top);
    path.arcTo(QRectF(r.left(), r.top(), 2 * top, 2 * top), 180, -90);
    path.lineTo(r.right() - top, r.top());
    path.arcTo(QRectF(r.right() - 2 * top, r.top(), 2 * top, 2 * top), 90, -90);
    path.lineTo(r.right(), r.bottom() - bottom);
    path.arcTo(QRectF(r.right() - 2 * bottom, r.bottom() - 2 * bottom, 2 * bottom, 2 * bottom), 0, -90);
    path.lineTo(r.left() + bottom, r.bottom());
    path.arcTo(QRectF(r.left(), r.bottom() - 2 * bottom, 2 * bottom, 2 * bottom), 270, -90);
    path.closeSubpath();
    return path;
}

std::shared_ptr<KDecoration3::DecorationShadow> Decoration::makeShadow(qreal strength) const
{
    // One image holding the nine tiles; the 1x1 centre is stretched by KWin.
    const qreal radius = m_radius;
    const int corner = ShadowPad + int(std::ceil(radius));
    const int size = corner * 2 + 1;
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    {
        QPainter p(&image);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        // Soft shadow: stacked rounded rectangles with a gaussian-like falloff,
        // shifted down so the light seems to come from above.
        const int steps = ShadowPad;
        for (int i = steps; i >= 1; --i) {
            const qreal t = qreal(i) / steps;
            const qreal alpha = strength * 0.14 * (1 - t) * (1 - t);
            p.setBrush(QColor(0, 0, 0, qBound(0, int(alpha * 255), 255)));
            const QRectF r = QRectF(ShadowPad, ShadowPad + 8, size - 2 * ShadowPad, size - 2 * ShadowPad - 8)
                                 .adjusted(-i, -i, i, i);
            p.drawPath(roundedRect(r, radius + i, (RoundedBottom ? radius : 0) + i));
        }
        // Nothing under the window itself, where it would show as a dark rim
        // while the window fades in or out. A pixel stays for its soft edge.
        p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        p.setBrush(Qt::black);
        const qreal inside = ShadowPad + 1;
        p.drawPath(roundedRect(QRectF(inside, inside, size - 2 * inside, size - 2 * inside), radius - 1,
                               RoundedBottom ? radius - 1 : 0));
    }
    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setPadding(QMargins(ShadowPad, ShadowPad, ShadowPad, ShadowPad));
    shadow->setInnerShadowRect(QRectF(corner, corner, 1, 1));
    shadow->setShadow(image);
    return shadow;
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    auto w = window();
    const bool active = w->isActive();
    const qreal title = titleHeight();
    const QRectF outer(QPointF(0, 0), size());
    const QRectF bar(0, 0, outer.width(), title);
    const qreal r = w->isMaximized() ? 0 : m_radius;

    painter->setRenderHint(QPainter::Antialiasing);
    const QColor frameColor = w->color(active ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
    // Title bar and frame in one rounded shape; the client covers the middle.
    const QPainterPath path = roundedRect(outer, r, RoundedBottom ? r : 0);
    painter->setPen(Qt::NoPen);
    painter->setBrush(frameColor);
    painter->drawPath(path);

    // Caption, centred on the window and clear of both button groups.
    QColor fg = w->color(active ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::Foreground);
    if (!active)
        fg.setAlphaF(fg.alphaF() * 0.6);
    painter->setPen(fg);
    QFont font = settings()->font();
    font.setWeight(QFont::DemiBold);
    painter->setFont(font);
    const qreal leftEdge = m_left->geometry().isEmpty() ? r : m_left->geometry().right() + 14;
    const qreal rightEdge = m_right->geometry().isEmpty() ? bar.right() - r : m_right->geometry().left() - 14;
    const qreal side = qMax(leftEdge, bar.width() - rightEdge);
    const QRectF textRect(side, 0, bar.width() - 2 * side, title);
    const QString text = painter->fontMetrics().elidedText(w->caption(), Qt::ElideMiddle, int(textRect.width()));
    painter->drawText(textRect, Qt::AlignCenter, text);

    m_left->paint(painter, repaintArea);
    m_right->paint(painter, repaintArea);
}
}

#include "pacosdecoration.moc"
