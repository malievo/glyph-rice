import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// затемнение стола под панелями-карточками (лаунчер/чары/буфер/заметки/vpn) — как апстримный скрим 0.42.
// В real-glass полноэкранный скрим в слое панели заставлял Hyprland блюрить весь стол (ignore_alpha 0.001),
// поэтому затемнение рисует отдельный слой glyph-dim: он НЕ в blur-правилах, лежит выше окон и ниже Overlay-панелей.
// Появление — «занавес» сверху вниз с мягкой нижней кромкой, уход — обратно вверх.
PanelWindow {
    id: root
    property bool wanted: false
    property real reveal: 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-dim"
    visible: reveal > 0.002 || wanted

    NumberAnimation {
        id: anim
        target: root
        property: "reveal"
        easing.type: Easing.OutCubic
    }
    onWantedChanged: {
        anim.stop();
        anim.to = wanted ? 1 : 0;
        anim.duration = wanted ? Theme.t : 220;
        anim.easing.type = wanted ? Easing.OutCubic : Easing.InCubic;
        anim.start();
    }

    Rectangle {
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: root.reveal * parent.height
        opacity: 0.42
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Theme.bg }
            GradientStop { position: 0.90; color: Theme.bg }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0) }
        }
    }
}
