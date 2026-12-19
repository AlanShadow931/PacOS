// SPDX-License-Identifier: GPL-2.0-or-later
// PacOS Inner Corners: rounds the inner (client-side) corners of the PacOS
// QML window decoration by overlaying frame-coloured corner pieces.
#include "effect/effect.h"
#include "effect/effecthandler.h"
#include "effect/effectwindow.h"
#include "scene/imageitem.h"
#include "scene/windowitem.h"

#include <KConfigGroup>
#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KSharedConfig>

#include <QPainter>
#include <QPointer>
#include <QTimer>
#include <array>

namespace KWin
{
static const QString DecorationId = QStringLiteral("kwin4_decoration_qml_pacos");

// Outer corner radius, shared with the QML decoration: the `cornerRadius` key
// of auroraerc's [kwin4_decoration_qml_pacos] group, defaulting to half the
// title bar height like the decoration itself.
static int outerRadius(const KDecoration3::Decoration *d)
{
    auto config = KSharedConfig::openConfig(QStringLiteral("auroraerc"));
    config->reparseConfiguration();
    return config->group(DecorationId).readEntry("cornerRadius", qRound(d->borderTop() / 2));
}

static bool pacosDecorationActive()
{
    auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    return config->group(QStringLiteral("org.kde.kdecoration2")).readEntry("theme") == DecorationId;
}

class Corners : public QObject
{
    QPointer<EffectWindow> target;
    std::array<std::unique_ptr<ImageItem>, 4> pieces;
    QPointer<KDecoration3::Decoration> deco;
    QColor color;
    int radius = 0;
    QTimer pending;

public:
    Corners(EffectWindow *w, QObject *owner)
        : QObject(owner)
        , target(w)
    {
        pending.setSingleShot(true);
        connect(&pending, &QTimer::timeout, this, &Corners::update);
        connect(w, &EffectWindow::windowDecorationChanged, this, &Corners::schedule);
        connect(w->windowItem()->windowContainer(), &Item::sizeChanged, this, &Corners::schedule);
        connect(w, &QObject::destroyed, this, &QObject::deleteLater);
        schedule();
    }
    void schedule()
    {
        pending.start(0);
    }
    void clear()
    {
        pieces = {};
        radius = 0;
    }
    void update()
    {
        if (!target || !target->windowItem()) {
            return;
        }
        auto *d = target->decoration();
        if (d != deco) {
            if (deco) {
                disconnect(deco, nullptr, this, nullptr);
            }
            deco = d;
            if (d && d->window()) {
                connect(d, &KDecoration3::Decoration::bordersChanged, this, &Corners::schedule);
                connect(d->window(), &KDecoration3::DecoratedWindow::activeChanged, this, &Corners::schedule);
                connect(d->window(), &KDecoration3::DecoratedWindow::maximizedChanged, this, &Corners::schedule);
            }
        }
        if (!d || !d->window() || target->isFullScreen() || d->window()->isMaximized() || d->borderTop() < 20 || !pacosDecorationActive()) {
            clear();
            return;
        }
        auto *parent = target->windowItem()->windowContainer();
        // Concentric with the outer corner: inner radius = outer radius - frame width.
        const int r = qBound(0, outerRadius(d) - qRound(d->borderLeft()), 40);
        const auto size = parent->size();
        if (!r || size.width() < 2 * r + d->borderLeft() + d->borderRight() || size.height() < 2 * r + d->borderTop() + d->borderBottom()) {
            clear();
            return;
        }
        using namespace KDecoration3;
        const QColor c = d->window()->color(d->window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
        for (int i = 0; i < 4; i++) {
            auto &p = pieces[i];
            if (!p) {
                p = std::make_unique<ImageItem>(parent);
                p->setZ(100);
            }
            if (r != radius || c != color) {
                QImage img(r, r, QImage::Format_ARGB32_Premultiplied);
                img.fill(c);
                QPainter paint(&img);
                paint.setRenderHint(QPainter::Antialiasing);
                paint.setCompositionMode(QPainter::CompositionMode_Clear);
                paint.setPen(Qt::NoPen);
                paint.setBrush(Qt::black);
                paint.drawEllipse(QPointF(i & 1 ? 0 : r, i & 2 ? 0 : r), r, r);
                paint.end();
                p->setSize(QSizeF(r, r));
                p->setImage(img);
            }
            p->setPosition({i & 1 ? size.width() - d->borderRight() - r : d->borderLeft(),
                            i & 2 ? size.height() - d->borderBottom() - r : d->borderTop()});
        }
        color = c;
        radius = r;
    }
};

class PacOSInner : public Effect
{
    Q_OBJECT
public:
    PacOSInner()
    {
        auto watch = [this](EffectWindow *w) {
            if (w && w->isNormalWindow() && w->windowItem()) {
                new Corners(w, this);
            }
        };
        connect(effects, &EffectsHandler::windowAdded, this, watch);
        for (auto *w : effects->stackingOrder()) {
            watch(w);
        }
    }
    bool isActive() const override
    {
        return false;
    }
};
KWIN_EFFECT_FACTORY(PacOSInner, "metadata.json")
}
#include "main.moc"
