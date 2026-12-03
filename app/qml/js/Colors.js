.pragma library

// Ring gradients, start -> middle -> end. Each palette is vivid enough to read
// on both dark and light Silica ambiences.
var palettes = [
    { name: "Aurora", colors: ["#00E5A0", "#00B4FF", "#7C5CFF"] },
    { name: "Sunset", colors: ["#FFC24B", "#FF6A5C", "#E8307B"] },
    { name: "Berry",  colors: ["#FF7AD9", "#B24DFF", "#5B3BFF"] },
    { name: "Lime",   colors: ["#E2FF4D", "#5BE37D", "#00B8A9"] },
    { name: "Ocean",  colors: ["#7DF9FF", "#2D9CFF", "#2346D8"] },
    { name: "Ember",  colors: ["#FFE45C", "#FF9A3C", "#FF3B3B"] }
]

// Fixed metric colors, like the tiles of mobile fitness apps.
var distanceColor = "#2DB7F5"
var calorieColor  = "#FF6B4A"
var timeColor     = "#3DD68C"
var streakColor   = "#FF9F1C"
var bestColor     = "#FFC83D"

function _parse(c) {
    var s = String(c)
    if (s.charAt(0) === "#")
        s = s.substring(1)
    if (s.length === 8)          // #AARRGGBB as produced by Qt
        s = s.substring(2)
    return {
        r: parseInt(s.substring(0, 2), 16),
        g: parseInt(s.substring(2, 4), 16),
        b: parseInt(s.substring(4, 6), 16)
    }
}

function _hex(v) {
    var h = Math.max(0, Math.min(255, Math.round(v))).toString(16)
    return h.length < 2 ? "0" + h : h
}

// Color at position t (0..1) along a multi-stop gradient, as "#rrggbb".
function mix(colors, t) {
    if (!colors || colors.length === 0)
        return "#ffffff"
    if (colors.length === 1)
        return String(colors[0])
    t = Math.max(0, Math.min(1, t))
    var scaled = t * (colors.length - 1)
    var i = Math.min(Math.floor(scaled), colors.length - 2)
    var f = scaled - i
    var a = _parse(colors[i])
    var b = _parse(colors[i + 1])
    return "#" + _hex(a.r + (b.r - a.r) * f) + _hex(a.g + (b.g - a.g) * f) + _hex(a.b + (b.b - a.b) * f)
}

// "#rrggbb" with an alpha channel, for canvas strokes.
function alpha(c, a) {
    var p = _parse(c)
    return "rgba(" + p.r + "," + p.g + "," + p.b + "," + a + ")"
}
