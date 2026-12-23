// SPDX-License-Identifier: GPL-3.0-or-later
#include "downloadsmodel.h"

#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QMimeDatabase>
#include <QStandardPaths>

#include <algorithm>

static constexpr int maximumFiles = 60;
static constexpr qint64 maximumPictureSize = 32 * 1024 * 1024;

// When the file came into the folder. A download's modification time may be
// the one it had on the server, so its creation here is preferred.
static QDateTime addedTime(const QFileInfo &info)
{
    const QDateTime birth = info.birthTime();
    return birth.isValid() ? birth : info.lastModified();
}

DownloadsModel::DownloadsModel(QObject *parent)
    : QAbstractListModel(parent)
    , m_folder(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation))
{
    m_delay.setSingleShot(true);
    m_delay.setInterval(300);
    connect(&m_delay, &QTimer::timeout, this, &DownloadsModel::refresh);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        if (!m_delay.isActive())
            m_delay.start();
    });
}

void DownloadsModel::setActive(bool active)
{
    if (m_active == active)
        return;
    m_active = active;
    if (active) {
        if (QFileInfo(m_folder).isDir())
            m_watcher.addPath(m_folder);
        refresh();
    } else {
        m_delay.stop();
        if (!m_watcher.directories().isEmpty())
            m_watcher.removePaths(m_watcher.directories());
    }
    Q_EMIT activeChanged();
}

void DownloadsModel::refresh()
{
    // Files browsers are still writing.
    static const QStringList unfinished = {QStringLiteral("part"), QStringLiteral("crdownload"), QStringLiteral("opdownload")};
    static const QList<QByteArray> pictures = QImageReader::supportedMimeTypes();

    QList<QPair<QDateTime, QFileInfo>> found;
    const QFileInfoList entries = QDir(m_folder).entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot);
    for (const QFileInfo &info : entries) {
        if (!unfinished.contains(info.suffix().toLower()))
            found.append({addedTime(info), info});
    }
    const auto end = found.begin() + std::min<qsizetype>(maximumFiles, found.size());
    std::partial_sort(found.begin(), end, found.end(), [](const auto &a, const auto &b) {
        return a.first != b.first ? a.first > b.first : a.second.fileName() < b.second.fileName();
    });

    const QMimeDatabase database;
    QList<File> files;
    for (auto it = found.begin(); it != end; ++it) {
        const QFileInfo &info = it->second;
        const QMimeType type = database.mimeTypeForFile(info, QMimeDatabase::MatchExtension);
        files.append({info.fileName(), QUrl::fromLocalFile(info.absoluteFilePath()),
                      type.iconName(),
                      info.isFile() && info.size() <= maximumPictureSize && type.name().startsWith(QLatin1String("image/"))
                          && pictures.contains(type.name().toLatin1()),
                      it->first});
    }
    if (files == m_files)
        return;
    const bool resized = files.size() != m_files.size();
    beginResetModel();
    m_files = files;
    endResetModel();
    if (resized)
        Q_EMIT countChanged();
}

int DownloadsModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : count();
}

QVariant DownloadsModel::data(const QModelIndex &index, int role) const
{
    if (!checkIndex(index, CheckIndexOption::IndexIsValid))
        return {};
    const File &file = m_files.at(index.row());
    switch (role) {
    case Qt::DisplayRole:
    case NameRole:
        return file.name;
    case UrlRole:
        return file.url;
    case IconRole:
        return file.icon;
    case PictureRole:
        return file.picture;
    }
    return {};
}

QHash<int, QByteArray> DownloadsModel::roleNames() const
{
    return {{NameRole, "name"}, {UrlRole, "url"}, {IconRole, "iconName"}, {PictureRole, "picture"}};
}
