import QtQuick 2.6
import Sailfish.Silica 1.0
import "pages"
import "js/Colors.js" as Colors

ApplicationWindow {
    id: app

    readonly property var scheme: Colors.palettes[Math.max(0, Math.min(tracker.paletteIndex, Colors.palettes.length - 1))]
    readonly property var ringColors: scheme.colors
    readonly property color accent: scheme.colors[1]
    readonly property color accentStart: scheme.colors[0]
    readonly property color accentEnd: scheme.colors[2]

    property bool coverActive: false

    // Ignore taps while a page transition is running, so a double tap
    // cannot push the same page twice.
    function openPage(url, properties) {
        if (pageStack.busy)
            return
        pageStack.push(url, properties || {})
    }

    // Formatting helpers shared by all pages
    function fmt(n) {
        return Number(Math.round(n)).toLocaleString(Qt.locale(), "f", 0)
    }
    function compact(n) {
        if (n >= 1000)
            return Number(n / 1000).toLocaleString(Qt.locale(), "f", n % 1000 === 0 || n >= 100000 ? 0 : 1) + qsTr("k", "thousand steps abbreviation")
        return fmt(n)
    }
    function distance(steps) {
        var km = steps * tracker.strideCm / 100000
        return tracker.imperial ? km * 0.621371 : km
    }
    function distanceText(steps) {
        var v = distance(steps)
        return Number(v).toLocaleString(Qt.locale(), "f", v < 10 ? 2 : 1)
    }
    readonly property string distanceUnit: tracker.imperial ? qsTr("mi") : qsTr("km")
    // Walking burns roughly 0.5 kcal per kg of body weight per km.
    function calories(steps) {
        return steps * tracker.strideCm / 100000 * tracker.weightKg * 0.5
    }
    // ~100 steps per minute of brisk walking
    function activeMinutes(steps) {
        return Math.round(steps / 100)
    }
    function minutesText(minutes) {
        if (minutes < 60)
            return fmt(minutes)
        var h = Math.floor(minutes / 60)
        var m = minutes % 60
        return h + ":" + (m < 10 ? "0" + m : m)
    }
    function minutesUnit(minutes) {
        return minutes < 60 ? qsTr("min") : qsTr("h")
    }

    Binding {
        target: tracker
        property: "fastPolling"
        value: Qt.application.state === Qt.ApplicationActive || app.coverActive
    }

    initialPage: Component { MainPage { } }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations
}
