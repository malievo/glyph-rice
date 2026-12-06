//@ pragma IconTheme Rice
// тема значков своя, а не из qtengine: не загрузился он — Qt ищет только в hicolor, и у kcalc и т.п. пустые круги (#11)
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "bar"
import "buds"
import "cal"
import "charms"
import "clip"
import "components"
import "deck"
import "glyph"
import "home"
import "launcher"
import "note"
import "overview"
import "power"
import "prefs"
import "quick"
import "settings"
import "shot"
import "vpn"
import "wall"

// glyph: rice в духе nothing os. Дом на обоях, бар, лаунчер, быстрые настройки,
// Glyph-полосы по краям вместо OSD, остров уведомлений, меню питания, настройки, deck (дашборд снизу), буфер обмена, чары (эмодзи и символы), скриншоты, vpn, обои. Блокировка — отдельный процесс (lock.qml).
// Переключается с demonshot через `rice switch` / приложение Rice — бинды hypr общие (shell:*), каждый шелл берёт свои
ShellRoot {
    id: shell

    Launcher { id: launcher }
    Quick {
        id: quick
        onPowerRequested: power.open()
        onSettingsRequested: prefs.open()
        onPortalRequested: Qt.openUrlExternally("http://neverssl.com")
    }
    Power { id: power }
    Prefs { id: prefs; onWallRequested: walls.open() }
    Glyph {}
    Buds {}
    Cal { id: cal }
    Clip { id: clip }
    Note { id: note }
    Charms { id: charms }
    Deck { id: deck }
    Shot { id: shot }
    Happ { id: happ }
    Walls { id: walls }
    Overview { id: overview }

    // плавное затемнение под панелями-карточками (апстримный скрим 0.42 без blur всего стола — см. components/Dim.qml)
    Dim {
        id: dim
        wanted: Theme.state.realGlass && Theme.isGlass("panels")
            && (launcher.shown || charms.shown || clip.shown || note.shown || happ.shown)
    }

    // панель, открытая кликом из бара, держит бар на экране; клавиатурные (Super+A/P/Space) — нет.
    // Флаг снимается, когда все панели закрылись
    property bool barMenuHeld: false
    readonly property bool anyMenu: cal.open || quick.open || power.visible || launcher.shown || happ.shown
    onAnyMenuChanged: if (!shell.anyMenu) shell.barMenuHeld = false
    Binding { target: Sys; property: "barMenu"; value: shell.barMenuHeld && shell.anyMenu }

    Variants {
        model: Quickshell.screens
        Scope {
            id: s
            required property var modelData
            Back { screen: s.modelData }
            // бар и дом можно снять с экрана (настройки → display), обои остаются. Здесь, а не в окне: visible от своего
            // screen — петля (окно пересоздаётся, screen меняется)
            Home { screen: s.modelData; visible: Theme.scr(s.modelData.name, "home") }
            Hot { screen: s.modelData; onTriggered: quick.peek() }
            Bar {
                screen: s.modelData
                visible: Theme.scr(s.modelData.name, "bar")
                onMarkClicked: { if (!launcher.shown) shell.barMenuHeld = true; launcher.toggle(); }
                onTrayClicked: { if (!quick.open) shell.barMenuHeld = true; quick.toggle(); }
                onPowerClicked: {
                    if (power.visible) power.close();
                    else { shell.barMenuHeld = true; power.open(); }
                }
                onClockClicked: { if (!cal.open) shell.barMenuHeld = true; cal.toggle(); }
                onVpnClicked: { if (!happ.shown) shell.barMenuHeld = true; happ.toggle(); }
            }
        }
    }

    // hypr как у demonshot: его Rules (settings/Rules.qml, тот же ~/.config/demonshot/rules.json) ставит монитор, ввод,
    // движение, ночник и hypridle; сверху Theme.apply — свои цвета рамок, скругление и kitty. Его же зовём при смене темы
    Component.onCompleted: {
        termGlass = Theme.isGlass("term");
        hypr();
        if (Theme.state.paint) Theme.apps(); // rice start ставит ссылки на term/ — цвет надо вернуть
        Rules.night();
        Rules.idle();
        Theme.syncRealGlass(); // state → файл гипр-правил blur согласованы в т.ч. после смены состояния не через Prefs
        glassSettle.restart(); // стартовый reload может опередить подписку на события hypr — наложить тему ещё раз
    }
    Timer { id: glassSettle; interval: 600; onTriggered: shell.hypr() }
    // то, что живёт в конфиге hypr. Он перечитывает его сам: сохранили любой файл hypr (ссылки живые — и git pull, и смена
    // ветки), hyprctl reload — и возвращает умолчания variables.lua: рамки demonshot, монитор, ввод, анимации. Накладываем
    // своё заново. hyprctl eval configreloaded не шлёт — петли нет. Ночник и hypridle — свои процессы, reload их не трогает
    function hypr() {
        Rules.monitor();
        Rules.input();
        Rules.motion();
        Theme.apply();
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded") shell.hypr(); }
    }
    // подключили экран — его масштаб и герцы из prefs → display (Rules.store.outs)
    Connections {
        target: Quickshell
        function onScreensChanged() { Rules.monitor(true); }
    }
    Connections {
        target: Theme
        function onGreysChanged() { paint.restart(); }
    }
    // сменились тема или цвет (style, новые обои) — окна, kitty, gtk и qt. Через 300 мс: тона новых обоев приходят не сразу,
    // а gtk не стоит дёргать дважды
    Timer { id: paint; interval: 300; onTriggered: { Theme.apply(); Theme.apps(); } }
    // тона обоев (Theme.pick) — здесь, не в Theme: его грузит и лок, ему хватает готовых из glyph.json. Пусто — копия обоев не
    // загрузилась (серые дают 16 цветов): старые тона остаются. Новые обои — с первого тона
    ColorQuantizer {
        source: Theme.url(Theme.wallSrc(Theme.wall))
        depth: 4
        rescaleSize: 64
        onColorsChanged: {
            if (!colors.length) return;
            const t = Theme.pick(colors);
            if (t.join() === Theme.state.tones.join()) return;
            Theme.state.tones = t;
            Theme.state.paintAt = 0;
        }
    }
    property bool termGlass: false
    Connections {
        target: Theme.state
        function onRoundingChanged() { Theme.apply(); }
        function onGlassChanged() {
            const on = Theme.isGlass("term");
            if (on === shell.termGlass) return;
            shell.termGlass = on;
            Theme.apply();
        }
        function onGlassAlphaChanged() { if (Theme.isGlass("term")) Theme.apply(); }
        function onNotifyCapsLockChanged() { if (Theme.state.notifyCapsLock) Sys.refreshKeyboard(); }
        function onNotifyNumLockChanged() { if (Theme.state.notifyNumLock) Sys.refreshKeyboard(); }
    }
    // режим ultra включает/снимает blur и тени поверх настроек — окна перекрасить (герцы и движение ставит сам Rules.setMode).
    // Игровой — то же и ещё анимации
    Connections {
        target: Rules.store
        function onUltraChanged() { Theme.apply(); }
        function onGameChanged() { Rules.motion(); Theme.apply(); }
    }

    // тап Super — лаунчер на отпускании; любой Super+<key> по пути шлёт interrupt, и лаунчер не открывается
    property bool interrupted: false
    Shortcut {
        name: "launcher"
        description: "launcher (tap Super)"
        onReleased: {
            if (!shell.interrupted) launcher.toggle();
            shell.interrupted = false;
        }
    }
    Shortcut { name: "launcherArm"; description: "Super pressed — reset interrupt"; onPressed: shell.interrupted = false }
    Shortcut { name: "launcherInterrupt"; description: "Super+<key> — don't open the launcher"; onPressed: shell.interrupted = true }
    // Super+Space — лаунчер (рис вешал сюда deck)
    Shortcut { name: "apps"; description: "launcher (Super+Space)"; onPressed: launcher.toggle() }
    // тап Super — deck: тот же interrupt, что у лаунчера, иначе deck открывался бы после любого Super+<key>
    Shortcut {
        name: "deck"
        description: "deck: dashboard (tap Super)"
        onReleased: {
            if (!shell.interrupted) deck.toggle();
            shell.interrupted = false;
        }
    }
    // Super+Space (алтарь у demonshot) — deck, дашборд снизу: лаунчер и так на тапе Super
    Shortcut { name: "altar"; description: "deck: bottom dashboard"; onPressed: deck.toggle() }
    Shortcut { name: "quick"; description: "quick settings"; onPressed: quick.toggle() }
    Shortcut { name: "ward"; description: "quick settings"; onPressed: quick.toggle() } // Super+N у demonshot — те же тумблеры
    Shortcut { name: "settings"; description: "settings"; onPressed: prefs.toggle() }
    Shortcut { name: "keyboardLocks"; description: "refresh Caps Lock and Num Lock"; onReleased: if (Theme.state.notifyCapsLock || Theme.state.notifyNumLock) Sys.refreshKeyboard() }
    Shortcut { name: "power"; description: "power menu"; onPressed: power.visible ? power.close() : power.open() }
    Shortcut { name: "shot"; description: "screenshot"; onPressed: shot.open() }
    Shortcut { name: "happ"; description: "vpn: happ"; onPressed: happ.toggle() }
    Shortcut { name: "clip"; description: "clipboard"; onPressed: clip.toggle() }
    Shortcut { name: "note"; description: "quick note"; onPressed: note.toggle() }
    Shortcut { name: "charms"; description: "emoji, kaomoji, symbols"; onPressed: charms.toggle() }
    Shortcut { name: "wall"; description: "wallpapers"; onPressed: walls.toggle() }
    Shortcut { name: "overview"; description: "workspace overview (Super+Tab)"; onPressed: overview.toggle() }
    Shortcut { name: "game"; description: "game mode"; onPressed: Rules.store.game = !Rules.store.game }

    component Shortcut: GlobalShortcut { appid: "shell" }
}
