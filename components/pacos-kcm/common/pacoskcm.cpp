// SPDX-License-Identifier: GPL-3.0-or-later
#include "pacoskcm.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <kconfig_version.h>

#include <algorithm>

static KConfigGroup dockGroup()
{
    return KConfigGroup(KSharedConfig::openConfig(QStringLiteral("pacos-dockrc")), QStringLiteral("General"));
}

// KConfig 6.33 split sync() into syncNow() and syncLater(); older
// Frameworks, still shipped by most distributions, only have sync().
static void writeNow(KConfigGroup &group)
{
#if KCONFIG_VERSION >= QT_VERSION_CHECK(6, 33, 0)
    group.syncNow();
#else
    group.sync();
#endif
}

PacosKcm::PacosKcm(QObject *parent, const KPluginMetaData &data, QList<Entry> entries)
    : KQuickConfigModule(parent, data)
    , m_entries(std::move(entries))
{
    setButtons(Apply | Default);
}

QVariantMap PacosKcm::bounded(QVariantMap values) const
{
    for (const Entry &entry : m_entries)
        values[entry.key] = std::clamp(values.value(entry.key, entry.defaultValue).toInt(), entry.minimum, entry.maximum);
    return values;
}

QVariantMap PacosKcm::defaultValues() const
{
    QVariantMap values;
    for (const Entry &entry : m_entries)
        values[entry.key] = entry.defaultValue;
    return bounded(values);
}

void PacosKcm::setValues(const QVariantMap &values)
{
    const QVariantMap next = bounded(values);
    if (next != m_values) {
        m_values = next;
        Q_EMIT valuesChanged();
    }
    setNeedsSave(m_values != m_saved);
    setRepresentsDefaults(m_values == defaultValues());
}

void PacosKcm::set(const QString &key, int value)
{
    QVariantMap values = m_values;
    values[key] = value;
    setValues(values);
}

void PacosKcm::load()
{
    KSharedConfig::openConfig(QStringLiteral("pacos-dockrc"))->reparseConfiguration();
    const KConfigGroup group = dockGroup();
    QVariantMap values;
    for (const Entry &entry : m_entries)
        values[entry.key] = group.readEntry(entry.key.toUtf8().constData(), entry.defaultValue);
    m_saved = bounded(values);
    setValues(m_saved);
}

void PacosKcm::save()
{
    KConfigGroup group = dockGroup();
    const auto flags = KConfig::Notify | KConfig::Persistent;
    for (const Entry &entry : m_entries)
        group.writeEntry(entry.key.toUtf8().constData(), m_values.value(entry.key).toInt(), flags);
    writeNow(group);
    m_saved = m_values;
    setValues(m_values);
}

void PacosKcm::defaults()
{
    setValues(defaultValues());
}
