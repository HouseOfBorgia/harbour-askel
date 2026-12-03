import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/Colors.js" as Colors

Page {
    id: page

    allowedOrientations: Orientation.All

    RemorsePopup { id: remorse }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        PullDownMenu {
            MenuItem {
                text: qsTr("Fill history with sample data")
                onClicked: {
                    var n = tracker.generateDemoData()
                    notice.show(qsTr("Added %n sample day(s)", "", n))
                }
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: qsTr("Settings") }

            // ---------------------------------------------------- goal
            SectionHeader { text: qsTr("Daily goal") }

            Item {
                width: parent.width
                height: goalRing.height

                ProgressRing {
                    id: goalRing
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Theme.itemSizeHuge * 1.6
                    height: width
                    value: tracker.goal > 0 ? tracker.todaySteps / tracker.goal : 0
                    thickness: width * 0.1
                }
                Column {
                    anchors.centerIn: goalRing
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: app.fmt(goalSlider.value)
                        font.pixelSize: Theme.fontSizeExtraLarge
                        font.family: Theme.fontFamilyHeading
                        color: Theme.primaryColor
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: qsTr("steps / day")
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                    }
                }
            }

            Slider {
                id: goalSlider
                width: parent.width
                minimumValue: 1000
                maximumValue: 30000
                stepSize: 500
                value: tracker.goal
                label: qsTr("≈ %1 %2 a day").arg(app.distanceText(value)).arg(app.distanceUnit)
                onReleased: tracker.goal = value
            }

            Flow {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                Repeater {
                    model: [5000, 7500, 10000, 12500, 15000, 20000]
                    Pill {
                        text: app.compact(modelData)
                        tint: app.accent
                        filled: tracker.goal === modelData
                        onClicked: tracker.goal = modelData
                    }
                }
            }

            // ---------------------------------------------------- colors
            SectionHeader { text: qsTr("Colors") }

            Grid {
                id: swatches
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                columns: page.isPortrait ? 3 : 6
                readonly property real cellWidth: width / columns

                Repeater {
                    model: Colors.palettes
                    BackgroundItem {
                        width: swatches.cellWidth
                        height: swatchColumn.height + Theme.paddingLarge
                        onClicked: tracker.paletteIndex = index

                        Column {
                            id: swatchColumn
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Theme.paddingMedium
                            spacing: Theme.paddingSmall

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Theme.iconSizeLarge * 1.1
                                height: width

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: tracker.paletteIndex === index ? Math.max(2, Theme.paddingSmall / 2) : 0
                                    border.color: Theme.highlightColor
                                }
                                ProgressRing {
                                    anchors.fill: parent
                                    anchors.margins: Theme.paddingSmall + 2
                                    colors: modelData.colors
                                    value: 0.8
                                    thickness: width * 0.2
                                    animated: false
                                }
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.name
                                font.pixelSize: Theme.fontSizeExtraSmall
                                color: tracker.paletteIndex === index ? Theme.highlightColor : Theme.secondaryColor
                            }
                        }
                    }
                }
            }

            // ---------------------------------------------------- body
            SectionHeader { text: qsTr("Distance and energy") }

            ComboBox {
                label: qsTr("Units")
                currentIndex: tracker.imperial ? 1 : 0
                menu: ContextMenu {
                    MenuItem { text: qsTr("Metric (km)") }
                    MenuItem { text: qsTr("Imperial (mi)") }
                }
                onCurrentIndexChanged: tracker.imperial = currentIndex === 1
            }

            Slider {
                width: parent.width
                minimumValue: 40
                maximumValue: 120
                stepSize: 1
                value: tracker.strideCm
                label: qsTr("Stride length")
                valueText: tracker.imperial ? qsTr("%1 in").arg(Math.round(value / 2.54))
                                            : qsTr("%1 cm").arg(value)
                onReleased: tracker.strideCm = value
            }

            Slider {
                width: parent.width
                minimumValue: 35
                maximumValue: 180
                stepSize: 1
                value: tracker.weightKg
                label: qsTr("Body weight")
                valueText: tracker.imperial ? qsTr("%1 lb").arg(Math.round(value * 2.20462))
                                            : qsTr("%1 kg").arg(value)
                onReleased: tracker.weightKg = value
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: qsTr("Stride is roughly 0.415 × your height. Distance, energy and active time are estimates.")
            }

            // ---------------------------------------------------- sensor
            SectionHeader { text: qsTr("Step sensor") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("Steps are counted while Askel is running, also minimized in the background. Closing the app stops the sensor session.")
            }

            DetailItem {
                label: qsTr("Status")
                value: tracker.sensorStatus
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                font.family: "monospace"
                color: Theme.secondaryColor
                text: tracker.diagnostics
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Restart sensor")
                onClicked: tracker.restartSensor()
            }

            // ---------------------------------------------------- data
            SectionHeader { text: qsTr("Data") }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Erase history")
                color: "#FF4F5E"
                onClicked: remorse.execute(qsTr("Erasing all step history"), function() { tracker.resetAll() })
            }

            Item { width: 1; height: Theme.paddingLarge }
        }

        VerticalScrollDecorator { }
    }

    // brief toast
    Rectangle {
        id: notice
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.paddingLarge * 2 }
        width: noticeLabel.width + Theme.paddingLarge * 2
        height: noticeLabel.height + Theme.paddingMedium * 2
        radius: height / 2
        color: app.accent
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { FadeAnimation { } }

        function show(text) {
            noticeLabel.text = text
            opacity = 1
            noticeTimer.restart()
        }
        Timer { id: noticeTimer; interval: 2500; onTriggered: notice.opacity = 0 }
        Label {
            id: noticeLabel
            anchors.centerIn: parent
            color: "white"
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
