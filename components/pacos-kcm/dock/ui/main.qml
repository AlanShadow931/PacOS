// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    Kirigami.FormLayout {
        RowLayout {
            Kirigami.FormData.label: i18nd("pacos", "Dock size:")
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                from: 32
                to: 64
                stepSize: 2
                value: kcm.values.iconSize
                onMoved: kcm.set("iconSize", value)
            }
            QQC2.Label {
                text: kcm.values.iconSize + " px"
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18nd("pacos", "Magnification:")
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                from: kcm.values.iconSize
                to: 96
                stepSize: 2
                value: kcm.values.magnificationSize
                onMoved: kcm.set("magnificationSize", value)
            }
            QQC2.Label {
                text: kcm.values.magnificationSize <= kcm.values.iconSize ? i18nd("pacos", "No magnification") : kcm.values.magnificationSize + " px"
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        // Left, Bottom, Right, in screen order; stored as bottom, left, right.
        RowLayout {
            Kirigami.FormData.label: i18nd("pacos", "Position on screen:")
            QQC2.ButtonGroup { id: positionGroup }
            Repeater {
                model: [
                    {text: i18nd("pacos", "Left"), index: 1},
                    {text: i18nd("pacos", "Bottom"), index: 0},
                    {text: i18nd("pacos", "Right"), index: 2}
                ]
                delegate: QQC2.RadioButton {
                    required property var modelData
                    text: modelData.text
                    QQC2.ButtonGroup.group: positionGroup
                    checked: kcm.values.position === modelData.index
                    onToggled: if (checked) kcm.set("position", modelData.index)
                }
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18nd("pacos", "Visibility:")
            model: [
                i18nd("pacos", "Hide only on a Space"),
                i18nd("pacos", "Always show"),
                i18nd("pacos", "Automatically hide and show")
            ]
            currentIndex: kcm.values.visibility
            onActivated: index => kcm.set("visibility", index)
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18nd("pacos", "Dock:")
            text: i18nd("pacos", "Show indicators for open apps")
            checked: kcm.values.showIndicators === 1
            onToggled: kcm.set("showIndicators", checked ? 1 : 0)
        }

        // In the launchpad as well.
        QQC2.CheckBox {
            text: i18nd("pacos", "Give all app icons the same shape")
            checked: kcm.values.iconPlates === 1
            onToggled: kcm.set("iconPlates", checked ? 1 : 0)
        }

        QQC2.CheckBox {
            text: i18nd("pacos", "Show recent apps in Dock")
            checked: kcm.values.showRecent === 1
            onToggled: kcm.set("showRecent", checked ? 1 : 0)
        }

        QQC2.CheckBox {
            text: i18nd("pacos", "Show downloads in Dock")
            checked: kcm.values.showDownloads === 1
            onToggled: kcm.set("showDownloads", checked ? 1 : 0)
        }

        // A side Dock has no room for the fan and opens the grid.
        RowLayout {
            Kirigami.FormData.label: i18nd("pacos", "Show downloads as:")
            enabled: kcm.values.showDownloads === 1
            QQC2.ButtonGroup { id: downloadsGroup }
            Repeater {
                model: [i18nd("pacos", "Grid"), i18nd("pacos", "Fan (bottom Dock only)")]
                delegate: QQC2.RadioButton {
                    required property int index
                    required property string modelData
                    text: modelData
                    QQC2.ButtonGroup.group: downloadsGroup
                    checked: kcm.values.downloadsView === index
                    onToggled: if (checked) kcm.set("downloadsView", index)
                }
            }
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18nd("pacos", "Launchpad:")
            text: i18nd("pacos", "Group apps by category")
            checked: kcm.values.launcherCategories === 1
            onToggled: kcm.set("launcherCategories", checked ? 1 : 0)
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18nd("pacos", "The Dock updates as soon as you click Apply. When the screen edge is too short, the Dock shrinks its icons to fit.")
        }
    }
}
