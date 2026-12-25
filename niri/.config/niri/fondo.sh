#!/usr/bin/env bash
# Pinta el fondo de cada pantalla con swaybg: Deriva en las verticales (el LG)
# y Reflejo en las demás, también en las que se conecten después. Si existe
# ~/.local/share/backgrounds/fondo.png (una imagen propia de la máquina, fuera
# del repositorio), manda en todas. Volver a ejecutarlo sustituye el fondo.
set -e

command -v swaybg >/dev/null || exit 0
dir="$HOME/.local/share/backgrounds"

if [ -e "$dir/fondo.png" ]; then
    args=(-o '*' -m fill -i "$dir/fondo.png")
else
    args=(-o '*' -m fill -i "$dir/reflejo-h.jpg")
    if command -v jq >/dev/null; then
        while read -r salida; do
            [ -n "$salida" ] && args+=(-o "$salida" -m fill -i "$dir/deriva-v.jpg")
        done < <(niri msg --json outputs |
            jq -r '.[] | select(.logical != null and .logical.height > .logical.width) | .name')
    fi
fi

pkill -x -u "$(id -u)" swaybg || true
exec swaybg "${args[@]}"
