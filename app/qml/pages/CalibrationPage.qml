import QtQuick 2.6
import Sailfish.Silica 1.0
import QtPositioning 5.2
import Nemo.KeepAlive 1.2
import "../components"
import "../js/Colors.js" as Colors

// Measures stride length = distance / steps over a real walk. Distance comes
// from GPS or from a distance the user already knows (e.g. a 400 m track).
Page {
    id: page

    allowedOrientations: Orientation.All

    property int mode: 0                    // 0 GPS, 1 known distance
    property string phase: "setup"          // setup | walking | finishing | result

    property int startSteps: 0
    readonly property int walkedSteps: Math.max(0, tracker.todaySteps - startSteps)
    property real gpsDistance: 0            // metres
    property var lastCoord: null
    property real accuracy: -1              // metres, -1 = no fix yet
    property var startTime
    property int elapsed: 0                 // seconds

    property real resultDistance: 0
    property int resultSteps: 0
    readonly property int resultStride: resultSteps > 0 ? Math.round(resultDistance * 100 / resultSteps) : 0
    readonly property int minSteps: mode === 0 ? 200 : 100
    readonly property real minDistance: mode === 0 ? 150 : 50
    readonly property bool resultValid: resultSteps >= minSteps && resultDistance >= minDistance
                                        && resultStride >= 35 && resultStride <= 130

    readonly property bool counting: tracker.sensorState === 2
    readonly property bool gpsReady: accuracy > 0 && accuracy <= 20
    readonly property real knownDistance: {
        var v = Number(String(distanceField.text).replace(",", "."))
        if (isNaN(v) || v <= 0)
            return 0
        return tracker.imperial ? v * 0.9144 : v       // yards -> metres
    }

    function distanceText(metres) {
        if (tracker.imperial)
            return qsTr("%1 yd").arg(Math.round(metres / 0.9144))
        return qsTr("%1 m").arg(Math.round(metres))
    }
    function strideText(cm) {
        return tracker.imperial ? qsTr("%1 in").arg(Math.round(cm / 2.54)) : qsTr("%1 cm").arg(cm)
    }
    function timeText(s) {
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + (r < 10 ? "0" + r : r)
    }

    function begin() {
        tracker.refresh()
        startSteps = tracker.todaySteps
        gpsDistance = 0
        lastCoord = null
        if (mode === 0 && gps.position.coordinate.isValid && gpsReady)
            lastCoord = QtPositioning.coordinate(gps.position.coordinate.latitude,
                                                 gps.position.coordinate.longitude)
        startTime = new Date()
        elapsed = 0
        phase = "walking"
    }

    function finish() {
        phase = "finishing"
        settleTimer.restart()      // let the last batch of steps arrive
    }

    function computeResult() {
        tracker.refresh()
        resultSteps = walkedSteps
        resultDistance = mode === 0 ? gpsDistance : knownDistance
        phase = "result"
    }

    function onFix(position) {
        if (!position.coordinate.isValid)
            return
        accuracy = position.horizontalAccuracyValid ? position.horizontalAccuracy : 999
        if (phase !== "walking" || accuracy > 20)
            return
        var here = QtPositioning.coordinate(position.coordinate.latitude, position.coordinate.longitude)
        if (!lastCoord) {
            lastCoord = here
            return
        }
        // Only add distance once we have moved further than the GPS
        // uncertainty, so standing-still jitter does not count as walking.
        var d = lastCoord.distanceTo(here)
        if (d >= Math.max(5, accuracy)) {
            gpsDistance += d
            lastCoord = here
        }
    }

    PositionSource {
        id: gps
        active: page.mode === 0 && page.status === PageStatus.Active
                && (page.phase === "setup" || page.phase === "walking")
        updateInterval: 1000
        preferredPositioningMethods: PositionSource.SatellitePositioningMethods
        onPositionChanged: page.onFix(position)
    }

    DisplayBlanking {
        preventBlanking: page.phase === "walking" || page.phase === "finishing"
    }

    Timer {
        interval: 1000
        repeat: true
        running: page.phase === "walking"
        onTriggered: page.elapsed = Math.round((new Date() - page.startTime) / 1000)
    }

    Timer {
        id: settleTimer
        interval: 6000
        onTriggered: page.computeResult()
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: qsTr("Calibrate stride") }

            // ------------------------------------------------ setup
            Column {
                visible: page.phase === "setup"
                width: parent.width
                spacing: Theme.paddingLarge

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    color: Theme.highlightColor
                    text: page.mode === 0
                          ? qsTr("Go outside, wait for a good GPS fix, press Start and walk at your normal pace for at least 300 m, ideally along a straight path. Keep this page open.")
                          : qsTr("Enter a distance you know exactly, such as a running-track lap (400 m). Press Start at the beginning, walk it at your normal pace, and press Finish at the end.")
                }

                ComboBox {
                    label: qsTr("Measure distance with")
                    currentIndex: page.mode
                    menu: ContextMenu {
                        MenuItem { text: qsTr("GPS") }
                        MenuItem { text: qsTr("Known distance") }
                    }
                    onCurrentIndexChanged: page.mode = currentIndex
                }

                TextField {
                    id: distanceField
                    visible: page.mode === 1
                    width: parent.width
                    label: tracker.imperial ? qsTr("Distance in yards") : qsTr("Distance in metres")
                    placeholderText: label
                    text: tracker.imperial ? "440" : "400"
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    EnterKey.iconSource: "image://theme/icon-m-enter-close"
                    EnterKey.onClicked: focus = false
                }

                DetailItem {
                    visible: page.mode === 0
                    label: qsTr("GPS")
                    value: page.accuracy < 0 ? qsTr("Searching…")
                         : page.gpsReady ? qsTr("Ready (±%1 m)").arg(Math.round(page.accuracy))
                         : qsTr("Weak signal (±%1 m)").arg(Math.round(page.accuracy))
                }

                Label {
                    visible: !page.counting
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    color: "#FF6B6B"
                    font.pixelSize: Theme.fontSizeSmall
                    text: qsTr("Step counting is not active (%1). Calibration needs the background service.").arg(tracker.sensorStatus)
                }

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Start")
                    enabled: page.counting && (page.mode === 0 ? page.gpsReady : page.knownDistance >= 50)
                    onClicked: page.begin()
                }
            }

            // ------------------------------------------------ walking
            Column {
                visible: page.phase === "walking" || page.phase === "finishing"
                width: parent.width
                spacing: Theme.paddingLarge

                Row {
                    id: liveTiles
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    spacing: Theme.paddingMedium
                    readonly property real tileWidth: (width - spacing * 2) / 3

                    StatTile {
                        width: liveTiles.tileWidth
                        tint: app.accent
                        icon: "../images/footsteps.png"
                        value: app.fmt(page.walkedSteps)
                        caption: qsTr("Steps")
                    }
                    StatTile {
                        width: liveTiles.tileWidth
                        tint: Colors.distanceColor
                        icon: "../images/pin.png"
                        value: page.mode === 0 ? page.distanceText(page.gpsDistance) : page.distanceText(page.knownDistance)
                        caption: page.mode === 0 ? qsTr("GPS distance") : qsTr("Distance")
                    }
                    StatTile {
                        width: liveTiles.tileWidth
                        tint: Colors.timeColor
                        icon: "../images/clock.png"
                        value: page.timeText(page.elapsed)
                        caption: qsTr("Time")
                    }
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    color: Theme.secondaryHighlightColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: page.phase === "finishing"
                          ? qsTr("Collecting the last steps…")
                          : page.mode === 0
                            ? (page.gpsDistance < 300
                               ? qsTr("Keep walking: %1 more for a reliable result. GPS ±%2 m.")
                                     .arg(page.distanceText(300 - page.gpsDistance)).arg(Math.round(Math.max(0, page.accuracy)))
                               : qsTr("Good. Walk further for more accuracy, or press Finish."))
                            : qsTr("Press Finish when you reach the end of the %1.").arg(page.distanceText(page.knownDistance))
                }

                BusyIndicator {
                    anchors.horizontalCenter: parent.horizontalCenter
                    running: page.phase === "finishing"
                    visible: running
                    size: BusyIndicatorSize.Medium
                }

                Button {
                    visible: page.phase === "walking"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Finish")
                    onClicked: page.finish()
                }
                Button {
                    visible: page.phase === "walking"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Cancel")
                    onClicked: page.phase = "setup"
                }
            }

            // ------------------------------------------------ result
            Column {
                visible: page.phase === "result"
                width: parent.width
                spacing: Theme.paddingLarge

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.strideText(page.resultStride)
                    font.pixelSize: Theme.fontSizeHuge
                    font.family: Theme.fontFamilyHeading
                    color: page.resultValid ? Theme.primaryColor : Theme.secondaryColor
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("%1 over %2 steps").arg(page.distanceText(page.resultDistance)).arg(app.fmt(page.resultSteps))
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.fontSizeSmall
                    color: page.resultValid ? Theme.highlightColor : "#FF6B6B"
                    text: {
                        if (page.resultSteps < page.minSteps || page.resultDistance < page.minDistance)
                            return qsTr("The walk was too short (at least %1 and %2 steps). Try a longer walk.")
                                       .arg(page.distanceText(page.minDistance)).arg(page.minSteps)
                        if (!page.resultValid)
                            return qsTr("This result looks wrong. Try again on a longer, straighter walk with good GPS.")
                        return qsTr("Your current stride setting is %1.").arg(page.strideText(tracker.strideCm))
                    }
                }
                Button {
                    visible: page.resultValid
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Use this stride")
                    onClicked: {
                        tracker.saveCalibration(page.resultStride)
                        pageStack.pop()
                    }
                }
                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Try again")
                    onClicked: page.phase = "setup"
                }
            }
        }

        VerticalScrollDecorator { }
    }
}
