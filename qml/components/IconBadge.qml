import QtQuick 2.6
import Sailfish.Silica 1.0

// White glyph on a colored disc.
Rectangle {
    property alias source: glyph.source
    property real glyphScale: 0.58

    width: Theme.iconSizeMedium * 0.8
    height: width
    radius: width / 2

    Image {
        id: glyph
        anchors.centerIn: parent
        width: parent.width * parent.glyphScale
        height: width
        sourceSize.width: width
        sourceSize.height: height
        smooth: true
        fillMode: Image.PreserveAspectFit
    }
}
