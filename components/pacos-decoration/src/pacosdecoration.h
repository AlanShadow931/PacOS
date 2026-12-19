// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationShadow>
#include <KDecoration3/DecorationThemeProvider>

#include <memory>

namespace PacOS
{
class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT
public:
    Decoration(QObject *parent, const QVariantList &args);
    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // Outer corner radius of a normal window, from pacosdecorationrc.
    qreal radius() const { return m_radius; }
    // Whether the pointer is over any window control: like macOS, all the
    // traffic lights then show their glyphs.
    bool controlsHovered() const;

private:
    void reconfigure();
    void updateLayout();
    void updateShadow();
    qreal titleHeight() const;
    std::shared_ptr<KDecoration3::DecorationShadow> makeShadow(qreal strength) const;

    qreal m_radius = 22;

    KDecoration3::DecorationButtonGroup *m_left = nullptr;
    KDecoration3::DecorationButtonGroup *m_right = nullptr;
    std::shared_ptr<KDecoration3::DecorationShadow> m_activeShadow;
    std::shared_ptr<KDecoration3::DecorationShadow> m_inactiveShadow;
};

class ThemeProvider : public KDecoration3::DecorationThemeProvider
{
    Q_OBJECT
public:
    ThemeProvider(QObject *parent, const QVariantList &args);
    QList<KDecoration3::DecorationThemeMetaData> themes() const override;
};
}
