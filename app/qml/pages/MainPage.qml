import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/Colors.js" as Colors

Page {
    id: page

    allowedOrientations: Orientation.All

    readonly property int steps: tracker.todaySteps
    readonly property int goal: tracker.goal
    readonly property real progress: goal > 0 ? steps / goal : 0
    readonly property bool isLandscape: page.orientation & Orientation.LandscapeMask

    property var week: tracker.recentDays(7)
    property real shownSteps: 0
    Behavior on shownSteps { NumberAnimation { duration: 1200; easing.type: Easing.OutCubic } }
    onStepsChanged: shownSteps = steps
    Component.onCompleted: shownSteps = steps

    Connections {
        target: tracker
        onHistoryChanged: page.week = tracker.recentDays(7)
        onTodayChanged: {
            page.week = tracker.recentDays(7)
            page.maybeCelebrate()
        }
    }

    function maybeCelebrate() {
        if (steps >= goal && tracker.celebratedDay !== tracker.todayKey
                && page.status === PageStatus.Active && Qt.application.state === Qt.ApplicationActive) {
            tracker.celebratedDay = tracker.todayKey
            celebration.show()
        }
    }
    onStatusChanged: if (status === PageStatus.Active) maybeCelebrate()

    function openDay(key) {
        // This page already is today; opening today's day page on top of it
        // looked like a duplicated main screen.
        if (key === tracker.todayKey)
            return
        app.openPage(Qt.resolvedUrl("DayPage.qml"), { dayKey: key })
    }

    SilicaFlickable {
        id: flick
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge * 2

        PullDownMenu {
            MenuItem {
                text: qsTr("Settings")
                onClicked: app.openPage(Qt.resolvedUrl("SettingsPage.qml"))
            }
            MenuItem {
                text: qsTr("History")
                onClicked: app.openPage(Qt.resolvedUrl("HistoryPage.qml"))
            }
            MenuItem {
                text: qsTr("Refresh")
                onClicked: tracker.refresh()
            }
        }

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader {
                title: qsTr("Today")
                description: Qt.formatDate(new Date(), "dddd d MMMM")
            }

            // ---- sensor problem banner
            Card {
                visible: tracker.sensorState >= 3
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                color: tracker.sensorState === 5 ? Theme.rgba(app.accent, 0.15) : Theme.rgba("#FF4F5E", 0.18)

                Column {
                    width: parent.width
                    spacing: Theme.paddingMedium
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.primaryColor
                        text: {
                            switch (tracker.sensorState) {
                            case 6: return qsTr("Steps are counted by Askel's background service, which has not started yet. Install the harbour-askel-daemon package, or restart the phone if it is installed.")
                            case 5: return qsTr("Step counting is switched off.")
                            case 4: return qsTr("Askel's background service is stopped. Restart the phone, or reinstall harbour-askel-daemon if you removed it.")
                            }
                            return qsTr("The step counter could not be started. Steps are only counted on devices with a hardware pedometer.")
                        }
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tracker.sensorState === 5 ? qsTr("Turn on") : qsTr("Check again")
                        onClicked: {
                            if (tracker.sensorState === 5)
                                tracker.countingEnabled = true
                            else
                                tracker.refresh()
                        }
                    }
                }
            }

            // ---- hero ring
            Item {
                id: hero
                width: parent.width
                height: ringBox.height

                Item {
                    id: ringBox
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(page.width, page.height) * (page.isLandscape ? 0.62 : 0.78)
                    height: width

                    // soft glow behind the ring
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.74
                        height: width
                        radius: width / 2
                        color: Theme.rgba(app.accent, Math.min(0.18, 0.05 + page.progress * 0.13))
                        Behavior on color { ColorAnimation { duration: 600 } }
                    }

                    ProgressRing {
                        id: ring
                        anchors.fill: parent
                        value: page.progress
                        thickness: width * 0.1
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.paddingSmall / 2

                        IconBadge {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.iconSizeMedium * 0.9
                            color: app.accent
                            source: "../images/footsteps.png"
                        }

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: app.fmt(page.shownSteps)
                            font.pixelSize: ringBox.width * 0.17
                            font.family: Theme.fontFamilyHeading
                            font.weight: Font.Light
                            color: Theme.primaryColor
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("of %1 steps").arg(app.fmt(page.goal))
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondaryColor
                        }
                        Item { width: 1; height: Theme.paddingSmall }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: pct.width + Theme.paddingLarge * 1.5
                            height: pct.height + Theme.paddingSmall
                            radius: height / 2
                            color: page.progress >= 1 ? app.accent : Theme.rgba(app.accent, 0.2)
                            Label {
                                id: pct
                                anchors.centerIn: parent
                                font.pixelSize: Theme.fontSizeExtraSmall
                                font.bold: true
                                color: page.progress >= 1 ? "white" : Theme.primaryColor
                                text: page.progress >= 1
                                      ? qsTr("Goal reached · %1%").arg(Math.floor(page.progress * 100))
                                      : qsTr("%1% · %2 to go").arg(Math.floor(page.progress * 100))
                                                             .arg(app.fmt(page.goal - page.steps))
                            }
                        }
                    }
                }
            }

            // ---- chips: streak & goal
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingMedium

                Pill {
                    visible: tracker.streak > 0
                    icon: "../images/flame.png"
                    tint: Colors.streakColor
                    filled: true
                    text: qsTr("%n-day streak", "", tracker.streak)
                    onClicked: app.openPage(Qt.resolvedUrl("HistoryPage.qml"))
                }
                Pill {
                    icon: "../images/flag.png"
                    tint: app.accent
                    text: qsTr("Goal %1").arg(app.compact(page.goal))
                    onClicked: app.openPage(Qt.resolvedUrl("SettingsPage.qml"))
                }
            }

            // ---- metric tiles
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
                    value: app.distanceText(page.steps)
                    unit: app.distanceUnit
                    caption: qsTr("Distance")
                }
                StatTile {
                    width: tiles.tileWidth
                    tint: Colors.calorieColor
                    icon: "../images/flame.png"
                    value: app.fmt(app.calories(page.steps))
                    unit: qsTr("kcal")
                    caption: qsTr("Energy")
                }
                StatTile {
                    width: tiles.tileWidth
                    tint: Colors.timeColor
                    icon: "../images/clock.png"
                    value: app.minutesText(app.activeMinutes(page.steps))
                    unit: app.minutesUnit(app.activeMinutes(page.steps))
                    caption: qsTr("Active time")
                }
            }

            // ---- hourly activity
            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingSmall

                SectionTitle { text: qsTr("Activity") }

                Card {
                    width: parent.width
                    HourlyChart {
                        width: parent.width
                        height: implicitHeight
                        values: tracker.todayHourly
                        currentHour: new Date().getHours()
                    }
                }
            }

            // ---- week
            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingSmall

                SectionTitle {
                    text: qsTr("Last 7 days")
                    actionText: qsTr("History")
                    onActionClicked: app.openPage(Qt.resolvedUrl("HistoryPage.qml"))
                }

                Card {
                    width: parent.width
                    padding: Theme.paddingMedium
                    WeekStrip {
                        width: parent.width
                        days: page.week
                        onDayClicked: page.openDay(dayKey)
                    }
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: tracker.sensorStatus
            }
        }

        VerticalScrollDecorator { }
    }

    // ---- goal celebration overlay
    Item {
        id: celebration
        anchors.fill: parent
        visible: opacity > 0
        opacity: 0
        Behavior on opacity { FadeAnimation { duration: 400 } }

        function show() {
            opacity = 1
            confetti.burst()
            hideTimer.restart()
        }

        Timer { id: hideTimer; interval: 4500; onTriggered: celebration.opacity = 0 }

        Confetti {
            id: confetti
            anchors.fill: parent
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) * 0.8
            height: banner.height + Theme.paddingLarge * 2
            radius: Theme.paddingLarge * 1.5
            gradient: Gradient {
                GradientStop { position: 0; color: app.accentStart }
                GradientStop { position: 1; color: app.accentEnd }
            }

            Column {
                id: banner
                anchors.centerIn: parent
                width: parent.width - Theme.paddingLarge * 2
                spacing: Theme.paddingMedium

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: "../images/trophy.png"
                    width: Theme.iconSizeLarge
                    height: width
                    sourceSize.width: width
                    sourceSize.height: height
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Goal reached!")
                    font.pixelSize: Theme.fontSizeExtraLarge
                    font.family: Theme.fontFamilyHeading
                    color: "white"
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: tracker.streak > 1
                          ? qsTr("%1 steps today. That's a %2-day streak!").arg(app.fmt(page.steps)).arg(tracker.streak)
                          : qsTr("%1 steps today. Keep it up!").arg(app.fmt(page.steps))
                    font.pixelSize: Theme.fontSizeSmall
                    color: "white"
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: celebration.opacity = 0
        }
    }
}
