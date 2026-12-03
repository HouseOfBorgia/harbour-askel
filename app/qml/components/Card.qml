import QtQuick 2.6
import Sailfish.Silica 1.0

// Rounded translucent surface used to group content.
Rectangle {
    default property alias content: inner.data
    property alias contentItem: inner
    property real padding: Theme.paddingLarge

    radius: Theme.paddingLarge
    color: Theme.rgba(Theme.primaryColor, Theme.colorScheme === Theme.LightOnDark ? 0.06 : 0.05)
    implicitHeight: inner.childrenRect.height + padding * 2

    Item {
        id: inner
        x: parent.padding
        y: parent.padding
        width: parent.width - parent.padding * 2
        height: parent.height - parent.padding * 2
    }
}
