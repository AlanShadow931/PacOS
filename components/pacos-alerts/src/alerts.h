// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include "glass.h"

#include <QObject>
#include <QSet>
#include <QtPlugin>

class QCheckBox;
class QDialog;
class QDialogButtonBox;
class QLabel;
class QPushButton;
class QScrollArea;
class QWidget;

#define PacOSAlerts_iid "local.pacos.Alerts"

// Watches an app for the question windows of Qt (QMessageBox) and KDE
// (KMessageBox, KMessageDialog), and those of apps built the same way, and lays them out like the alerts of macOS: a
// glass panel without a title bar, the icon above the centred text, and wide
// buttons. Only plain ones: an icon, one or two texts, a check box and push
// buttons. Any other, such as one with a list or details, stays as it is.
class Alerts : public QObject
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID PacOSAlerts_iid)

public:
    Alerts();
    bool eventFilter(QObject *object, QEvent *event) override;

private:
    struct Parts {
        QLabel *icon = nullptr;
        QLabel *title = nullptr;
        // Around the title, where KMessageBox takes the text for long.
        QScrollArea *scroll = nullptr;
        QLabel *text = nullptr;
        QCheckBox *check = nullptr;
        QDialogButtonBox *buttons = nullptr;
    };
    // Whether it has just the parts of an alert, and which they are.
    static bool findParts(const QDialog *dialog, Parts &parts);
    static bool isQuestion(const QDialog *dialog, const Parts &parts);
    // Without a title bar, and with a surface that can be translucent.
    void unframe(QDialog *dialog);
    void arrange(QDialog *dialog);
    void fit(QDialog *dialog);
    void dress(QDialog *dialog);
    void paintGlass(QWidget *dialog) const;
    void paintButton(QPushButton *button) const;

    QSet<QObject *> m_alerts;
    QSet<QObject *> m_arranged;
    QSet<QObject *> m_buttons;
    QObject *m_showing = nullptr;
    Glass m_glass;
    int m_inset = 16;
};
