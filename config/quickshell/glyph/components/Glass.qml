import QtQuick
import qs

// стекло панелей. real-glass (эксперимент): поверхность полупрозрачная, а за ней по-настоящему
// размывает компоновщик (layerrule blur в rules.lua) — видно то, что реально лежит под панелью:
// окна, обои. tint/rx/ry/sw/sh сохранены ради совместимости с вызовами;
// baked — запечённая текстура обоев как в Lucent (дом и обзор: они на весь экран, blur всего
// кадра дорог, а под домом всегда только обои).
Item {
    id: root

    required property var wall // GlassWall того же окна
    property string part: ""
    property bool baked: part === "widgets" || !Theme.state.realGlass
    property real rad: 0
    property real rx: 0
    property real ry: 0
    property real sw: 1920
    property real sh: 1080
    property color tint: Theme.surf(part, true)
    property color rim: Theme.rim(part)
    Behavior on tint { enabled: root.visible; ColorAnimation { duration: Theme.t } }
    Behavior on rim { enabled: root.visible; ColorAnimation { duration: Theme.t } }

    anchors.fill: parent
    z: -1
    visible: !!wall && wall.ready

    // настоящее стекло: полупрозрачная заливка + кромка, blur позади делает Hyprland
    Rectangle {
        anchors.fill: parent
        visible: !root.baked
        radius: root.rad
        color: root.tint
        border { width: 1; color: root.rim }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.baked
        readonly property var src: root.wall.source
        readonly property size size: Qt.size(width, height)
        readonly property vector4d uvRect: Qt.vector4d(
            root.rx / Math.max(1, root.sw),
            root.ry / Math.max(1, root.sh),
            width / Math.max(1, root.sw),
            height / Math.max(1, root.sh)
        )
        readonly property color tint: root.tint
        readonly property color rim: root.rim
        readonly property color lo: Theme.light ? Theme.fg : Theme.bg
        readonly property color hi: Theme.light ? Theme.bg : Theme.fg
        readonly property color bg: Theme.bg
        readonly property real rad: root.rad
        readonly property real mono: Theme.state.wallLook < 2 ? 1 : 0
        readonly property real bright: Theme.state.wallBright / 100
        fragmentShader: Qt.resolvedUrl("shaders/glass.frag.qsb")
    }
}
