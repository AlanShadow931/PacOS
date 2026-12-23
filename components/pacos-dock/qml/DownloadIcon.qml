// SPDX-License-Identifier: GPL-3.0-or-later
// A downloaded file: the picture itself, or the icon of its type.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root
    required property url url
    required property string iconName
    required property bool picture

    Image {
        id: image
        anchors.fill: parent
        source: root.picture ? root.url : ""
        // Decoded no larger than it is shown.
        sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        autoTransform: true
        cache: false
    }
    Kirigami.Icon {
        anchors.fill: parent
        visible: image.status !== Image.Ready
        source: root.iconName
        fallback: "unknown"
    }
}
