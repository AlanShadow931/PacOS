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

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18nd("pacos", "The Dock updates as soon as you click Apply. When the screen is too narrow, the Dock shrinks its icons to fit.")
        }
    }
}
