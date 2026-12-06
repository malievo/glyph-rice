import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// затемнение стола под панелями-карточками (лаунчер/чары/буфер/заметки/vpn) — как апстримный скрим 0.42.
// В real-glass полноэкранный скрим в слое панели заставлял Hyprland блюрить весь стол (ignore_alpha 0.001),
// поэтому панели держат прозрачный скрим, а затемнение рисует отдельный слой glyph-dim: он НЕ в blur-правилах,
// лежит выше окон и ниже Overlay-панелей — просто затемняет, без размытия.
PanelWindow {
    id: root
    property bool wanted: false
    property real a: wanted ? 0.42 : 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-dim"
    visible: a > 0.001
    Behavior on a { NumberAnimation { duration: Theme.t } }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: root.a
    }
}
