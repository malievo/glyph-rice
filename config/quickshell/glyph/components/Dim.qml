import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// затемнение стола под панелями-карточками (лаунчер/чары/буфер/заметки/vpn) — как апстримный скрим 0.42.
// В real-glass полноэкранный скрим в слое панели заставлял Hyprland блюрить весь стол (ignore_alpha 0.001),
// поэтому затемнение рисует отдельный слой glyph-dim: он НЕ в blur-правилах, лежит выше окон и ниже Overlay-панелей.
// Появление — плавный фейд без движения, уход — обратно.
PanelWindow {
    id: root
    property bool wanted: false
    property real dimAlpha: 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-dim"
    visible: dimAlpha > 0.002 || wanted

    NumberAnimation {
        id: anim
        target: root
        property: "dimAlpha"
    }
    onWantedChanged: {
        anim.stop();
        anim.to = wanted ? 0.42 : 0;
        anim.duration = wanted ? Theme.t : 220;
        anim.easing.type = wanted ? Easing.OutCubic : Easing.InCubic;
        anim.start();
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: root.dimAlpha
    }
}
