#!/usr/bin/env bash
# Bloquea la sesión con gtklock (hora y fecha sobre el fondo Deriva). Si no está
# instalado o falla, bloquea con swaylock. Con niri, si el programa de bloqueo
# cae, la pantalla sigue bloqueada y el siguiente toma el relevo.
#
# El gtklock de Ubuntu 24.04 (2.1) no sirve: usa un protocolo que niri no admite.
# La versión 4 se compila (docs/INSTALL.md).

# Ya bloqueado: el aviso de inactividad puede llegar después de Super+L.
pgrep -x -u "$(id -u)" 'gtklock|swaylock' >/dev/null && exit 0

aspecto="${XDG_CONFIG_HOME:-$HOME/.config}/gtklock"

if command -v gtklock >/dev/null && [ -r /etc/pam.d/gtklock ] && gtklock --version | grep -q 'v[4-9]\.' && [ -r "$aspecto/pantalla.ui" ]; then
    gtklock --style "$aspecto/style.css" --layout "$aspecto/pantalla.ui" \
        --time-format '%H:%M' --date-format '%A, %-d de %B' --follow-focus && exit 0
fi
exec swaylock
