#!/usr/bin/env bash
# Historial de CPU para waybar: ocho muestras como barras ▁…█ y el porcentaje
# actual. waybar no trae un módulo con historial, así que este guion lee
# /proc/stat cada dos segundos y emite una línea JSON por muestra.
set -e

bars=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
hist=(0 0 0 0 0 0 0 0)

sample() {
    local _ u n s i w q sq st
    read -r _ u n s i w q sq st _ < /proc/stat
    total=$((u + n + s + i + w + q + sq + st))
    idle=$((i + w))
}

sample
prev_total=$total
prev_idle=$idle

while sleep 2; do
    sample
    dt=$((total - prev_total))
    di=$((idle - prev_idle))
    prev_total=$total
    prev_idle=$idle
    pct=0
    if [ "$dt" -gt 0 ]; then
        pct=$(((100 * (dt - di) + dt / 2) / dt))
    fi
    hist=("${hist[@]:1}" "$pct")
    line=""
    for h in "${hist[@]}"; do
        line+="${bars[$((h * 7 / 100))]}"
    done
    printf '{"text":"%s %2d%%","tooltip":"CPU al %d %%"}\n' "$line" "$pct" "$pct"
done
