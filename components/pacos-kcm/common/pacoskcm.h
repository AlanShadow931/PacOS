// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KQuickConfigModule>
#include <QVariantMap>

// A System Settings page over whole-number settings in the [General] group
// of ~/.config/pacos-dockrc. It writes them with change notification, so
// the running Dock follows on Apply. QML reads kcm.values.<key> and calls
// kcm.set("<key>", value).
class PacosKcm : public KQuickConfigModule
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap values READ values NOTIFY valuesChanged)

public:
    struct Entry {
        QString key;
        int defaultValue;
        int minimum;
        int maximum;
    };

    PacosKcm(QObject *parent, const KPluginMetaData &data, QList<Entry> entries);

    QVariantMap values() const { return m_values; }
    Q_INVOKABLE void set(const QString &key, int value);

    void load() override;
    void save() override;
    void defaults() override;

Q_SIGNALS:
    void valuesChanged();

protected:
    // Bounds that depend on other values; by default each entry's own.
    virtual QVariantMap bounded(QVariantMap values) const;

private:
    QVariantMap defaultValues() const;
    void setValues(const QVariantMap &values);

    QList<Entry> m_entries;
    QVariantMap m_values;
    QVariantMap m_saved;
};
