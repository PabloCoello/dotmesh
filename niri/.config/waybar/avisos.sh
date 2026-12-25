#!/usr/bin/env bash
# Campana de la barra: enseña si mako está en «no molestar» y lo cambia.
#
# Uso: avisos.sh          emite el estado en JSON para waybar
#      avisos.sh toggle   activa o desactiva «no molestar» y avisa a waybar
set -e

activo() { makoctl mode 2>/dev/null | grep -qx do-not-disturb; }

if [ "${1:-}" = toggle ]; then
    if activo; then makoctl mode -r do-not-disturb >/dev/null
    else makoctl mode -a do-not-disturb >/dev/null
    fi
    pkill -RTMIN+8 -x waybar || true
    exit 0
fi

if activo; then
    printf '{"text":"󰂛","class":"silencio","tooltip":"No molestar activado"}\n'
else
    printf '{"text":"󰂚","class":"","tooltip":"Avisos activados"}\n'
fi
