import QtQuick 2.6
import Sailfish.Silica 1.0
import "../js/Colors.js" as Colors

// Activity-ring style progress: a sweep-gradient arc with round caps that
// laps around (with a shadowed tip) once the goal is exceeded.
Canvas {
    id: ring

    property real value: 0                  // 1.0 == goal; may exceed 1
    property var colors: app.ringColors
    property real thickness: Math.min(width, height) * 0.12
    property bool animated: true
    property int duration: 1200
    property color trackColor: Theme.rgba(Theme.primaryColor,
                                          Theme.colorScheme === Theme.LightOnDark ? 0.09 : 0.12)

    property real shown: 0
    Behavior on shown {
        enabled: ring.animated
        NumberAnimation { duration: ring.duration; easing.type: Easing.OutCubic }
    }

    onValueChanged: shown = Math.max(0, value)
    Component.onCompleted: shown = Math.max(0, value)

    onShownChanged: requestPaint()
    onColorsChanged: requestPaint()
    onThicknessChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    antialiasing: true

    function _arc(ctx, cx, cy, r, from, to) {
        var start = -Math.PI / 2
        var n = Math.max(2, Math.ceil((to - from) * 120))
        var step = (to - from) / n
        for (var i = 0; i < n; i++) {
            var f0 = from + step * i
            var f1 = f0 + step
            ctx.strokeStyle = Colors.mix(colors, (f0 + f1) / 2)
            ctx.beginPath()
            // small overlap so butt-capped segments leave no hairline seams
            ctx.arc(cx, cy, r, start + f0 * 2 * Math.PI,
                    start + Math.min(f1 * 2 * Math.PI + 0.012, to * 2 * Math.PI), false)
            ctx.stroke()
        }
    }

    function _dot(ctx, x, y, radius, color) {
        ctx.fillStyle = color
        ctx.beginPath()
        ctx.arc(x, y, radius, 0, 2 * Math.PI, false)
        ctx.fill()
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var cx = width / 2
        var cy = height / 2
        var r = Math.min(width, height) / 2 - thickness / 2 - thickness * 0.15
        if (r <= 0)
            return

        ctx.lineWidth = thickness
        ctx.lineCap = "butt"

        ctx.strokeStyle = trackColor
        ctx.beginPath()
        ctx.arc(cx, cy, r, 0, 2 * Math.PI, false)
        ctx.stroke()

        var p = shown
        if (p < 0.002)
            return

        var full = Math.min(p, 1)
        _arc(ctx, cx, cy, r, 0, full)
        // round start cap
        _dot(ctx, cx, cy - r, thickness / 2, Colors.mix(colors, 0))

        var tipFraction = full
        if (p > 1) {
            var extra = p - 1
            // only the last lap is visible; keep it under one turn
            extra = extra - Math.floor(extra)
            if (extra < 0.002 && p > 1.002)
                extra = 0.999
            _arc(ctx, cx, cy, r, 0, extra)
            tipFraction = extra
        }

        // end cap; casts a shadow once lapping so the tip reads as on top
        var a = -Math.PI / 2 + tipFraction * 2 * Math.PI
        var tx = cx + r * Math.cos(a)
        var ty = cy + r * Math.sin(a)
        if (p > 1) {
            ctx.save()
            ctx.shadowColor = "rgba(0,0,0,0.55)"
            ctx.shadowBlur = thickness * 0.45
            _dot(ctx, tx, ty, thickness / 2, Colors.mix(colors, tipFraction))
            ctx.restore()
        }
        _dot(ctx, tx, ty, thickness / 2, Colors.mix(colors, tipFraction))
    }
}
