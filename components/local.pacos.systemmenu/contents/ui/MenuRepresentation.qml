/*
    SPDX-FileCopyrightText: 2013-2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2026 Asomya

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

// One list, like the macOS Apple menu: no search field or favorites bar.
FocusScope {
    id: root

    focus: true

    Layout.minimumWidth: menuList.width
    Layout.maximumWidth: Layout.minimumWidth
    Layout.minimumHeight: menuList.height
    Layout.maximumHeight: Layout.minimumHeight

    function reset() {
        kicker.hideOnWindowDeactivate = true;
        menuList.currentIndex = -1;
        menuList.forceActiveFocus();
    }

    ItemListView {
        id: menuList

        minimumWidth: Kirigami.Units.gridUnit * 12
        height: ((menuModel.count - menuModel.separatorCount) * itemHeight)
            + (menuModel.separatorCount * separatorHeight)

        focus: true
        keyNavigationWraps: true
        iconsEnabled: true

        model: menuModel

        Component.onCompleted: {
            menuList.exited.connect(root.reset);
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            kicker.expanded = false;
        }
    }

    Component.onCompleted: {
        kicker.reset.connect(reset);
        windowSystem.hidden.connect(reset);
    }
}
