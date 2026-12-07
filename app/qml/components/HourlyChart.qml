import QtQuick 2.6
import Sailfish.Silica 1.0
import "../js/Colors.js" as Colors

// 24 rounded gradient bars, one per hour. Touch and drag to inspect a bar.
Item {
    id: chart

    property var values: []
    property int currentHour: -1          // highlighted (e.g. the current hour)
    property var colors: app.ringColors
    property int selected: -1

    readonly property int maxValue: {
        var m = 0
        for (var i = 0; i < values.length; i++)
            m = Math.max(m, values[i])
        return m
    }
    readonly property real scaleMax: Math.max(maxValue, 250) * 1.1
    readonly property real barArea: height - labels.height - header.height - Theme.paddingSmall * 2

    property real grow: 0
    NumberAnimation on grow { id: growAnim; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
    onValuesChanged: if (grow === 0) growAnim.restart()

    implicitHeight: Theme.itemSizeHuge * 1.6

    function hourLabel(h) {
        return (h < 10 ? "0" : "") + h + ":00"
    }

    Item {
        id: header
        width: parent.width
        height: headerLabel.height

        Label {
            id: headerLabel
            width: parent.width
            font.pixelSize: Theme.fontSizeExtraSmall
            color: chart.selected >= 0 ? Theme.highlightColor : Theme.secondaryColor
            truncationMode: TruncationMode.Fade
            text: chart.selected >= 0
                  ? qsTr("%1–%2 · %3 steps").arg(chart.hourLabel(chart.selected))
                                            .arg(chart.hourLabel((chart.selected + 1) % 24))
                                            .arg(app.fmt(chart.values[chart.selected] || 0))
                  : (chart.maxValue > 0
                     ? qsTr("Peak %1 steps / hour").arg(app.fmt(chart.maxValue))
                     : qsTr("No steps recorded yet"))
        }
    }

    // faint guide lines
    Repeater {
        model: 3
        Rectangle {
            x: 0
            width: chart.width
            height: 1
            y: header.height + Theme.paddingSmall + chart.barArea * index / 2
            color: Theme.rgba(Theme.primaryColor, 0.07)
        }
    }

    Row {
        id: bars
        y: header.height + Theme.paddingSmall
        width: parent.width
        height: chart.barArea
        spacing: Math.max(2, Math.round(width / 24 * 0.28))

        Repeater {
            model: 24
            Item {
                width: (bars.width - bars.spacing * 23) / 24
                height: bars.height

                readonly property int v: chart.values[index] || 0
                readonly property bool active: index === chart.selected || (chart.selected < 0 && index === chart.currentHour)

                Rectangle {
                    // empty-hour marker
                    visible: parent.v === 0
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: Theme.rgba(Theme.primaryColor, index === chart.currentHour ? 0.35 : 0.12)
                }

                Rectangle {
                    visible: parent.v > 0
                    anchors.bottom: parent.bottom
                    width: parent.width
                    radius: width / 2
                    height: Math.max(width, parent.height * parent.v / chart.scaleMax * chart.grow)
                    opacity: chart.selected >= 0 && !parent.active ? 0.35 : 1.0
                    Behavior on opacity { FadeAnimation { duration: 150 } }
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: chart.colors[2] }
                        GradientStop { position: 1.0; color: chart.colors[0] }
                    }
                }
            }
        }
    }

    Item {
        id: labels
        anchors.bottom: parent.bottom
        width: parent.width
        height: Theme.fontSizeTiny * 1.6

        Repeater {
            model: [0, 6, 12, 18]
            Label {
                readonly property real slot: (bars.width + bars.spacing) / 24
                x: Math.max(0, slot * modelData + (slot - bars.spacing) / 2 - width / 2)
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
                text: chart.hourLabel(modelData)
            }
        }
    }

    // Tap or drag sideways to inspect a bar. Vertical drags are left to the
    // page, so the chart does not block scrolling.
    MouseArea {
        anchors.fill: parent
        function pick(x) {
            var slot = (bars.width + bars.spacing) / 24
            chart.selected = Math.max(0, Math.min(23, Math.floor(x / slot)))
        }
        onPositionChanged: pick(mouse.x)
        onReleased: {
            pick(mouse.x)
            clearTimer.restart()
        }
        onCanceled: chart.selected = -1
    }

    Timer {
        id: clearTimer
        interval: 2500
        onTriggered: chart.selected = -1
    }
}
