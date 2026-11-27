import QtQuick
import qs
import qs.components
import ".."

// HOME глубже: что делает дом, когда на столе работают. Дом — визитка пустого стола, не фон под окнами
DeepPage {
    caption: "home · advanced · desk and windows"

    DeepGroup { text: "desk" }

    DeepRow {
        label: "hide when a window is open"
        sub: "the whole desk fades out — clock, date, greeting, bento · wallpaper stays · back when the last window closes"
        Toggle {
            text: "hide"
            on: Theme.state.deskHide
            onFlip: Theme.state.deskHide = !Theme.state.deskHide
        }
    }
    Lb { topPadding: 20; text: "works in the scrolling layout too — the desk leaves the side gaps · the bar keeps the same clock"; px: 10 }
}
