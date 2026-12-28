/*
 * File: ModuleCard.qml
 *
 * Description:
 * Framed container used by every block of the popout: a header with
 * icon, title and optional trailing text, followed by free content.
 *
 * Responsibilities:
 * - Give all popout modules the same frame, padding and header.
 *
 * Dependencies:
 * - None (only shell theme and widgets).
 */

import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets

Rectangle {
    id: root

    // ── API pública ─────────────────────────────────────────────────
    property string title: ""
    property string iconName: ""
    property string trailingText: ""
    property color accentColor: Theme.primary
    default property alias content: body.data

    implicitHeight: layout.implicitHeight + Theme.spacingM * 2
    radius: Theme.cornerRadius
    color: Theme.surfaceContainerHigh
    border.width: 1
    border.color: Theme.outline

    Column {
        id: layout
        x: Theme.spacingM
        y: Theme.spacingM
        width: root.width - Theme.spacingM * 2
        spacing: Theme.spacingS

        Item {
            width: parent.width
            height: header.implicitHeight

            Row {
                id: header
                spacing: Theme.spacingS

                DIcon {
                    name: root.iconName
                    size: Theme.iconSizeSmall
                    color: root.accentColor
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    text: root.title
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            StyledText {
                text: root.trailingText
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Column {
            id: body
            width: parent.width
            spacing: Theme.spacingS
        }
    }
}
