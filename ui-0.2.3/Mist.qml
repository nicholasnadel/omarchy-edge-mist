import QtQuick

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
    property real iridescence: prefs.colors === 3 ? (four ? -1 : 1) : 0
    property real intensity: prefs.strength / 85
    property vector2d extent: Qt.vector2d(side < 2 ? height : width, side < 2 ? width : height)
    readonly property bool mono: prefs.colors === 1
    readonly property bool amber: prefs.colors === 2
    property color first: amber ? "#d86522" : mono ? (colors.accent || "#55bbcc")
          : four ? (colors.magenta || colors.red || "#e0578f") : (colors.accent || colors.blue || "#7d61e0")
    property color middle: amber ? "#ffab36" : mono ? first
          : four ? (colors.orange || colors.red || "#eb927b") : (colors.bright_blue || colors.blue || first)
    property color last: amber ? "#ffe29a" : mono ? first
          : four ? (colors.yellow || colors.orange || "#ffc77d") : (colors.cyan || colors.green || "#52e5d4")
    fragmentShader: "mist.frag.qsb"
}
