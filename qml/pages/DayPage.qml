import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/Colors.js" as Colors

Page {
    id: page

    property string dayKey
    property var day: tracker.day(dayKey)

    allowedOrientations: Orientation.All

    Connections {
        target: tracker
        onTodayChanged: if (page.day.isToday) page.day = tracker.day(page.dayKey)
        onHistoryChanged: page.day = tracker.day(page.dayKey)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader {
                title: page.day.isToday ? qsTr("Today") : page.day.short
                description: page.day.longLabel
            }

            Item {
                width: parent.width
                height: ringItem.height

                Item {
                    id: ringItem
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(page.width, page.height) * 0.6
                    height: width

                    ProgressRing {
                        anchors.fill: parent
                        value: page.day.progress
                        thickness: width * 0.11
                    }

                    Column {
                        anchors.centerIn: parent
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: app.fmt(page.day.steps)
                            font.pixelSize: ringItem.width * 0.18
                            font.family: Theme.fontFamilyHeading
                            font.weight: Font.Light
                            color: Theme.primaryColor
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("of %1 steps").arg(app.fmt(page.day.goal))
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: page.day.progress >= 1 ? qsTr("Goal reached")
                                                         : qsTr("%1%").arg(Math.floor(page.day.progress * 100))
                            font.pixelSize: Theme.fontSizeExtraSmall
                            font.bold: true
                            color: page.day.progress >= 1 ? app.accent : Theme.highlightColor
                        }
                    }
                }
            }

            Row {
                id: tiles
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingMedium
                readonly property real tileWidth: (width - spacing * 2) / 3

                StatTile {
                    width: tiles.tileWidth
                    tint: Colors.distanceColor
                    icon: "../images/pin.png"
                    value: app.distanceText(page.day.steps)
                    unit: app.distanceUnit
                    caption: qsTr("Distance")
                }
                StatTile {
                    width: tiles.tileWidth
                    tint: Colors.calorieColor
                    icon: "../images/flame.png"
                    value: app.fmt(app.calories(page.day.steps))
                    unit: qsTr("kcal")
                    caption: qsTr("Energy")
                }
                StatTile {
                    width: tiles.tileWidth
                    tint: Colors.timeColor
                    icon: "../images/clock.png"
                    value: app.minutesText(app.activeMinutes(page.day.steps))
                    unit: app.minutesUnit(app.activeMinutes(page.day.steps))
                    caption: qsTr("Active time")
                }
            }

            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingSmall

                SectionTitle { text: qsTr("Hour by hour") }

                Card {
                    width: parent.width
                    HourlyChart {
                        width: parent.width
                        height: implicitHeight
                        values: page.day.hourly
                        currentHour: page.day.isToday ? new Date().getHours() : -1
                    }
                }
            }
        }

        VerticalScrollDecorator { }
    }
}
