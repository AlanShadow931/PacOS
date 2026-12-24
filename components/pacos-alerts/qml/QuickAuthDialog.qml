// SPDX-FileCopyrightText: 2021 Aleix Pol Gonzalez <aleixpol@kde.org>
// SPDX-FileCopyrightText: 2023 Devin Lin <devin@kde.org>
// SPDX-License-Identifier: GPL-3.0-or-later
// The password window of the system, laid out like the alerts of macOS. It
// takes the place of the window of KDE's authentication agent (from which its
// interface and behaviour are taken; GPL-2.0-or-later) inside that program,
// which goes on doing everything else, the password included. The texts are
// the agent's own, with its translations.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.polkitkde 1.0
import org.pacos.alerts
import "qrc:/pacos/alerts"

Window {
    id: root
    // The plugin gives the window with this name its blur and shadow.
    objectName: "pacosAuthDialog"
    title: i18n("Authentication Required")
    color: "transparent"
    flags: Qt.Dialog | Qt.FramelessWindowHint
    width: 300
    minimumWidth: width
    maximumWidth: width
    // Set in this order, as bindings would limit the height by each other.
    readonly property real fullHeight: Math.ceil(content.implicitHeight + 2 * frame.inset)
    onFullHeightChanged: {
        minimumHeight = 0
        maximumHeight = fullHeight
        height = fullHeight
        minimumHeight = fullHeight
    }

    // ---- what the agent reads, sets and calls -------------------------------
    property alias password: passwordField.text
    property int inlineMessageType: Kirigami.MessageType.Information
    property string inlineMessageText
    property var inlineMessageIcon

    property IdentitiesModel identitiesModel: IdentitiesModel {}
    property int identitiesCurrentIndex: -1
    property string selectedIdentity: identity(Qt.UserRole)

    property bool waitingForAuthentication: false

    property string mainText
    property string subtitle
    property string descriptionString
    property string descriptionActionId
    property string descriptionVendorName
    property string descriptionVendorUrl

    signal accept()
    signal reject()
    signal userSelected()

    onSelectedIdentityChanged: userSelected()
    onAccept: {
        waitingForAuthentication = true
        // No typing while the password is checked.
        if (passwordField.text !== "") passwordField.enabled = false
    }
    function rejectPassword() {
        passwordField.clear()
        passwordField.enabled = true
        passwordField.forceActiveFocus()
        waitingForAuthentication = false
        shake.restart()
    }
    function authenticationFailure() {
        inlineMessageType = Kirigami.MessageType.Error
        inlineMessageText = i18n("Authentication failure, please try again.")
        rejectPassword()
    }
    function request() {
        if (passwordField.text !== "" && waitingForAuthentication) rejectPassword()
    }
    onActiveChanged: if (active) passwordField.forceActiveFocus()
    onVisibleChanged: {
        if (visible) passwordField.forceActiveFocus()
        else root.reject()
    }
    Shortcut {
        sequences: [StandardKey.Cancel]
        onActivated: root.reject()
    }

    // -------------------------------------------------------------------------
    function identity(role) {
        const model = identitiesModel
        return model && identitiesCurrentIndex >= 0 && identitiesCurrentIndex < model.rowCount()
            ? String(model.data(model.index(identitiesCurrentIndex, 0), role) ?? "") : ""
    }
    // "OK" of "&OK", and of the "確定(&O)" of East Asian translations.
    function plain(text) {
        return text.replace(/\s*\(&[^&]\)/, "").replace(/&(.)/g, "$1")
    }

    component AlertText: Text {
        width: content.width
        font: Kirigami.Theme.defaultFont
        color: Kirigami.Theme.textColor
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        renderType: Text.NativeRendering
    }

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: Glass.radius
        readonly property real inset: Math.max(16, Math.round(radius / 2))
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
        color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                       Kirigami.Theme.backgroundColor.b, Glass.opacity)
        FrostedSheen {
            radius: frame.radius
            strength: Glass.highlight
        }
        // There is no title bar to move the window by.
        DragHandler {
            target: null
            onActiveChanged: if (active) root.startSystemMove()
        }

        Column {
            id: content
            x: frame.inset
            y: frame.inset
            width: root.width - 2 * frame.inset
            spacing: 10

            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 64
                source: "dialog-password"
            }
            AlertText {
                text: root.mainText
                font.bold: true
            }
            AlertText {
                visible: !users.visible
                text: i18n("Authenticating as %1", root.identity(Qt.DisplayRole))
            }
            QQC2.ComboBox {
                id: users
                visible: count > 1
                width: parent.width
                model: root.identitiesModel
                textRole: "display"
                currentIndex: root.identitiesCurrentIndex
                onActivated: index => {
                    root.identitiesCurrentIndex = index
                    passwordField.forceActiveFocus()
                }
            }
            // A wrong password shakes it, as on macOS.
            Kirigami.PasswordField {
                id: passwordField
                width: parent.width
                placeholderText: i18n("Password…")
                onAccepted: root.accept()
                transform: Translate { id: shift }
                SequentialAnimation {
                    id: shake
                    loops: 3
                    NumberAnimation { target: shift; property: "x"; to: -9; duration: 45 }
                    NumberAnimation { target: shift; property: "x"; to: 9; duration: 90 }
                    NumberAnimation { target: shift; property: "x"; to: 0; duration: 45 }
                }
            }
            AlertText {
                visible: text !== ""
                text: root.inlineMessageText
                color: root.inlineMessageType === Kirigami.MessageType.Error
                    ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }

            QQC2.AbstractButton {
                id: details
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.descriptionActionId !== ""
                checkable: true
                focusPolicy: Qt.TabFocus // a click leaves the password field as it is
                opacity: hovered || visualFocus ? 1 : 0.7
                contentItem: Row {
                    spacing: 4
                    Text {
                        text: root.plain(i18n("Details"))
                        font: Kirigami.Theme.defaultFont
                        color: Kirigami.Theme.textColor
                        renderType: Text.NativeRendering
                    }
                    Kirigami.Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        source: details.checked ? "arrow-up" : "arrow-down"
                    }
                }
            }
            Column {
                visible: details.checked
                width: parent.width
                spacing: 4
                component Detail: AlertText {
                    property string label
                    property string value
                    visible: value !== ""
                    text: label + " " + value
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    opacity: 0.8
                }
                Detail { label: i18n("Action:"); value: root.descriptionString }
                Detail { label: i18n("ID:"); value: root.descriptionActionId }
                Detail {
                    label: i18n("Vendor:")
                    value: root.descriptionVendorName
                    HoverHandler { cursorShape: root.descriptionVendorUrl !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    TapHandler { onTapped: if (root.descriptionVendorUrl !== "") Qt.openUrlExternally(root.descriptionVendorUrl) }
                }
            }
            Item { width: 1; height: 1 }
            Row {
                spacing: 8
                AlertButton {
                    width: (content.width - parent.spacing) / 2
                    cornerRadius: frame.radius - frame.inset
                    text: root.plain(i18n("Cancel"))
                    onClicked: root.reject()
                }
                AlertButton {
                    width: (content.width - parent.spacing) / 2
                    cornerRadius: frame.radius - frame.inset
                    text: root.plain(i18n("OK"))
                    strong: true
                    enabled: !root.waitingForAuthentication || passwordField.enabled
                    onClicked: root.accept()
                }
            }
        }
    }
}
