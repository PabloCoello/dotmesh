#!/usr/bin/env bash
# Indicador de volumen, micrófono y brillo para niri. Cambia el valor y lo
# enseña en un aviso de mako con barra de progreso (la regla
# [app-name=dotmesh-osd] de mako/config le da forma de píldora abajo, al
# centro). Cada aviso sustituye al anterior, así que mantener la tecla pulsada
# no los apila.
#
# Uso: osd.sh volume up|down|mute
#      osd.sh mic mute
#      osd.sh brightness up|down
#
# No pide paquetes nuevos: el volumen va por wpctl y el brillo por logind
# (busctl), que deja cambiarlo a la sesión activa sin permisos de root. Si
# brightnessctl está instalado, se usa en su lugar.

set -e

STEP_VOLUME=5      # puntos porcentuales por pulsación
STEP_BRIGHTNESS=5
ID_FILE="${XDG_RUNTIME_DIR:-/tmp}/dotmesh-osd.id"

# Glifos de JetBrainsMono Nerd Font (Material Design Icons).
ICON_VOL_LOW=$'\U000f057f'
ICON_VOL_MID=$'\U000f0580'
ICON_VOL_HIGH=$'\U000f057e'
ICON_VOL_MUTE=$'\U000f075f'
ICON_MIC=$'\U000f036c'
ICON_MIC_OFF=$'\U000f036d'
ICON_BRIGHTNESS=$'\U000f00df'

# show TEXTO VALOR: enseña el aviso y guarda su id para sustituirlo después.
show() {
    command -v notify-send >/dev/null || return 0
    local id=0
    [ -r "$ID_FILE" ] && read -r id < "$ID_FILE" || true
    case "$id" in '' | *[!0-9]*) id=0 ;; esac
    notify-send -a dotmesh-osd -e -t 1500 -p -r "$id" \
        -h "int:value:$2" "$1" > "$ID_FILE" || true
}

# Deja en $percent y $muted el estado de un nodo de PipeWire.
read_node() {
    local out
    out="$(wpctl get-volume "$1")"
    # wpctl escribe «Volume: 0.40»: sin el punto, son centésimas. Se evita awk
    # porque con el locale español lee la coma como separador decimal.
    local v="${out#Volume: }"
    v="${v%% *}"
    percent=$((10#${v/./}))
    muted=no
    case "$out" in *MUTED*) muted=yes ;; esac
}

volume() {
    local sink=@DEFAULT_AUDIO_SINK@ icon
    case "$1" in
        up)   wpctl set-mute "$sink" 0
              wpctl set-volume -l 1.0 "$sink" "${STEP_VOLUME}%+" ;;
        down) wpctl set-volume "$sink" "${STEP_VOLUME}%-" ;;
        mute) wpctl set-mute "$sink" toggle ;;
        *)    usage ;;
    esac
    read_node "$sink"
    if [ "$muted" = yes ]; then
        show "$ICON_VOL_MUTE  Silencio" 0
        return
    fi
    if [ "$percent" -lt 34 ]; then icon=$ICON_VOL_LOW
    elif [ "$percent" -lt 67 ]; then icon=$ICON_VOL_MID
    else icon=$ICON_VOL_HIGH
    fi
    show "$icon  Volumen  $percent %" "$percent"
}

mic() {
    local source=@DEFAULT_AUDIO_SOURCE@
    [ "$1" = mute ] || usage
    wpctl set-mute "$source" toggle
    read_node "$source"
    if [ "$muted" = yes ]; then
        show "$ICON_MIC_OFF  Micrófono apagado" 0
    else
        show "$ICON_MIC  Micrófono  $percent %" "$percent"
    fi
}

brightness() {
    local dev="" d max cur step new percent
    for d in /sys/class/backlight/*; do
        [ -e "$d/brightness" ] && { dev="$d"; break; }
    done
    if [ -z "$dev" ]; then
        show "$ICON_BRIGHTNESS  Sin pantalla regulable" 0
        return
    fi
    read -r max < "$dev/max_brightness"
    read -r cur < "$dev/brightness"
    step=$((max * STEP_BRIGHTNESS / 100))
    [ "$step" -gt 0 ] || step=1
    case "$1" in
        up)   new=$((cur + step)) ;;
        down) new=$((cur - step)) ;;
        *)    usage ;;
    esac
    # El suelo es un paso, no cero: a cero el panel del portátil se apaga.
    [ "$new" -le "$max" ] || new=$max
    [ "$new" -ge "$step" ] || new=$step
    if command -v brightnessctl >/dev/null; then
        brightnessctl -q -d "$(basename "$dev")" set "$new"
    else
        busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto \
            org.freedesktop.login1.Session SetBrightness ssu \
            backlight "$(basename "$dev")" "$new" >/dev/null
    fi
    percent=$(((new * 100 + max / 2) / max))
    show "$ICON_BRIGHTNESS  Brillo  $percent %" "$percent"
}

usage() {
    echo "uso: osd.sh volume up|down|mute | mic mute | brightness up|down" >&2
    exit 2
}

case "${1:-}" in
    volume)     volume "${2:-}" ;;
    mic)        mic "${2:-}" ;;
    brightness) brightness "${2:-}" ;;
    *)          usage ;;
esac
