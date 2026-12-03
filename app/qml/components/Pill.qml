import QtQuick 2.6
import Sailfish.Silica 1.0

// Small rounded chip with an optional icon; clickable.
BackgroundItem {
    id: pill

    property string icon
    property color tint: Theme.highlightColor
    property string text
    property bool filled: false

    width: row.width + Theme.paddingLarge * 2
    height: Theme.itemSizeExtraSmall * 0.8
    highlightedColor: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: pill.filled ? pill.tint : Theme.rgba(pill.tint, pill.highlighted ? 0.35 : 0.18)
        border.width: pill.filled ? 0 : 0
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.paddingSmall

        Image {
            visible: pill.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            source: pill.icon
            width: Theme.iconSizeExtraSmall
            height: width
            sourceSize.width: width
            sourceSize.height: height
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: pill.text
            font.pixelSize: Theme.fontSizeExtraSmall
            font.bold: true
            color: pill.filled ? "white" : Theme.primaryColor
        }
    }
}
