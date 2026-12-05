#!/bin/sh
# per-element auto-contrast: brightness of the WINDOWS behind each panel footprint.
# samples window pixels that are NOT covered by any layer-shell surface, so the panel's
# own tint never feeds back (no flicker). geometry decides which element darkens.
OUT="${XDG_STATE_HOME:-$HOME/.local/state}/rice/glass-boost.json"
mkdir -p "$(dirname "$OUT")"
PARENT=$PPID
while true; do
	kill -0 "$PARENT" 2>/dev/null || exit 0
	python3 - <<'PY' >"$OUT.tmp" 2>/dev/null
import json, subprocess, io
from PIL import Image

def j(*cmd):
    try: return json.loads(subprocess.check_output(list(cmd), text=True))
    except Exception: return {}

layers = j("hyprctl", "layers", "-j")
clients = j("hyprctl", "clients", "-j")
mons = j("hyprctl", "monitors", "-j")
if isinstance(mons, dict): mons = list(mons.values())

lrects = []
foot = {}
ELEMS = {"glyph-bar": "bar", "glyph-deck": "deck"}
MASK_NS = {"glyph-bar", "glyph-deck", "glyph-deck-hot"}
src = layers.values() if isinstance(layers, dict) else layers
for m in src:
    for lvl, lst in (m.get("levels", {}) if isinstance(m, dict) else {}).items():
        for l in lst:
            ns = l.get("namespace")
            # маскируем только реальные непрозрачные поверхности над окнами;
            # quick/cal — полноэкранные прозрачные скримы, их layer-rect не годится
            if int(lvl) >= 2 and ns in MASK_NS:
                lrects.append((l["x"], l["y"], l["w"], l["h"]))
            k = ELEMS.get(ns)
            if k: foot[k] = (l["x"], l["y"], l["w"], l["h"])

mon = next((x for x in mons if x.get("focused")), mons[0] if mons else None)
if mon:
    mx, my, mw, mh = mon["x"], mon["y"], mon["width"], mon["height"]
    if "bar" not in foot:
        foot["bar"] = (mx, my, 80, mh)
    # quick/cal прижаты к краям: берём полосу панели, а не fullscreen-скрим
    qstrip = (mx + mw - 500, my, 500, mh)
    cstrip = (mx + 80, my, 450, mh)
    foot["quick"] = qstrip
    foot["panels"] = cstrip
    lrects.append(qstrip)
    lrects.append(cstrip)

active = {m.get("id"): m.get("activeWorkspace", {}).get("id") for m in mons}
full = {}
for c in clients:
    if c.get("fullscreen") and c.get("workspace", {}).get("id") == active.get(c.get("monitor")):
        full[c.get("monitor")] = c.get("address")
wins = []
for c in clients:
    if not c.get("mapped"): continue
    mon = c.get("monitor")
    if c.get("workspace", {}).get("id") != active.get(mon): continue
    if mon in full and c.get("address") != full[mon]: continue
    at, sz = c.get("at"), c.get("size")
    if not at or not sz or sz[0] <= 0 or sz[1] <= 0: continue
    wins.append((at[0], at[1], sz[0], sz[1]))

def overlap(a, b):
    ix = max(a[0], b[0]); iy = max(a[1], b[1])
    return min(a[0]+a[2], b[0]+b[2]) > ix and min(a[1]+a[3], b[1]+b[3]) > iy

def covered(px, py):
    for x, y, w, h in lrects:
        if x <= px < x+w and y <= py < y+h: return True
    return False

def lum(w):
    wx, wy, ww, wh = w
    try:
        raw = subprocess.check_output(["grim", "-g", f"{wx},{wy} {ww}x{wh}", "-t", "ppm", "-"])
        im = Image.open(io.BytesIO(raw)).convert("RGB")
    except Exception: return None
    im.thumbnail((48, 48))
    W, H = im.size
    vals = []
    for gy in range(H):
        for gx in range(W):
            px = wx + gx * ww // W
            py = wy + gy * wh // H
            if covered(px, py): continue
            r, g, b = im.getpixel((gx, gy))
            vals.append(0.2126*r + 0.7152*g + 0.0722*b)
    return sum(vals)/len(vals) if vals else None

relevant = [w for w in wins if any(overlap(f, w) for f in foot.values())]
cache = {}
for w in relevant:
    L = lum(w)
    if L is not None: cache[w] = L

boost = {}
for part, f in foot.items():
    best = max((cache[w] for w in relevant if w in cache and overlap(f, w)), default=0)
    boost[part] = round(max(0.0, min(0.40, (best - 100) / 100 * 0.40)), 3)
# чип столов живёт в зоне бара — та же яркость подложки
boost["chip"] = boost.get("bar", 0)
print(json.dumps(boost))
PY
	[ -s "$OUT.tmp" ] && mv "$OUT.tmp" "$OUT"
	sleep 0.35
done