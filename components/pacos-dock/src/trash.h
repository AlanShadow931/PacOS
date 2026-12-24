// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

// The Trash of the desktop, shared with the file manager: whether it holds
// anything, moving files to it and emptying it.
class Trash : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool full READ full NOTIFY fullChanged)

public:
    explicit Trash(QObject *parent = nullptr);

    bool full() const { return m_full; }
    // KDE's own programs do the work, so files on other disks, name clashes,
    // open file manager windows and error messages are taken care of.
    Q_INVOKABLE void move(const QList<QUrl> &urls) const;
    // Erases everything in it, without asking.
    Q_INVOKABLE void empty() const;

Q_SIGNALS:
    void fullChanged();

private:
    void refresh();

    QString m_folder;
    QTimer m_delay;
    bool m_full = false;
};
