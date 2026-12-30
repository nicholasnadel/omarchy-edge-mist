import QtQuick
import "Preferences.js" as Pref

ShaderEffect {
    id: fx
    required property var prefs
    required property var colors
    property bool four: false
    property real side: 3
    property real distanceGain: 1
    property real velocityGain: .66
    property real phase: 1.3
    property real fade: 1
    property real design: prefs.style
    property real paletteId: prefs.colors
    property real sweep: four ? -1 : 1
    property real intensity: prefs.strength / 85
    property vector2d extent: Qt.vector2d(side < 2 ? height : width, side < 2 ? width : height)
    readonly property var stops: Pref.swatches(prefs.colors, colors, four)
    property color first: stops[0]
    property color middle: stops[1] || first
    property color last: stops[2] || first
    property color highlight: stops[3] || last
    fragmentShader: "mist.frag.qsb"
}
