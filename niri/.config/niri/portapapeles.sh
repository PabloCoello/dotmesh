#!/usr/bin/env bash
# Historial del portapapeles con cliphist y fuzzel (Super+C).
#
# Uso: portapapeles.sh            elige una entrada y la deja lista para pegar
#      portapapeles.sh vigilar    guarda lo que se copia; lo arranca niri
#      portapapeles.sh guardar    lo llama wl-paste con cada copia
#
# El historial vive en memoria (XDG_RUNTIME_DIR) y se vacía al iniciar cada
# sesión: con «linger» activo, ese directorio sobrevive al cierre. No guarda lo que un gestor de contraseñas marca como secreto.
#
# Dependencias: apt install cliphist wl-clipboard

export XDG_CACHE_HOME="${XDG_RUNTIME_DIR:?}/dotmesh-portapapeles"

if ! command -v cliphist >/dev/null; then
    [ -n "${1:-}" ] || notify-send "Portapapeles" "Falta una pieza: sudo apt install cliphist"
    exit 0
fi
umask 077
mkdir -p "$XDG_CACHE_HOME"

case "${1:-}" in
guardar)
    if wl-paste --list-types 2>/dev/null | grep -qx 'x-kde-passwordManagerHint'; then
        exit 0
    fi
    exec cliphist -max-items 200 store
    ;;
vigilar)
    rm -f "$XDG_CACHE_HOME/cliphist/db"
    yo="$(readlink -f "$0")"
    wl-paste --type text --watch "$yo" guardar &
    wl-paste --type image --watch "$yo" guardar &
    wait
    ;;
*)
    mapfile -t lista < <(cliphist list)
    if [ "${#lista[@]}" -eq 0 ]; then
        notify-send "Portapapeles" "Todavía no hay nada copiado"
        exit 0
    fi
    # fuzzel devuelve la posición: así no hace falta enseñar el número interno.
    n="$({ printf '%s\n' "${lista[@]}" | cut -f2- \
            | sed -E -e 's/^\[\[ binary data (.*) ([a-z]+) ([0-9]+)x([0-9]+) \]\]$/󰋩  Imagen \2, \3 × \4 (\1)/' \
                -e 's/^binary data image\/([a-z]+)$/󰋩  Imagen \1/'
        echo '󰩺  Vaciar historial'; } | fuzzel --dmenu --index --prompt '󰅌  ')" || exit 0
    case "$n" in ''|*[!0-9]*) exit 0 ;; esac
    if [ "$n" -eq "${#lista[@]}" ]; then
        cliphist wipe
    else
        printf '%s' "${lista[$n]}" | cliphist decode | wl-copy
    fi
    ;;
esac
