import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    property alias text: title.text
    property alias actionText: action.text
    signal actionClicked()

    width: parent ? parent.width : 0
    height: Theme.itemSizeExtraSmall

    Label {
        id: title
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        font.pixelSize: Theme.fontSizeLarge
        font.family: Theme.fontFamilyHeading
        color: Theme.highlightColor
    }
    BackgroundItem {
        visible: action.text !== ""
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: action.width + Theme.paddingMedium * 2
        height: parent.height
        onClicked: parent.actionClicked()
        Label {
            id: action
            anchors.centerIn: parent
            font.pixelSize: Theme.fontSizeSmall
            color: parent.highlighted ? Theme.highlightColor : Theme.secondaryHighlightColor
        }
    }
}
