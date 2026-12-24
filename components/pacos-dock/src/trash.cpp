// SPDX-License-Identifier: GPL-3.0-or-later
#include "trash.h"

#include <KConfig>
#include <KConfigGroup>
#include <KDirWatch>
#include <QDir>
#include <QDirIterator>
#include <QProcess>
#include <QStandardPaths>

Trash::Trash(QObject *parent)
    : QObject(parent)
    , m_folder(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files"))
{
    m_delay.setSingleShot(true);
    m_delay.setInterval(150);
    connect(&m_delay, &QTimer::timeout, this, &Trash::refresh);

    // KDirWatch also notices paths that do not exist yet: a new account has
    // no Trash folder.
    auto *watch = new KDirWatch(this);
    watch->addDir(m_folder);
    watch->addFile(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/trashrc"));
    const auto changed = [this] { m_delay.start(); };
    connect(watch, &KDirWatch::dirty, this, changed);
    connect(watch, &KDirWatch::created, this, changed);
    connect(watch, &KDirWatch::deleted, this, changed);
    refresh();
}

void Trash::refresh()
{
    // The home folder's Trash is read itself, as apps outside KDE use it too.
    // For the Trash folders of other disks KDE keeps this note.
    bool full = QDirIterator(m_folder, QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot).hasNext();
    if (!full) {
        const KConfig config(QStringLiteral("trashrc"), KConfig::SimpleConfig);
        full = !config.group(QStringLiteral("Status")).readEntry("Empty", true);
    }
    if (m_full == full)
        return;
    m_full = full;
    Q_EMIT fullChanged();
}

void Trash::move(const QList<QUrl> &urls) const
{
    QStringList arguments = {QStringLiteral("move")};
    for (const QUrl &url : urls) {
        if (url.isLocalFile())
            arguments << url.toString(QUrl::FullyEncoded);
    }
    if (arguments.size() > 1)
        QProcess::startDetached(QStringLiteral("kioclient"), arguments << QStringLiteral("trash:/"));
}

bool Trash::asksToEmpty() const
{
    const KConfig config(QStringLiteral("kiorc"));
    return config.group(QStringLiteral("Confirmations")).readEntry("ConfirmEmptyTrash", true);
}

void Trash::empty(bool askAgain) const
{
    if (!askAgain) {
        KConfig config(QStringLiteral("kiorc"));
        config.group(QStringLiteral("Confirmations")).writeEntry("ConfirmEmptyTrash", false);
    }
    QProcess::startDetached(QStringLiteral("ktrash6"), {QStringLiteral("--empty")});
}
