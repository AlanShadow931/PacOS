// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QTimer>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

// The newest files of the Downloads folder, newest first. Read only while
// active, that is while the Dock shows them.
class DownloadsModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QUrl folder READ folder CONSTANT)

public:
    enum Role {
        NameRole = Qt::UserRole + 1,
        UrlRole,
        IconRole,
        // Whether the file is an image that can be shown itself.
        PictureRole,
    };

    explicit DownloadsModel(QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);
    int count() const { return int(m_files.size()); }
    QUrl folder() const { return QUrl::fromLocalFile(m_folder); }

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

Q_SIGNALS:
    void activeChanged();
    void countChanged();

private:
    struct File {
        QString name;
        QUrl url;
        QString icon;
        bool picture;
        QDateTime added;
        bool operator==(const File &other) const { return url == other.url && added == other.added && icon == other.icon; }
    };
    void refresh();

    QString m_folder;
    QList<File> m_files;
    QFileSystemWatcher m_watcher;
    QTimer m_delay;
    bool m_active = false;
};
