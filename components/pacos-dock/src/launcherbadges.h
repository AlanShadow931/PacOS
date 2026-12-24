// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QDBusContext>
#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// What apps ask a dock to show on their icon: a count, such as unread
// messages, and the progress of a task. They send it with the D-Bus signal
// that Unity's launcher introduced and Plasma's task manager follows.
class LauncherBadges : public QObject, protected QDBusContext
{
    Q_OBJECT
    QML_ELEMENT
    // By app, its desktop file name in lower case without ".desktop":
    // { count: 0 for none, progress: 0 to 1, or -1 for none }.
    Q_PROPERTY(QVariantMap entries READ entries NOTIFY entriesChanged)

public:
    explicit LauncherBadges(QObject *parent = nullptr);

    QVariantMap entries() const { return m_entries; }

Q_SIGNALS:
    void entriesChanged();

private Q_SLOTS:
    void update(const QString &app, const QVariantMap &properties);

private:
    void forget(const QString &sender);

    // A signal names only what changed, so all four are kept.
    struct State {
        QString sender;
        qlonglong count = 0;
        bool countVisible = false;
        double progress = 0;
        bool progressVisible = false;
    };
    QHash<QString, State> m_states;
    QVariantMap m_entries;
    QDBusServiceWatcher m_watcher;
};
