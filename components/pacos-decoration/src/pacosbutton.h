// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once
#include <KDecoration3/DecorationButton>

namespace PacOS
{
class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT
public:
    static constexpr qreal Diameter = 16;
    Button(KDecoration3::DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent);
    static Button *create(KDecoration3::DecorationButtonType type, KDecoration3::Decoration *decoration, QObject *parent);
    void paint(QPainter *painter, const QRectF &repaintArea) override;
};
}
