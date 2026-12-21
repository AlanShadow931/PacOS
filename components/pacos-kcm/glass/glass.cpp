// SPDX-License-Identifier: GPL-3.0-or-later
// The Frosted Glass page: how see-through the Dock and launchpad glass is,
// and how much light it catches.
#include "pacoskcm.h"

#include <KPluginFactory>

class GlassKcm : public PacosKcm
{
    Q_OBJECT
public:
    GlassKcm(QObject *parent, const KPluginMetaData &data)
        : PacosKcm(parent, data,
                   {{QStringLiteral("glassOpacity"), 60, 20, 100},
                    {QStringLiteral("glassHighlight"), 100, 0, 200}})
    {
    }
};

K_PLUGIN_CLASS_WITH_JSON(GlassKcm, "kcm_pacos_glass.json")

#include "glass.moc"
