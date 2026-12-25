#!/usr/bin/env bash
# Bloqueo al suspender. Por falta de uso no se bloquea ni se apaga nada: solo si
# se piden los tiempos, en segundos, con BLOQUEO (bloquear) y APAGADO (apagar las
# pantallas). Super+L y el menú de sesión funcionan siempre.
#
# Dependencia: apt install swayidle

command -v swayidle >/dev/null || exit 0
pgrep -x -u "$(id -u)" swayidle >/dev/null && exit 0

bloqueo="$HOME/.config/niri/bloqueo.sh"

# bloqueo.sh va en segundo plano para que swayidle siga contando mientras la
# pantalla está bloqueada. Con -w, la suspensión espera a que se haya bloqueado.
tiempos=()
[ -n "${BLOQUEO:-}" ] && tiempos+=(timeout "$BLOQUEO" "'$bloqueo' &")
[ -n "${APAGADO:-}" ] && tiempos+=(timeout "$APAGADO" 'niri msg action power-off-monitors'
    resume 'niri msg action power-on-monitors')

exec swayidle -w "${tiempos[@]}" \
    lock "'$bloqueo' &" \
    before-sleep "'$bloqueo' & sleep 1"
