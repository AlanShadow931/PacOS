// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    Kirigami.FormLayout {
        // Shown as transparency; stored as the glass opacity.
        RowLayout {
            Kirigami.FormData.label: i18nd("pacos", "Glass transparency:")
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                from: 0
                to: 80
                stepSize: 5
                value: 100 - kcm.values.glassOpacity
                onMoved: kcm.set("glassOpacity", 100 - value)
            }
            QQC2.Label {
                text: (100 - kcm.values.glassOpacity) + "%"
            }
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18nd("pacos", "Applies to the Dock and the launchpad as soon as you click Apply.")
        }
    }
}
