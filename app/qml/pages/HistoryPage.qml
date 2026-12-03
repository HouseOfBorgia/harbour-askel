import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/Colors.js" as Colors

Page {
    id: page

    allowedOrientations: Orientation.All

    property int kind: 0          // 0 week, 1 month, 2 year
    property int offset: 0
    property var period: tracker.period(kind, offset)

    function reload() { period = tracker.period(kind, offset) }
    onKindChanged: reload()
    onOffsetChanged: reload()

    Connections {
        target: tracker
        onHistoryChanged: page.reload()
    }

    function openItem(item) {
        if (page.kind === 2) {
            // month in the year view: jump into that month
            var parts = item.key.split("-")
            var today = tracker.todayKey.split("-")
            var diff = (parseInt(parts[0], 10) * 12 + parseInt(parts[1], 10))
                     - (parseInt(today[0], 10) * 12 + parseInt(today[1], 10))
            page.kind = 1
            page.offset = diff
        } else {
            pageStack.push(Qt.resolvedUrl("DayPage.qml"), { dayKey: item.key })
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: qsTr("History") }

            // ---- segmented control
            Rectangle {
                id: segments
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: Theme.itemSizeSmall
                radius: height / 2
                color: Theme.rgba(Theme.primaryColor, 0.08)

                Rectangle {
                    // sliding selection
                    y: Theme.paddingSmall / 2
                    height: parent.height - Theme.paddingSmall
                    width: (parent.width - Theme.paddingSmall) / 3
                    x: Theme.paddingSmall / 2 + width * page.kind
                    radius: height / 2
                    Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        GradientStop { position: 0; color: app.accentStart }
                        GradientStop { position: 1; color: app.accent }
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.margins: Theme.paddingSmall / 2
                    Repeater {
                        model: [qsTr("Week"), qsTr("Month"), qsTr("Year")]
                        MouseArea {
                            width: parent.width / 3
                            height: parent.height
                            onClicked: {
                                page.offset = 0
                                page.kind = index
                            }
                            Label {
                                anchors.centerIn: parent
                                text: modelData
                                font.pixelSize: Theme.fontSizeSmall
                                font.bold: page.kind === index
                                color: page.kind === index ? "white" : Theme.primaryColor
                            }
                        }
                    }
                }
            }

            // ---- period navigation
            Item {
                width: parent.width
                height: Theme.itemSizeSmall

                IconButton {
                    anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin - Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                    icon.source: "image://theme/icon-m-left"
                    onClicked: page.offset -= 1
                }
                Column {
                    anchors.centerIn: parent
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: page.period.title
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.highlightColor
                    }
                }
                IconButton {
                    anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin - Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                    icon.source: "image://theme/icon-m-right"
                    enabled: page.period.hasNext
                    opacity: enabled ? 1 : 0.2
                    onClicked: page.offset += 1
                }
            }

            // ---- chart
            Card {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin

                BarChart {
                    width: parent.width
                    height: Theme.itemSizeHuge * (page.isPortrait ? 2.2 : 1.6)
                    items: page.period.items
                    goal: page.period.goal
                    labelEvery: page.kind === 1 ? 5 : 1
                    onActivated: page.openItem(page.period.items[index])
                }
            }

            // ---- summary tiles
            Grid {
                id: grid
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                columns: page.isPortrait ? 2 : 4
                spacing: Theme.paddingMedium
                readonly property real cellWidth: (width - spacing * (columns - 1)) / columns

                StatTile {
                    width: grid.cellWidth
                    tint: app.accent
                    icon: "../images/footsteps.png"
                    value: app.fmt(page.period.average)
                    unit: qsTr("steps")
                    caption: qsTr("Daily average")
                }
                StatTile {
                    width: grid.cellWidth
                    tint: Colors.distanceColor
                    icon: "../images/pin.png"
                    value: app.distanceText(page.period.total)
                    unit: app.distanceUnit
                    caption: qsTr("Total · %1 steps").arg(app.compact(page.period.total))
                }
                StatTile {
                    width: grid.cellWidth
                    tint: Colors.bestColor
                    icon: "../images/trophy.png"
                    value: app.fmt(page.period.best)
                    unit: qsTr("steps")
                    caption: page.period.best > 0 ? qsTr("Best · %1").arg(page.period.bestLabel) : qsTr("Best day")
                }
                StatTile {
                    width: grid.cellWidth
                    tint: Colors.timeColor
                    icon: "../images/flag.png"
                    value: page.period.goalsMet
                    unit: qsTr("/ %1").arg(page.period.countedDays)
                    caption: qsTr("Goals met")
                }
            }

            // ---- day / month list
            SectionTitle {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: page.kind === 2 ? qsTr("Months") : qsTr("Days")
            }

            Column {
                width: parent.width

                Repeater {
                    // newest first, skip the future
                    model: {
                        var list = []
                        var items = page.period.items || []
                        for (var i = items.length - 1; i >= 0; i--)
                            if (!items[i].isFuture)
                                list.push(items[i])
                        return list
                    }

                    BackgroundItem {
                        width: parent.width
                        height: Theme.itemSizeMedium
                        onClicked: page.openItem(modelData)

                        ProgressRing {
                            id: miniRing
                            x: Theme.horizontalPageMargin
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.iconSizeMedium
                            height: width
                            value: modelData.progress
                            thickness: width * 0.18
                            animated: false
                        }

                        Column {
                            anchors {
                                left: miniRing.right; leftMargin: Theme.paddingLarge
                                right: stepsLabel.left; rightMargin: Theme.paddingMedium
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: Theme.paddingSmall / 2

                            Label {
                                width: parent.width
                                text: modelData.isToday && page.kind !== 2 ? qsTr("Today") : modelData.label
                                color: highlighted ? Theme.highlightColor : Theme.primaryColor
                                truncationMode: TruncationMode.Fade
                            }
                            Rectangle {
                                width: parent.width
                                height: Theme.paddingSmall
                                radius: height / 2
                                color: Theme.rgba(Theme.primaryColor, 0.1)
                                Rectangle {
                                    height: parent.height
                                    radius: height / 2
                                    width: Math.max(height, parent.width * Math.min(1, modelData.progress))
                                    visible: modelData.steps > 0
                                    color: modelData.progress >= 1 ? app.accent : Theme.rgba(app.accent, 0.55)
                                }
                            }
                        }

                        Label {
                            id: stepsLabel
                            anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                            text: app.fmt(modelData.steps)
                            font.pixelSize: Theme.fontSizeMedium
                            color: modelData.progress >= 1 ? Theme.highlightColor : Theme.secondaryColor
                        }
                    }
                }
            }

            Label {
                visible: page.period.total === 0
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeMedium
                text: qsTr("No steps recorded in this period. Carry your phone and your steps will show up here.")
            }
        }

        VerticalScrollDecorator { }
    }
}
