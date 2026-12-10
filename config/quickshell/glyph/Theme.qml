pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.settings
import "schemes.js" as Schemes

// glyph: чёрный, белые точки, один красный. Палитра, шрифты, движение, состояние (тема, тишина) и вид hypr/kitty — здесь
Singleton {
    id: root

    // состояние переживает перезапуск, его же читает лок (отдельный процесс)
    readonly property alias state: st
    // цвет — откуда (лаунчер → style, настройки → STYLE), как scheme в caelestia: nothing — чёрный, белый и красный; wall —
    // из тона обоев по варианту, как dynamic в caelestia (tonal spot, fruit salad… — schemes.js); scheme — готовая палитра, тема
    // у неё своя. Палитра — { light, c: серые по ролям ниже, accent, red, ansi: 16 цветов kitty }
    readonly property var pal: make({})
    readonly property bool light: pal.light

    // светлая тема — та же раскладка, серые наоборот; красный не меняется
    readonly property var glyphDark: ["#000000", "#0E0E0E", "#1A1A1A", "#2A2A2A", "#4A4A4A", "#8C8C8C", "#F2F2F2"]
    readonly property var glyphLight: ["#E9E9E9", "#FFFFFF", "#F1F1F1", "#D9D9D9", "#B8B8B8", "#6E6E6E", "#0B0B0B"]
    readonly property var greys: pal.c
    readonly property color bg: greys[0]   // фон, обои
    readonly property color s1: greys[1]   // бар, панели
    readonly property color s2: greys[2]   // плитки, выкл.
    readonly property color s3: greys[3]   // линии, погасшие точки
    readonly property color mute: greys[4] // неактивное
    readonly property color grey: greys[5] // метки, вторичное
    readonly property color fg: greys[6]   // текст, вкл., фокус
    readonly property color ink: light ? s1 : bg // текст на белой плитке
    readonly property color accent: pal.accent // максимум одна вещь на экране, и только «живое»
    readonly property color red: pal.red       // тревога: батарея, критическое, не тот пароль
    readonly property color nothingRed: "#D71921"
    readonly property color glow: light ? Qt.rgba(0, 0, 0, 0.3) : Qt.rgba(1, 1, 1, 0.6)
    readonly property color scrim: fade(bg, light ? 0.8 : 0.74)

    readonly property string dot: "Doto"                   // цифры и короткие слова, не мельче 26px
    readonly property string ui: "Space Grotesk"
    readonly property string mono: "Space Mono"            // метки капсом
    readonly property string nf: "JetBrainsMono Nerd Font" // иконки

    // холст макета 1920×1080 → экран. ponytail: по первому экрану, на втором раскладка та же (масштаб — hypr), дом лишь тянет
    // бенто к правому краю
    readonly property real s: {
        const sc = Quickshell.screens[0];
        return sc ? Math.min(sc.width / 1920, sc.height / 1080) : 1;
    }
    // своё у экрана — в state.screens по модели монитора: это сам монитор, а не порт (тот же монитор в другом порту или через
    // док — со своим). Два одинаковых или без модели — по имени порта. Модель та же, что в hyprctl (Rules.key)
    function sid(name) {
        const m = (Quickshell.screens.find(s => s.name === name)?.model ?? "").trim();
        return m && Quickshell.screens.filter(s => (s.model ?? "").trim() === m).length === 1 ? m : name;
    }
    // по имени — старая запись (до моделей) или двойника, оставшегося одним
    function own(name) { return st.screens[sid(name)] ?? st.screens[name]; }
    // настройка экрана по имени вывода: своя, иначе общая; без литерала { wall, widgets } чтобы не подписывать все вызовы на оба ключа
    function scr(name, key) {
        const v = own(name)?.[key];
        if (v !== undefined) return v;
        if (key === "wall") return st.wall;
        if (key === "widgets") return st.widgets;
        return true;
    }
    // undefined — снять своё, экран берёт общее. Запись по имени порта копируется под модель, но остаётся: вернётся двойник —
    // экран снова ищется по порту
    function setScr(name, key, v) {
        const o = Object.assign({}, own(name)), all = Object.assign({}, st.screens);
        if (v === undefined) delete o[key];
        else o[key] = v;
        all[sid(name)] = o;
        st.screens = all;
    }

    // glide: ease-out-quart, без перелёта — как bezier glide в hypr
    readonly property var glide: [0.25, 1, 0.5, 1, 1, 1]
    readonly property int t: 350

    // обои рисуются из копии под экран (её делает пикер, magick): оригинал бывает png на 40 МБ, грузился бы секунды.
    // ponytail: копии нет (кэш стёрли, путь вписан руками) — пусто, сетка и шар, пока не открыть пикер
    readonly property string wallCache: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/glyph/walls"
    function wallSrc(p) { return p ? `${wallCache}/${p.slice(p.lastIndexOf("/") + 1)}.jpg` : ""; }
    function url(p) { return p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : ""; }

    // ---- тона обоев: до четырёх на выбор, как в android. Они в glyph.json: лок (отдельный процесс) берёт готовые и не мигает
    // красным ----
    // обои, с которых цвет: первого экрана — свои или общие (свои у всех экранов — общих не видно нигде)
    readonly property string wall: scr(Quickshell.screens[0]?.name, "wall")
    readonly property var tones: wall ? st.tones : []
    function hueName(c) {
        const h = Qt.color(c).hslHue * 360;
        return ["red", "orange", "yellow", "green", "teal", "blue", "violet", "pink", "red"][[15, 40, 65, 160, 195, 250, 290, 335, 361].findIndex(x => h < x)];
    }
    // палитра, какой она была бы при st с заменой o ({ paint, scheme, at, variant, light }): ею живёт шелл (o пустое), её же
    // показывают образцы STYLE. Тонов нет (серые обои, нет картинки) — nothing
    function make(o) {
        const k = Object.assign({ paint: st.paint, scheme: st.scheme, at: st.paintAt, variant: st.variant, light: st.light }, o);
        if (k.paint === "scheme") return Schemes.ALL.find(p => p.id === k.scheme) ?? Schemes.ALL[0];
        // 16 ANSI glyph: в светлой 0↔15 и 7↔8, чтобы белое не терялось на белом
        const base = { light: k.light, c: k.light ? glyphLight : glyphDark, accent: nothingRed, red: nothingRed,
                       ansi: k.light ? [15, 1, 2, 3, 4, 5, 6, 8, 7, 9, 10, 11, 12, 13, 14, 0].map(i => ansi[i]) : ansi };
        const src = tones[Math.min(k.at, tones.length - 1)];
        return k.paint === "wall" && src ? Schemes.dynamic(src, k.variant, base) : base;
    }
    // тема: у палитры — она сама или пара из её группы (mocha → latte, dawn → main); пары нет (nord, dracula…) — темы не
    // меняем, иначе st.light разошёлся бы с экраном и всплыл при смене источника
    function pair(l) { return st.paint !== "scheme" ? null : pal.light === l ? pal : Schemes.ALL.find(x => x.group === pal.group && x.light === l) ?? null; }
    function setLight(l) {
        const p = pair(l);
        if (st.paint === "scheme" && !p) return;
        if (p) st.scheme = p.id;
        st.light = l;
    }
    // выбор для лаунчера (style) и настроек (STYLE): блоки { head, items: [{ name, pal, fill, dot, now, run }] }; pal — палитра,
    // если выбрать, fill — круг-образец, dot — круг поменьше в нём (акцент), now — стоит сейчас. Сначала откуда цвет, под ним —
    // что у этого источника: тона обоев и варианты или палитры по группам; в конце тема
    // ленивый расчёт блоков стилей: вызывается только видимыми Launcher (style) и Prefs (STYLE), а не на старте shell/lock
    function buildStyles() {
        const set = (k, v) => () => st[k] = v, at = Math.min(st.paintAt, tones.length - 1);
        const it = (name, p, now, run, fill) => ({ name, pal: p, fill: fill ?? p.c[1], dot: p.accent, now, run });
        const own = st.paint === "wall" ? [
            { head: "tones", items: tones.map((t, i) => it(hueName(t), make({ at: i }), at === i, set("paintAt", i), t)) },
            // круг — серый mute варианта (видно, в какой цвет ушли серые), в нём акцент; amount — доля цвета, по порядку
            { head: "variant", items: tones.length ? Schemes.VARIANTS.map((v, i) => {
                const p = make({ variant: v.id });
                return Object.assign(it(v.name, p, st.variant === v.id, set("variant", v.id), p.c[4]), { amount: i / (Schemes.VARIANTS.length - 1) });
            }) : [] }
        ] : st.paint === "scheme" ? Schemes.GROUPS.map(g => ({ head: g, items: Schemes.ALL.filter(p => p.group === g).map(p =>
            Object.assign(it(p.name, p, st.scheme === p.id, () => { st.scheme = p.id; st.light = p.light; }), { extra: g })) })) : [];
        return [{ head: "source", items: [
            it("nothing", make({ paint: "" }), !st.paint || st.paint === "wall" && !tones.length, set("paint", ""), nothingRed),
            it("wallpaper", make({ paint: "wall" }), st.paint === "wall" && !!tones.length, set("paint", "wall"), tones[0]),
            it("palette", make({ paint: "scheme" }), st.paint === "scheme", set("paint", "scheme"))
        ] }].concat(own.filter(b => b.items.length), [
            { head: "theme", items: [["dark", false], ["light", true]].map(([n, l]) => it(n, make({ light: l, scheme: pair(l)?.id ?? st.scheme }),
                light === l, () => setLight(l))) }
        ]);
    }
    // как score в material you, только проще: квантайзер режет картинку на 16 равных по площади кусков и отдаёт средний цвет
    // каждого. Голосуют сочные (цветность — max − min каналов — больше 0.12; ниже побеждают большие блёклые заливки, а не цвет
    // картинки): впереди оттенок, которого больше (±15°), среди своих — самый сочный. Дальше — до трёх других, не ближе 30°
    // друг к другу. Сочных нет — тонов нет, остаётся красный. Зовёт квантайзер в shell.qml (не здесь: Theme грузит и лок)
    function pick(cols) {
        const ch = c => c.hsvSaturation * c.hsvValue, d = (a, b) => Math.abs((a.hsvHue - b.hsvHue + 1.5) % 1 - 0.5);
        const all = Array.from(cols), live = all.filter(c => ch(c) > 0.12);
        const score = c => 0.7 * live.filter(o => d(o, c) < 1 / 24).length / all.length + 0.3 * ch(c);
        const out = [];
        for (const c of live.sort((a, b) => score(b) - score(a)))
            if (out.length < 4 && out.every(o => d(o, c) >= 1 / 12)) out.push(c);
        return out.map(c => c.toString());
    }
    // яркость, относительная, как в WCAG
    function lum(c) { c = Qt.lighter(c, 1); const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b); }
    // что писать поверх цвета c: чёрное или белое, где контраст больше (порог яркости 0.18 — по WCAG)
    function on(c) { return lum(c) > 0.18 ? "#000000" : "#FFFFFF"; }

    function fade(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    // Lucent (Nothing OS 5): прозрачность отдельных элементов (bar, deck, widgets, term, quick, panels, island)
    readonly property var glassParts: ["bar", "deck", "widgets", "term", "quick", "panels", "island", "chip"]
    function isGlass(part) { return !!(st.glass && st.glass[part]); }
    function setGlass(part, on) {
        const g = Object.assign({}, st.glass || {});
        if (on) g[part] = true;
        else delete g[part];
        st.glass = g;
    }
    function setAllGlass(on) {
        const g = {};
        if (on) for (const k of glassParts) g[k] = true;
        st.glass = g;
    }
    function glassFillAlpha(alpha, frosted, part) {
        const v = alpha === undefined ? st.glassAlpha : alpha;
        const f = frosted === undefined ? (Rules.blurOn && !!wall) : frosted;
        const t = Math.max(15, Math.min(85, v)) / 100;
        // В светлой теме белая вуаль из-за sRGB-гаммы глушит обои сильнее чёрной — держим её легче
        const a = light ? Math.max(0.10, (1 - t) * 0.65) : Math.max(0.14, 1 - t);
        // авто-контраст: яркость ОКНА под панелью (сэмплер исключает все layer-поверхности,
        // поэтому тинт панели не влияет на замер — петли обратной связи нет)
        const boost = st.realGlass ? Math.max(0, Math.min(0.40, root["boost_" + (part || "")] || 0)) : 0;
        // без blur или без обоев чуть плотнее, чтобы текст читался поверх пёстрых окон
        return f ? Math.min(0.94, a + boost) : Math.min(0.95, Math.min(0.88, a + 0.24) + boost * 0.7);
    }
    function glassTileAlpha(alpha, frosted) {
        const v = alpha === undefined ? st.glassAlpha : alpha;
        const f = frosted === undefined ? (Rules.blurOn && !!wall) : frosted;
        const t = Math.max(15, Math.min(85, v)) / 100;
        const a = light ? Math.max(0.14, (0.82 - t * 0.65) * 0.68) : Math.max(0.22, 0.82 - t * 0.65);
        return f ? a : Math.min(0.92, a + 0.18);
    }
    function surf(part, frosted) { return isGlass(part) ? fade(s1, glassFillAlpha(undefined, frosted, part)) : s1; }
    function tile(part, frosted) { return isGlass(part) ? fade(s2, glassTileAlpha(undefined, frosted)) : s2; }
    function rim(part) { return isGlass(part) ? fade(fg, light ? 0.14 : 0.16) : s2; }
    // радиус угла панели, плитки, пилюли — по настройке corners (prefs → WINDOWS → panels): 0 прямые, 100 как задумано
    function corner(px) { return px * st.corners / 100; }
    // бар: толщина пилюли и зазор от края в логических px (или theme/fit). От них считают
    // Bar, Cal, Glyph, Home и макеты в Prefs
    readonly property int barThick: st.barSizeMode === "fit" ? 48
        : st.barSizeMode === "px" ? Math.max(48, Math.min(96, Math.round(st.barSizePx)))
        : 64
    readonly property int barGap: Math.max(0, Math.min(24, Math.round(st.barGapPx)))
    readonly property int barSpan: barGap + barThick // от края экрана до внутреннего края пилюли
    // часы по настройке 12/24: «09» или «9»
    function hh(d) { const h = d.getHours(); return st.clock24 ? String(h).padStart(2, "0") : String(h % 12 || 12); }
    function hex(c) { return c.toString().slice(1, 7).toUpperCase(); }

    readonly property string riceState: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/rice"
    // как в Rules: apply() на старте должен видеть glyph.json, а не умолчания
    Component.onCompleted: stateFile.waitForJob()
    Component.onDestruction: {
        if (stateSave.running) { stateSave.stop(); stateFile.writeAdapter(); }
    }
    Timer { id: stateSave; interval: 300; onTriggered: stateFile.writeAdapter() }

    FileView {
        id: stateFile
        path: root.riceState + "/glyph.json"
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        onFileChanged: reload()
        // дебаунс записи: серия нажатий/уведомлений пишется одним атомарным проходом
        onAdapterUpdated: stateSave.restart()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }

        JsonAdapter {
            id: st
            property bool light: false
            property string paint: ""     // откуда цвет: пусто — nothing, wall — обои, scheme — палитра
            property string scheme: "mocha" // какая палитра, id из schemes.js
            property int paintAt: 0       // какой из тонов обоев
            property var tones: []        // тона обоев, их пишет квантайзер; пусто — серые обои или нет картинки
            property string tonesWall: "" // для каких обоев посчитаны tones (чтобы не квантовать повторно на старте)
            property string variant: "tonalspot" // как тон обоев становится палитрой, id из schemes.js (VARIANTS)
            property bool dnd: false  // новые не показываются, критические — всегда
            property bool notifyCapsLock: true
            property bool notifyNumLock: true
            property bool notifyLayout: true
            property bool notifyPower: true
            property var notifyLowBattery: null // у старых настроек берём прежний общий флаг питания
            property bool notifyFullscreen: true
            property var mutedNoteApps: ({}) // ключ → {name, mode}; прежнее значение-строка означает off
            property var noteReminders: ({}) // имя файла заметки → срок в миллисекундах Unix
            property int unread: 0    // для лока
            // ---- то, что крутят настройки (prefs) ----
            property var widgets: ["weather", "calendar", "cpu", "player", "buds", "system"] // бенто дома по порядку, см. kinds
            property bool deskHide: true   // окно на столе — дом плавно уходит целиком (и из полей по бокам), обои остаются
            property bool clock24: true
            property var weatherPlace: null // { label, lat, lon }; null — автоматическое место
            property bool blink: true      // двоеточие часов мигает
            property string name: ""       // в приветствии; пусто — $USER
            property bool grid: true       // сетка точек на обоях
            property bool orb: true        // полутоновый шар
            // обои (пикер wall/Walls, рисует components/Wall): путь к картинке; пусто — сетка и шар. Папку пикера можно сменить здесь
            property string wall: ""
            property string wallDir: ""    // пусто — ~/Pictures/Wallpapers
            property int wallLook: 0       // 0 точки, 1 серое фото, 2 цвет, 3 цветные точки
            property int wallPitch: 10     // шаг точек, px
            property int wallBright: 85    // %, от фона до картинки
            property string gif: ""        // гифка плитки-кота (services/Gifs), путь; пусто — первая в папке
            property string gifDir: ""     // пусто — ~/Pictures/Gifs
            property int rounding: 20      // окна hypr
            property int corners: 100      // углы панелей шелла, % от своих; круги остаются кругами (Theme.corner)
            property var glass: ({})       // прозрачность Lucent по элементам: { bar, deck, widgets, term, quick, panels, island }
            property int glassAlpha: 55    // сила прозрачности Lucent, % (15..85; чем больше, тем прозрачнее)
            property bool realGlass: true  // real-glass: панели блюрят реальный кадр под собой (компоновщик); иначе запечённые обои
            property bool edges: true      // Glyph-полосы по краям (громкость/яркость, вспышки, прогресс)
            property int briSteps: 20      // яркость с клавиш: делений на шкалу, 40/20/10 — шаг 2.5/5/10 %
            property bool quickHover: true // быстрые настройки по наведению на правый край
            property bool deckHover: true  // deck — панель снизу по центру, вылезает по наведению на край
            property var deck: ["clock", "weather", "perf", "net", "media"] // её секции по порядку, см. decks
            property var bar: ["layout", "wifi", "bluetooth", "sound", "mic", "notes", "battery", "mode", "power"] // трей бара сверху вниз, см. bars
            property bool barTitle: true   // заголовок окна столбиком в баре
            property bool barWsApps: false // на точках столов — иконки приложений этих столов (Bar.wsWins)
            property bool barWsMono: true  // при barWsApps: неактивные иконки обесцвечены и приглушены; выкл — в цвете
            property string barAt: "left" // left или top; за баром едут календарь, карточка батареи, дом, остров и вспышка Glyph
            property string barMode: "always" // always — как обычно, hidden — прячется при любом окне, smart — только когда лента заполнена
            property int barHoldMs: 300   // hidden/smart: сколько держать курсор у края, прежде чем бар выедет
            property string barReveal: "default" // edge — вся кромка, default — зоны сверху/снизу, custom — свои длины
            property int barZoneTop: 150  // логические px: зона показа сверху (вертикальный бар + scrolling)
            property int barZoneBottom: 150 // и снизу; середина остаётся ленте
            property bool barZoneSync: false // ручки зон двигаются вместе, верх = низ
            property string barSizeMode: "theme" // theme — 64 макета как задумано; fit — минимум, где контент влезает; px — толщина задана в логических px
            property int barSizePx: 64    // толщина в логических px (режим px), 48–96
            property int barGapPx: 14     // зазор от края в логических px, 0–24
            // свои у монитора, по модели (Theme.sid): { "TS2700-S6-1": { bar: false, home: false, wall: "…", widgets: […] } }; нет — общие (Theme.scr)
            property var screens: ({})
            // запись (quick/Rec, Sys.recArgs)
            property int recArea: 0        // 0 весь монитор, 1 область (slurp)
            property int recAudio: 0       // 0 без звука, 1 система, 2 микрофон, 3 оба одной дорожкой
            property int recFps: 60
            property int recQuality: 2     // medium, high, very_high, ultra
            property bool recCursor: true
            property bool vpnPortal: false // туннель снят из-за портала, вернуть в открытой сети (vpn/Vpn)
            property bool vpnKill: false   // kill switch (vpn/Vpn, есть только с /usr/local/bin/glyph-kill)
        }
    }

    // виджеты бенто: id → ширина в ячейках (сетка 3 колонки × 3 ряда по 220). Не влезло — не показывается
    readonly property var kinds: ({ weather: 1, calendar: 1, cpu: 1, ram: 1, gpu: 1, disk: 1, battery: 1, buds: 1, player: 2, system: 3, cat: 1, cava: 1 })
    // секции deck
    readonly property var decks: ["clock", "weather", "perf", "net", "media"]
    // трей бара
    readonly property var bars: ["layout", "wifi", "bluetooth", "sound", "mic", "notes", "battery", "mode", "power", "cat", "vpn"]

    // ---- вид всего, что вне шелла. Зовёт только shell.qml: на старте, при смене темы и цвета ----
    // hypr наследует demonshot: монитор, ввод, простой, ночник и движение ставит его же Rules (shell.qml), анимации — из
    // конфига hypr. Отсюда — зазоры/рамка/blur/тени из его rules.json, а свои у glyph — цвета рамок, тени, групп, фон и
    // скругление 20 (без них остались бы красные свечение и группы demonshot из hypr/variables.lua).
    // Обратно к demonshot: `rice switch` делает hyprctl reload, его applyAll перекрасит
    function hypr(lua) { Quickshell.execDetached(["hyprctl", "eval", lua]); }

    // kitty подключает этот файл после своих цветов (include в kitty.conf); demonshot пишет туда же свою палитру
    FileView { id: kitty; path: Quickshell.env("HOME") + "/.config/demonshot/kitty.conf"; preload: false; atomicWrites: true; printErrors: false }
    property string _lastKitty: ""
    property string _lastAppsKey: "\x00"

    // авто-контраст по элементам: сэмплер меряет яркость ОКОН под каждой панелью (исключая
    // layer-поверхности, чтобы тинт не влиял на замер) и пишет boost на часть. Glass.qml
    // анимирует tint через Behavior — переход плавный, без мигания и без замкнутой петли.
    property real boost_bar: 0
    property real boost_chip: 0
    property real boost_quick: 0
    property real boost_panels: 0
    property real boost_deck: 0
    FileView {
        id: boostFile
        path: root.riceState + "/glass-boost.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: try {
            const b = JSON.parse(text());
            root.boost_bar = b.bar || 0;
            root.boost_chip = b.chip || 0;
            root.boost_quick = b.quick || 0;
            root.boost_panels = b.panels || 0;
            root.boost_deck = b.deck || 0;
        } catch (e) {}
    }
    Process {
        id: glassSampler
        running: st.realGlass
        command: ["sh", Quickshell.env("HOME") + "/.config/quickshell/glyph/services/glass-sampler.sh"]
    }

    // real-glass: гипр-правила blur живут в state-файле (rules.lua подключает его при reload).
    // Запись и reload — ОДНИМ sh-процессом: setText асинхронный, и при быстрых кликах reload успевал
    // прочитать старый файл — режимы перемешивались (то blur всего стола, то всё прозрачное)
    function realGlassLua() {
        return Theme.state.realGlass
            ? '-- real-glass: настоящий blur кадра под панелями; файл пишет Theme.syncRealGlass, не править руками\n'
              + 'hl.layer_rule({ match = { namespace = "glyph-(bar|deck|launcher|cal|clip|note|vpn|charms|buds|quick|island)" }, blur = true, blur_popups = true, ignore_alpha = 0.001 })'
            : '-- real-glass выключен: панели на запечённой текстуре обоев';
    }
    function syncRealGlass() { glassSync.restart() } // дебаунс: пачка быстрых переключений — один reload с финальным состоянием
    Timer {
        id: glassSync
        interval: 150
        onTriggered: {
            // содержимое без одинарных кавычек — кладём в sh как есть, printf + reload без гонки.
            // hyprctl reload уводит курсор в угол — запоминаем позицию и возвращаем после перезагрузки конфига
            const payload = Theme.realGlassLua().split("\n").join("' '");
            const script = "pos=$(hyprctl cursorpos); "
                + "printf '%s\\n' '" + payload + "' > \"$HOME/.local/state/rice/realglass.lua\"; "
                + "hyprctl reload; sleep 0.15; "
                + "x=${pos%%,*}; y=${pos##* }; "
                + "hyprctl dispatch \"hl.dsp.cursor.move({ x = $x, y = $y })\" >/dev/null 2>&1";
            Quickshell.execDetached(["sh", "-c", script]);
        }
    }
    // 16 ANSI из концепта: пастель только терминалу. Светлая тема их переставляет (make)
    readonly property var ansi: ["#0E0E0E", "#D71921", "#9BB59A", "#D9C38A", "#8EA3C2", "#B79BC2", "#8FB8B8", "#C9C9C9",
                                 "#4A4A4A", "#F0434B", "#B5CCB4", "#E8D6A8", "#AABBD4", "#CDB6D6", "#ABCDCD", "#F2F2F2"]

    function hyprLua() {
        // игровой режим (Rules.store.game) — поверх настроек, как ultra: рамка 1, без зазоров и скругления, tearing для
        // окон с immediate (игры, hyprland/rules.lua). Вышли — свои значения вернутся, allow_tearing — false, как в general.lua
        const r = Rules.store, g = r.game;
        const c = x => `"rgb(${hex(x)})"`;
        // тень: в тёмной — еле заметное белое свечение, в светлой — мягкая чёрная
        const shadow = light ? "rgba(0000002E)" : `rgba(${hex(fg)}1A)`;
        // Lucent: слои шелла рисуют стекло сами через GlassWall (0 ms Hyprland blur); для прозрачного kitty включаем xray,
        // чтобы не переблюривать экран на каждый символ, не трогая passes/size/noise из variables.lua/user.lua
        const termGlass = isGlass("term");
        return `hl.config({ general = { gaps_in = ${g ? 0 : r.gapsIn}, gaps_out = ${g ? 0 : r.gapsOut}, border_size = ${g ? 1 : r.border}, allow_tearing = ${g}, `
            + `col = { active_border = ${c(fg)}, inactive_border = ${c(s3)} } }, `
            + `decoration = { rounding = ${g ? 0 : st.rounding}, blur = { enabled = ${Rules.blurOn}, xray = ${termGlass} or require("variables").blurXray }, `
            + `shadow = { enabled = ${Rules.shadowOn}, color = "${shadow}" } }, `
            + `group = { col = { border_active = ${c(fg)}, border_inactive = ${c(s3)}, border_locked_active = ${c(fg)}, border_locked_inactive = ${c(mute)} }, `
            + `groupbar = { font_family = "${mono}", text_color = ${c(fg)}, col = { active = ${c(s3)}, inactive = ${c(s1)}, locked_active = ${c(s3)}, locked_inactive = ${c(s1)} } } }, `
            + `misc = { background_color = ${c(bg)} } })`;
    }
    function applyHypr() { hypr(hyprLua()); }
    function applyKitty(force) {
        const termGlass = isGlass("term");
        const termAlpha = termGlass ? Math.max(0.22, Math.min(0.92, glassFillAlpha(st.glassAlpha, Rules.blurOn) + (light ? 0.14 : 0.08))).toFixed(2) : "1";
        const conf = "# glyph: written by Theme.apply(), do not edit by hand\n" + [
            ["font_family", "Space Mono"], ["window_padding_width", "26 30"], ["cursor_trail", "0"],
            ["dynamic_background_opacity", "yes"], ["background_opacity", termAlpha],
            ["foreground", fg], ["background", s1], ["cursor", fg], ["cursor_text_color", s1],
            ["selection_foreground", fg], ["selection_background", s3], ["url_color", grey],
            ["active_border_color", fg], ["inactive_border_color", s3],
            ["active_tab_foreground", ink], ["active_tab_background", fg],
            ["inactive_tab_foreground", grey], ["inactive_tab_background", s1], ["tab_bar_background", bg]
        ].concat(pal.ansi.map((c, i) => ["color" + i, c])).map(([k, v]) => `${k} ${typeof v === "string" ? v : v.toString().slice(0, 7).toUpperCase()}`).join("\n") + "\n";
        if (!force && conf === _lastKitty) return;
        _lastKitty = conf;
        kitty.setText(conf);
        Quickshell.execDetached(["pkill", "-USR1", "-x", "kitty"]);
    }
    function apply() {
        applyHypr();
        applyKitty();
    }

    // gtk и qt — только при смене цвета (shell.qml): apply() зовут и на каждый шаг кольца скругления. Шаблоны — свои term/
    // (тёмная палитра glyph): её цвета в них меняются на цвета тех же ролей в палитре (серые, красный, у qt ещё
    // зелёный/жёлтый/синий… из ansi), копии — в riceState/glyph, ссылки ~/.config/… — на копии. Менять нечего — обратно на
    // term/, как ставит rice. Настоящий файл и чужую ссылку (stow, свои dotfiles) не трогаем, как rice. Подмена в два прохода через @n@: цвет палитры
    // может совпасть с цветом glyph, что заменяется следом. gtk и qt берут цвета при следующем запуске: свой gtk.css gtk читает
    // один раз, дёрнуть тему не помогает (проверено на gtk 3 и 4).
    // ponytail: светлая тема здесь тёмная — база gtk тёмная (adw-gtk3-dark): у обоев — тот же вариант в тёмной, у палитр —
    // тёмная пара (latte → mocha), у nothing — glyph; светлой — менять ещё gtk-theme и color-scheme. btop не красим — его папка
    // ссылкой целиком в репо, копию некуда деть; понадобится — color_theme путём до копии
    function apps(force) {
        const from = glyphDark.concat(ansi.slice(1, 7));
        const p = pal.light ? pair(false) ?? make({ light: false }) : pal;
        const to = p.c.concat([p.red], p.ansi.slice(2, 7));
        const pairs = from.map((c, i) => [c, "#" + hex(Qt.lighter(to[i], 1))]).filter(([a, b]) => a !== b);
        const key = pairs.map(([a, b]) => a + b).join(";");
        if (!force && key === _lastAppsKey) return;
        _lastAppsKey = key;
        const sed = pairs.map(([a], i) => ["-e", `s/${a}/@${i}@/gI`]).concat(pairs.map(([, b], i) => ["-e", `s/@${i}@/${b}/g`])).reduce((x, y) => x.concat(y), []);
        Quickshell.execDetached(["bash", "-c", `t=$1 o=$2; shift 2
roots=()
for d in "$t" "$HOME/.config/quickshell"/*/term "$(dirname "$o")"; do
    r=$(readlink -f "$d" 2>/dev/null) && roots+=("$r")
done
ours() {
    [ -L "$1" ] || { [ ! -e "$1" ]; return; }
    local p r
    p=$(readlink -f "$1") || return 0
    for r in "\${roots[@]}"; do
        case $p in "$r"/*) return 0 ;; esac
    done
    return 1
}
for f in gtk-3.0/gtk.css gtk-4.0/gtk.css qtengine.colors; do
    l=$HOME/.config/$f
    ours "$l" || continue
    if [ $# -gt 0 ]; then mkdir -p "$(dirname "$o/$f")" && sed "$@" "$t/$f" > "$o/$f" && ln -sfn "$o/$f" "$l"; else ln -sfn "$t/$f" "$l"; fi
done`,
            "bash", Quickshell.shellPath("term"), riceState + "/glyph"].concat(sed));
    }
}
