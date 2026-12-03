import QtQuick 2.6
import Sailfish.Silica 1.0

// A short burst of falling confetti in the current palette.
Item {
    id: confetti

    property var colors: app.ringColors.concat(["#FFFFFF", "#FFD23F"])
    property int count: 60
    property bool running: false

    function burst() {
        running = false
        running = true
        stopTimer.restart()
    }

    Timer { id: stopTimer; interval: 4200; onTriggered: confetti.running = false }

    Repeater {
        model: confetti.running ? confetti.count : 0
        Rectangle {
            id: piece
            readonly property real startX: Math.random() * confetti.width
            readonly property real drift: (Math.random() - 0.5) * Theme.itemSizeHuge
            width: Theme.paddingSmall * (1 + Math.random())
            height: width * (1.6 + Math.random())
            radius: Math.random() < 0.3 ? width / 2 : 1
            color: confetti.colors[index % confetti.colors.length]
            x: startX
            y: -height

            ParallelAnimation {
                running: true
                NumberAnimation {
                    target: piece; property: "y"
                    from: -piece.height - Math.random() * confetti.height * 0.3
                    to: confetti.height + piece.height
                    duration: 2200 + Math.random() * 1800
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: piece; property: "x"
                    to: piece.startX + piece.drift
                    duration: 3200
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: piece; property: "rotation"
                    from: Math.random() * 360
                    to: Math.random() * 360 + 720 * (Math.random() < 0.5 ? -1 : 1)
                    duration: 3500
                }
            }
        }
    }
}
