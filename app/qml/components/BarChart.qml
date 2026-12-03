import QtQuick 2.6
import Sailfish.Silica 1.0

// Day / month bars with a dashed goal line. Bars that reached the goal use the
// full gradient, the rest are muted. Tap a bar to see its value, tap again to
// open it.
Item {
    id: chart

    property var items: []
    property int goal: 10000
    property var colors: app.ringColors
    property int labelEvery: 1
    property int selected: -1

    signal activated(int index)

    readonly property int maxValue: {
        var m = 0
        for (var i = 0; i < items.length; i++)
            m = Math.max(m, items[i].steps)
        return m
    }
    readonly property real scaleMax: Math.max(maxValue, goal, 1000) * 1.12
    readonly property real barArea: height - labels.height - header.height - Theme.paddingMedium

    property real grow: 0
    NumberAnimation on grow { id: growAnim; from: 0; to: 1; duration: 800; easing.type: Easing.OutCubic }
    onItemsChanged: { selected = -1; growAnim.restart() }

    implicitHeight: Theme.itemSizeHuge * 2

    Label {
        id: header
        width: parent.width
        font.pixelSize: Theme.fontSizeExtraSmall
        color: chart.selected >= 0 ? Theme.highlightColor : Theme.secondaryColor
        truncationMode: TruncationMode.Fade
        text: {
            if (chart.selected < 0 || !chart.items[chart.selected])
                return qsTr("Tap a bar for details")
            var it = chart.items[chart.selected]
            return qsTr("%1 · %2 steps").arg(it.label).arg(app.fmt(it.steps))
        }
    }

    Item {
        id: plot
        y: header.height + Theme.paddingMedium
        width: parent.width - goalTag.width - Theme.paddingSmall
        height: chart.barArea

        Repeater {
            model: 3
            Rectangle {
                width: plot.width
                height: 1
                y: plot.height * index / 3
                color: Theme.rgba(Theme.primaryColor, 0.06)
            }
        }

        Row {
            id: bars
            anchors.fill: parent
            spacing: chart.items.length > 14 ? Math.max(2, Math.round(plot.width / chart.items.length * 0.25))
                                             : Math.round(plot.width / Math.max(1, chart.items.length) * 0.32)

            Repeater {
                model: chart.items
                Item {
                    width: (bars.width - bars.spacing * (chart.items.length - 1)) / Math.max(1, chart.items.length)
                    height: bars.height

                    readonly property bool met: modelData.steps > 0 && modelData.steps >= modelData.goal
                    readonly property bool dimmed: chart.selected >= 0 && chart.selected !== index

                    Rectangle {
                        visible: modelData.steps === 0 && !modelData.isFuture
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.min(width, Theme.paddingSmall)
                        radius: height / 2
                        color: Theme.rgba(Theme.primaryColor, 0.12)
                    }

                    Rectangle {
                        visible: modelData.steps > 0
                        anchors.bottom: parent.bottom
                        width: parent.width
                        radius: Math.min(width / 2, Theme.paddingSmall * 1.5)
                        height: Math.max(radius * 2, parent.height * modelData.steps / chart.scaleMax * chart.grow)
                        opacity: (parent.met ? 1.0 : 0.45) * (parent.dimmed ? 0.45 : 1.0)
                        Behavior on opacity { FadeAnimation { duration: 150 } }
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: chart.colors[2] }
                            GradientStop { position: 1.0; color: chart.colors[0] }
                        }
                    }

                    Rectangle {
                        // today marker
                        visible: modelData.isToday
                        anchors { top: parent.bottom; topMargin: Theme.paddingSmall / 2; horizontalCenter: parent.horizontalCenter }
                        width: Theme.paddingSmall
                        height: width
                        radius: width / 2
                        color: chart.colors[1]
                    }
                }
            }
        }

        // dashed goal line
        Row {
            id: goalLine
            y: Math.round(plot.height - plot.height * chart.goal / chart.scaleMax)
            width: plot.width
            spacing: Theme.paddingSmall
            clip: true
            Repeater {
                model: Math.ceil(plot.width / (Theme.paddingSmall * 2)) + 1
                Rectangle {
                    width: Theme.paddingSmall
                    height: Math.max(2, Theme.paddingSmall / 3)
                    color: Theme.rgba(Theme.highlightColor, 0.8)
                }
            }
        }
    }

    Label {
        id: goalTag
        anchors { right: parent.right; verticalCenter: plot.top }
        anchors.verticalCenterOffset: goalLine.y
        font.pixelSize: Theme.fontSizeTiny
        font.bold: true
        color: Theme.highlightColor
        text: app.compact(chart.goal)
    }

    Item {
        id: labels
        anchors.bottom: parent.bottom
        width: plot.width
        height: Theme.fontSizeTiny * 1.8

        Repeater {
            model: chart.items
            Label {
                readonly property real slot: (bars.width + bars.spacing) / Math.max(1, chart.items.length)
                visible: index % chart.labelEvery === 0 || modelData.isToday
                x: Math.max(0, Math.min(labels.width - width, slot * index + (slot - bars.spacing) / 2 - width / 2))
                y: Theme.paddingSmall
                font.pixelSize: Theme.fontSizeTiny
                font.bold: modelData.isToday
                color: modelData.isToday ? Theme.highlightColor : Theme.secondaryColor
                text: chart.labelEvery > 1 && modelData.dayNumber !== undefined
                      ? String(modelData.dayNumber)
                      : String(chart.items.length <= 7 ? modelData.short : modelData.narrow)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            var slot = (bars.width + bars.spacing) / Math.max(1, chart.items.length)
            var i = Math.max(0, Math.min(chart.items.length - 1, Math.floor(mouse.x / slot)))
            if (chart.items[i].isFuture)
                return
            if (chart.selected === i)
                chart.activated(i)
            else
                chart.selected = i
        }
    }
}
