// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <KQuickConfigModule>
#include <QStringList>
#include <QVariantMap>

// A System Settings page over settings in the [General] group of
// ~/.config/pacos-dockrc: whole numbers, switches and choices. It writes
// them with change notification, so the running Dock follows on Apply. QML
// reads kcm.values.<key> and calls kcm.set("<key>", value); a switch's
// value is 0 or 1 and a choice's is the index of its word.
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
        // Stored as true/false rather than a number.
        bool flag = false;
        // Stored as one of these words; the value is its index.
        QStringList choices = {};
    };
    static Entry flag(const QString &key, bool defaultValue)
    {
        return {key, defaultValue ? 1 : 0, 0, 1, true};
    }
    static Entry choice(const QString &key, const QStringList &choices, int defaultValue = 0)
    {
        return {key, defaultValue, 0, int(choices.size()) - 1, false, choices};
    }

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
