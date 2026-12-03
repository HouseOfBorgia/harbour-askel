import QtQuick 2.6
import Sailfish.Silica 1.0

// Seven mini rings, one per day, like a fitness app's weekly summary.
Row {
    id: strip

    property var days: []
    signal dayClicked(string dayKey)

    readonly property real cell: width / Math.max(1, days.length)

    Repeater {
        model: strip.days
        BackgroundItem {
            width: strip.cell
            height: column.height + Theme.paddingMedium
            highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
            onClicked: strip.dayClicked(modelData.key)

            Column {
                id: column
                anchors.horizontalCenter: parent.horizontalCenter
                y: Theme.paddingSmall / 2
                spacing: Theme.paddingSmall

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(dayLabel.width + Theme.paddingMedium, height)
                    height: dayLabel.height + Theme.paddingSmall / 2
                    radius: height / 2
                    color: modelData.isToday ? app.accent : "transparent"
                    Label {
                        id: dayLabel
                        anchors.centerIn: parent
                        text: modelData.narrow
                        font.pixelSize: Theme.fontSizeExtraSmall
                        font.bold: modelData.isToday
                        color: modelData.isToday ? "white" : Theme.secondaryColor
                    }
                }

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(strip.cell - Theme.paddingSmall, Theme.iconSizeLarge)
                    height: width

                    ProgressRing {
                        anchors.fill: parent
                        value: modelData.progress
                        thickness: width * 0.17
                        duration: 900 + index * 80
                    }
                    Image {
                        visible: modelData.progress >= 1
                        anchors.centerIn: parent
                        width: parent.width * 0.36
                        height: width
                        sourceSize.width: width
                        sourceSize.height: height
                        source: "../images/check.png"
                        opacity: Theme.colorScheme === Theme.LightOnDark ? 1 : 0
                    }
                    Rectangle {
                        // light ambience: colored dot instead of white check
                        visible: modelData.progress >= 1 && Theme.colorScheme !== Theme.LightOnDark
                        anchors.centerIn: parent
                        width: parent.width * 0.3
                        height: width
                        radius: width / 2
                        color: app.accent
                    }
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.steps > 0 ? app.compact(modelData.steps) : "–"
                    font.pixelSize: Theme.fontSizeTiny
                    color: modelData.isToday ? Theme.highlightColor : Theme.secondaryColor
                }
            }
        }
    }
}
