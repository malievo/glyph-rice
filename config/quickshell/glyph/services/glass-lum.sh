#!/bin/sh
# Средняя яркость (0..255) области экрана для авто-контраста glass-панелей.
# Аргументы: x y w h (глобальные координаты раскладки). Печатает при изменении.
x=$1; y=$2; w=$3; h=$4
prev=""
while :; do
  v=$(grim -g "$x,$y ${w}x${h}" -t ppm - 2>/dev/null | python3 -c '
import sys
d = sys.stdin.buffer.read()
parts = d.split(b"\n", 3)
try:
    _, size, mx, px = parts
    W, H = map(int, size.split())
except Exception:
    print(-1); raise SystemExit
n = len(px) // 3
step = max(1, n // 4096)
s = c = 0
for j in range(0, n, step):
    k = j * 3
    if k + 2 < len(px):
        s += px[k] * 299 + px[k+1] * 587 + px[k+2] * 114
        c += 1
print(int(s / (c * 1000)) if c else -1)
')
  if [ -n "$v" ] && [ "$v" -ge 0 ]; then
    if [ -z "$prev" ] || [ $((v - prev)) -ge 5 ] || [ $((prev - v)) -ge 5 ]; then
      echo "$v"; prev="$v"
    fi
  fi
  sleep 0.4
done
