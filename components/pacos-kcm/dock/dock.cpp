// SPDX-License-Identifier: GPL-3.0-or-later
// The Dock page: icon size (the size of the whole Dock) and magnification.
#include "pacoskcm.h"

#include <KPluginFactory>

#include <algorithm>

class DockKcm : public PacosKcm
{
    Q_OBJECT
public:
    DockKcm(QObject *parent, const KPluginMetaData &data)
        : PacosKcm(parent, data,
                   {{QStringLiteral("iconSize"), 48, 32, 64},
                    {QStringLiteral("magnificationSize"), 80, 32, 96}})
    {
    }

protected:
    // The magnified size is never below the icon size.
    QVariantMap bounded(QVariantMap values) const override
    {
        values = PacosKcm::bounded(values);
        const QString key = QStringLiteral("magnificationSize");
        values[key] = std::max(values.value(key).toInt(), values.value(QStringLiteral("iconSize")).toInt());
        return values;
    }
};

K_PLUGIN_CLASS_WITH_JSON(DockKcm, "kcm_pacos_dock.json")

#include "dock.moc"
