// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    Kirigami.FormLayout {
        RowLayout {
            Kirigami.FormData.label: "Dock 大小："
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
            Kirigami.FormData.label: "放大幅度："
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                from: kcm.values.iconSize
                to: 96
                stepSize: 2
                value: kcm.values.magnificationSize
                onMoved: kcm.set("magnificationSize", value)
            }
            QQC2.Label {
                text: kcm.values.magnificationSize <= kcm.values.iconSize ? "不放大" : kcm.values.magnificationSize + " px"
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: "按「套用」後 Dock 立即更新。螢幕寬度不夠時，Dock 會自動縮小圖示。"
        }
    }
}
