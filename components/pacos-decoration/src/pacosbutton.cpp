// SPDX-License-Identifier: LGPL-2.1-or-later
#include "pacosbutton.h"

#include <KDecoration3/DecoratedWindow>
#include "pacosdecoration.h"

#include <QPainter>
#include <QPainterPath>

namespace PacOS
{
using KDecoration3::DecorationButtonType;

Button::Button(DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent)
    : KDecoration3::DecorationButton(type, decoration, parent)
{
    setGeometry(QRectF(0, 0, Diameter, Diameter));
}

Button *Button::create(DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent)
{
    auto *button = new Button(type, decoration, parent);
    // Hovering one light shows the glyphs of all of them.
    QObject::connect(button, &KDecoration3::DecorationButton::hoveredChanged, decoration,
                     qOverload<>(&KDecoration3::Decoration::update));
    return button;
}

static QPainterPath triangle(const QPointF &a, const QPointF &b, const QPointF &c)
{
    QPainterPath path(a);
    path.lineTo(b);
    path.lineTo(c);
    path.closeSubpath();
    return path;
}

void Button::paint(QPainter *painter, const QRectF &)
{
    const auto type = this->type();
    const bool traffic = type == DecorationButtonType::Close || type == DecorationButtonType::Minimize
        || type == DecorationButtonType::Maximize;
    const bool active = decoration()->window()->isActive();
    const bool showGlyph = isPressed() || static_cast<const Decoration *>(decoration())->controlsHovered();

    QColor fill;
    switch (type) {
    case DecorationButtonType::Close: fill = QColor("#ff5f57"); break;
    case DecorationButtonType::Minimize: fill = QColor("#febc2e"); break;
    case DecorationButtonType::Maximize: fill = QColor("#28c840"); break;
    default: fill = isChecked() ? decoration()->window()->palette().highlight().color()
                                : decoration()->window()->palette().mid().color();
    }
    // Unfocused windows grey their controls out, like macOS, unless hovered.
    if (traffic && !active && !showGlyph) {
        fill = decoration()->window()->palette().mid().color();
        fill.setAlphaF(0.55);
    }
    if (!isEnabled()) fill.setAlphaF(0.35);
    if (isPressed()) fill = fill.darker(125);

    painter->save();
    painter->translate(geometry().topLeft());
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(QPen(QColor(0, 0, 0, 26), 1));
    painter->setBrush(fill);
    painter->drawEllipse(QRectF(0.5, 0.5, Diameter - 1, Diameter - 1));

    if (traffic && showGlyph && isEnabled()) {
        // The glyph colours of macOS: deep tints of each light.
        QColor glyph;
        switch (type) {
        case DecorationButtonType::Close: glyph = QColor("#4d0000"); break;
        case DecorationButtonType::Minimize: glyph = QColor("#995700"); break;
        default: glyph = QColor("#006500"); break;
        }
        painter->setPen(Qt::NoPen);
        painter->setBrush(glyph);
        // Glyphs are drawn in a 12x12 box centred in the circle, scaled to
        // leave a rim of colour around them.
        painter->translate(Diameter / 2, Diameter / 2);
        painter->scale(0.8, 0.8);
        painter->translate(-6, -6);
        if (type == DecorationButtonType::Maximize) {
            // Two right triangles with legs of 5 on the top-right to
            // bottom-left diagonal; restoring turns them to face each other.
            if (isChecked()) { // right angles meeting in the middle: restore
                painter->drawPath(triangle({6.5, 5.5}, {6.5, 0.5}, {11.5, 5.5}));
                painter->drawPath(triangle({5.5, 6.5}, {5.5, 11.5}, {0.5, 6.5}));
            } else { // right angles in the corners: zoom
                painter->drawPath(triangle({9.5, 2.5}, {4.5, 2.5}, {9.5, 7.5}));
                painter->drawPath(triangle({2.5, 9.5}, {7.5, 9.5}, {2.5, 4.5}));
            }
        } else if (type == DecorationButtonType::Minimize) {
            painter->drawRoundedRect(QRectF(1.5, 5.25, 9, 1.5), 0.75, 0.75);
        } else {
            painter->translate(6, 6);
            painter->rotate(45);
            painter->drawRoundedRect(QRectF(-4.5, -0.75, 9, 1.5), 0.75, 0.75);
            painter->drawRoundedRect(QRectF(-0.75, -4.5, 1.5, 9), 0.75, 0.75);
        }
    }
    painter->restore();
}
}

#include "moc_pacosbutton.cpp"
