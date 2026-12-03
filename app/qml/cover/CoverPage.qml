import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

CoverBackground {
    id: cover

    readonly property real progress: tracker.goal > 0 ? tracker.todaySteps / tracker.goal : 0

    Binding {
        target: app
        property: "coverActive"
        value: cover.status === Cover.Active
    }

    Item {
        id: ringBox
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.paddingLarge }
        width: parent.width * 0.8
        height: width

        ProgressRing {
            anchors.fill: parent
            value: cover.progress
            thickness: width * 0.11
            animated: cover.status === Cover.Active
        }

        Column {
            anchors.centerIn: parent
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: app.fmt(tracker.todaySteps)
                font.pixelSize: ringBox.width * (tracker.todaySteps >= 10000 ? 0.2 : 0.23)
                font.family: Theme.fontFamilyHeading
                color: Theme.primaryColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("steps")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }
    }

    Column {
        anchors { top: ringBox.bottom; topMargin: Theme.paddingMedium; horizontalCenter: parent.horizontalCenter }
        width: parent.width - Theme.paddingLarge * 2

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: cover.progress >= 1 ? qsTr("Goal reached!") : qsTr("%1% of %2").arg(Math.floor(cover.progress * 100))
                                                                              .arg(app.compact(tracker.goal))
            font.pixelSize: Theme.fontSizeSmall
            color: cover.progress >= 1 ? app.accent : Theme.highlightColor
            truncationMode: TruncationMode.Fade
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: tracker.streak > 1
            text: qsTr("%n-day streak", "", tracker.streak)
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    CoverActionList {
        CoverAction {
            iconSource: "image://theme/icon-cover-refresh"
            onTriggered: tracker.refresh()
        }
    }
}
