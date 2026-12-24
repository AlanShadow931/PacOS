// SPDX-License-Identifier: GPL-3.0-or-later
#include "launcherbadges.h"

#include <QDBusConnection>
#include <QDBusMessage>

#include <algorithm>

LauncherBadges::LauncherBadges(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(QString(), QString(), QStringLiteral("com.canonical.Unity.LauncherEntry"), QStringLiteral("Update"),
                this, SLOT(update(QString,QVariantMap)));
    // An app that quits leaves no badge behind.
    m_watcher.setConnection(bus);
    m_watcher.setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(&m_watcher, &QDBusServiceWatcher::serviceUnregistered, this, &LauncherBadges::forget);
    // Some apps send nothing unless this name is taken. Plasma's task manager
    // takes it too; it makes no difference which of them has it.
    bus.registerService(QStringLiteral("com.canonical.Unity"));
}

void LauncherBadges::update(const QString &app, const QVariantMap &properties)
{
    // application://org.example.App.desktop
    QString key = app.section(QLatin1Char('/'), -1).toLower();
    if (key.endsWith(QLatin1String(".desktop")))
        key.chop(8);
    if (key.isEmpty())
        return;

    State &state = m_states[key];
    const QString sender = message().service();
    if (state.sender != sender) {
        state = State();
        state.sender = sender;
        m_watcher.addWatchedService(sender);
    }
    if (properties.contains(QStringLiteral("count")))
        state.count = properties.value(QStringLiteral("count")).toLongLong();
    if (properties.contains(QStringLiteral("count-visible")))
        state.countVisible = properties.value(QStringLiteral("count-visible")).toBool();
    if (properties.contains(QStringLiteral("progress")))
        state.progress = properties.value(QStringLiteral("progress")).toDouble();
    if (properties.contains(QStringLiteral("progress-visible")))
        state.progressVisible = properties.value(QStringLiteral("progress-visible")).toBool();

    const QVariantMap entry = {
        {QStringLiteral("count"), state.countVisible ? std::max<qlonglong>(0, state.count) : 0},
        {QStringLiteral("progress"), state.progressVisible ? std::clamp(state.progress, 0.0, 1.0) : -1.0},
    };
    if (m_entries.value(key).toMap() == entry)
        return;
    m_entries.insert(key, entry);
    Q_EMIT entriesChanged();
}

void LauncherBadges::forget(const QString &sender)
{
    m_watcher.removeWatchedService(sender);
    bool changed = false;
    for (auto it = m_states.begin(); it != m_states.end();) {
        if (it->sender == sender) {
            changed |= m_entries.remove(it.key()) > 0;
            it = m_states.erase(it);
        } else {
            ++it;
        }
    }
    if (changed)
        Q_EMIT entriesChanged();
}
