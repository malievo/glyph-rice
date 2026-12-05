#!/bin/sh
# Фоновая яркость области (0..255) для авто-контраста glass-элемента.
# Аргументы: x y w h (глобальные координаты). Печатает "p25 mean" при изменении:
# p25 — 25-й перцентиль средних по блокам 8x8 (устойчив к белому контенту поверх панели).
x=$1; y=$2; w=$3; h=$4
prev=""
while :; do
  v=$(grim -g "$x,$y ${w}x${h}" -t ppm - 2>/dev/null | python3 -c '
import sys
d = sys.stdin.buffer.read()
try:
    _, size, mx, px = d.split(b"\n", 3)
    W, H = map(int, size.split())
except Exception:
    print("-1 -1"); raise SystemExit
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
blocks.sort()
n = len(blocks)
p25 = int(blocks[max(0, n // 4 - 1)]) if n else -1
mean = int(sum(blocks) / n) if n else -1
print(p25, mean)
')
  if [ -n "$v" ] && [ "${v%% *}" -ge 0 ]; then
    if [ -z "$prev" ] || [ "$v" != "$prev" ]; then
      pm=${v%% *}; pp=${prev%% *}
      if [ -z "$prev" ] || [ $((pm - pp)) -ge 6 ] || [ $((pp - pm)) -ge 6 ]; then
        echo "$v"; prev="$v"
      fi
    fi
  fi
  sleep 0.4
done
