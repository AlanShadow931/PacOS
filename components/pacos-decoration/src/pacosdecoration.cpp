// SPDX-License-Identifier: LGPL-2.1-or-later
#include "pacosdecoration.h"
#include "pacosbutton.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KPluginFactory>

#include <QPainter>
#include <QPainterPath>

K_PLUGIN_FACTORY_WITH_JSON(PacOSFactory, "pacos.json", registerPlugin<PacOS::Decoration>(); registerPlugin<PacOS::ThemeProvider>();)

namespace PacOS
{
using KDecoration3::ColorGroup;
using KDecoration3::ColorRole;

static constexpr qreal TitleHeight = 32;
static constexpr qreal Radius = 10;
static constexpr qreal ButtonMargin = 13;
static constexpr qreal ButtonSpacing = 8;
static constexpr int ShadowPad = 28;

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

    m_activeShadow = makeShadow(0.50);
    m_inactiveShadow = makeShadow(0.25);

    auto w = window();
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateShadow);
    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, qOverload<>(&Decoration::update));
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, qOverload<>(&Decoration::update));
    connect(w, &KDecoration3::DecoratedWindow::paletteChanged, this, qOverload<>(&Decoration::update));
    updateLayout();
    updateShadow();
    return true;
}

void Decoration::updateLayout()
{
    const bool max = window()->isMaximized();
    const qreal width = window()->width();
    setBorders(QMarginsF(0, TitleHeight, 0, 0));
    setResizeOnlyBorders(max ? QMarginsF() : QMarginsF(5, 5, 5, 5));
    setBorderRadius(KDecoration3::BorderRadius(max ? 0 : Radius));
    setBorderOutline(KDecoration3::BorderOutline(max ? 0 : 1, QColor(0, 0, 0, 56), KDecoration3::BorderRadius(max ? 0 : Radius)));
    setTitleBar(QRectF(0, 0, width, TitleHeight));

    const qreal y = (TitleHeight - Button::Diameter) / 2;
    m_left->setPos(QPointF(ButtonMargin, y));
    m_right->setPos(QPointF(width - ButtonMargin - m_right->geometry().width(), y));
    update();
}

void Decoration::updateShadow()
{
    setShadow(window()->isActive() ? m_activeShadow : m_inactiveShadow);
}

std::shared_ptr<KDecoration3::DecorationShadow> Decoration::makeShadow(qreal strength)
{
    // One image holding the nine tiles; the 1x1 centre is stretched by KWin.
    const int corner = ShadowPad + int(Radius);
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
            const qreal alpha = strength * 0.16 * (1 - t) * (1 - t);
            p.setBrush(QColor(0, 0, 0, qBound(0, int(alpha * 255), 255)));
            const QRectF r = QRectF(ShadowPad, ShadowPad + 6, size - 2 * ShadowPad, size - 2 * ShadowPad - 6)
                                 .adjusted(-i, -i, i, i);
            p.drawRoundedRect(r, Radius + i, Radius + i);
        }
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
    const QRectF bar(0, 0, size().width(), TitleHeight);
    const qreal r = w->isMaximized() ? 0 : Radius;

    painter->setRenderHint(QPainter::Antialiasing);
    QColor titleColor = w->color(active ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
    QPainterPath path;
    path.addRoundedRect(QRectF(bar.left(), bar.top(), bar.width(), TitleHeight + r), r, r);
    painter->save();
    painter->setClipRect(bar);
    painter->setPen(Qt::NoPen);
    painter->setBrush(titleColor);
    painter->drawPath(path);
    painter->restore();

    // Caption, centred between the control groups.
    const QColor fg = w->color(active ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::Foreground);
    painter->setPen(fg);
    painter->setFont(settings()->font());
    const qreal leftEdge = m_left->geometry().right() + 12;
    const qreal rightEdge = m_right->geometry().isEmpty() ? bar.right() - ButtonMargin : m_right->geometry().left() - 12;
    const qreal side = qMax(leftEdge, bar.width() - rightEdge);
    const QRectF textRect(side, 0, bar.width() - 2 * side, TitleHeight);
    const QString text = painter->fontMetrics().elidedText(w->caption(), Qt::ElideMiddle, int(textRect.width()));
    painter->drawText(textRect, Qt::AlignCenter, text);

    m_left->paint(painter, repaintArea);
    m_right->paint(painter, repaintArea);
}
}

#include "pacosdecoration.moc"
