import QtQuick 2.6
import Sailfish.Silica 1.0

// Colored metric tile: icon, big value with unit, caption.
Rectangle {
    id: tile

    property color tint: "#2DB7F5"
    property string icon
    property string value
    property string unit
    property string caption

    radius: Theme.paddingLarge
    color: Theme.rgba(tint, Theme.colorScheme === Theme.LightOnDark ? 0.16 : 0.14)
    implicitHeight: column.height + Theme.paddingLarge * 2

    Column {
        id: column
        x: Theme.paddingMedium
        y: Theme.paddingLarge
        width: parent.width - Theme.paddingMedium * 2
        spacing: Theme.paddingSmall

        IconBadge {
            color: tile.tint
            source: tile.icon
        }

        Row {
            width: parent.width
            spacing: Theme.paddingSmall / 2
            Label {
                id: valueLabel
                text: tile.value
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.primaryColor
            }
            Label {
                anchors.baseline: valueLabel.baseline
                text: tile.unit
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }

        Label {
            width: parent.width
            text: tile.caption
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.rgba(tile.tint, 1.0)
            font.bold: true
            truncationMode: TruncationMode.Fade
        }
    }
}
