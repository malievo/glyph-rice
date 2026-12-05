#!/bin/sh
# Фоновая яркость области элемента (0..255) для авто-контраста glass.
# $1 — namespace слоя (glyph-quick/…), $2 — отступ внутрь, px.
# Геометрию берём у компоновщика (hyprctl layers) — не из QML-биндингов: они бывают не готовы.
# Печатает p25 блочных средних 8x8 при изменении ≥6.
ns=$1; m=${2:-0}
prev=""; zone=""
while :; do
  zone=$(hyprctl layers -j 2>/dev/null | python3 -c 'import json,sys
ns=sys.argv[1]; m=int(sys.argv[2])
try: d=json.load(sys.stdin)
except Exception: sys.exit()
for md in d.values():
    for arr in md.get("levels",{}).values():
        for s in arr:
            if s.get("namespace")==ns:
                x,y,w,h=s["x"],s["y"],s["w"],s["h"]
                print(x+m, y+m, max(1,w-2*m), max(1,h-2*m)); raise SystemExit' "$ns" "$m")
  [ -z "$zone" ] && { sleep 0.3; prev=""; continue; }
  v=$(grim -g "$(echo "$zone" | awk '{print $1","$2" "$3"x"$4}')" -t ppm - 2>/dev/null | python3 -c '
import sys
d = sys.stdin.buffer.read()
try:
    _, size, mx, px = d.split(b"\n", 3)
    W, H = map(int, size.split())
except Exception:
    print(-1); raise SystemExit
GX, GY = 8, 8
cellw, cellh = max(1, W // GX), max(1, H // GY)
blocks = []
for cy in range(GY):
    for cx in range(GX):
        x0, y0 = cx * cellw, cy * cellh
        step = max(1, min(cellw, cellh) // 8)
        s = c = 0
        for yy in range(y0, min(y0 + cellh, H), step):
            row = yy * W
            for xx in range(x0, min(x0 + cellw, W), step):
                k = (row + xx) * 3
                if k + 2 < len(px):
                    s += px[k] * 299 + px[k+1] * 587 + px[k+2] * 114
                    c += 1
        if c: blocks.append(s / (c * 1000))
blocks.sort(); n = len(blocks)
print(int(blocks[max(0, n // 4 - 1)]) if n else -1)
')
  if [ -n "$v" ] && [ "$v" -ge 0 ]; then
    if [ -z "$prev" ] || [ $((v - prev)) -ge 6 ] || [ $((prev - v)) -ge 6 ]; then
      echo "$v"; prev="$v"
    fi
  fi
  sleep 0.4
done
