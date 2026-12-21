// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.GridViewKCM {
    id: root

    // Show the image Plasma will use: the dark one with a dark colour scheme.
    readonly property bool darkScheme: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    view.model: kcm.wallpapers
    view.currentIndex: kcm.wallpapers.findIndex(entry => entry.path === kcm.selected)

    view.delegate: KCM.GridDelegate {
        required property var modelData
        required property int index

        text: modelData.name
        subtitle: modelData.author
        toolTip: modelData.path
        thumbnailAvailable: true
        thumbnail: Image {
            anchors.fill: parent
            source: root.darkScheme && modelData.previewDark.toString() !== "" ? modelData.previewDark : modelData.preview
            sourceSize.width: width * Screen.devicePixelRatio
            sourceSize.height: height * Screen.devicePixelRatio
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
        onClicked: kcm.select(modelData.path)
    }

    header: Kirigami.InlineMessage {
        visible: !kcm.available
        type: Kirigami.MessageType.Information
        text: i18nd("pacos", "The desktop does not show a single image now, such as during a slideshow. Choose one to replace it.")
    }

    footer: RowLayout {
        QQC2.Button {
            icon.name: "list-add"
            text: i18nd("pacos", "Add Image…")
            onClicked: fileDialog.open()
        }
        Item {
            Layout.fillWidth: true
        }
        QQC2.Button {
            icon.name: "configure"
            text: i18nd("pacos", "More Options…")
            onClicked: kcm.openDesktopSettings()
        }
    }

    Dialogs.FileDialog {
        id: fileDialog
        title: i18nd("pacos", "Choose an Image")
        nameFilters: [i18nd("pacos", "Images (*.jpg *.jpeg *.png *.webp *.avif *.jxl)")]
        onAccepted: kcm.addImage(selectedFile)
    }
}
