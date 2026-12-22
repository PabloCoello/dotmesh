#!/usr/bin/env bash
# Bloqueo por inactividad: bloquea a los 10 minutos, apaga las pantallas a los
# 15 y bloquea antes de suspender. No suspende el equipo: los procesos largos
# siguen. Un vídeo en reproducción o el botón «Mantener activo» del centro de
# control lo detienen.
#
# Dependencia: apt install swayidle
# Los tiempos se cambian con BLOQUEO y APAGADO, en segundos.

command -v swayidle >/dev/null || exit 0
pgrep -x -u "$(id -u)" swayidle >/dev/null && exit 0

bloqueo="$HOME/.config/niri/bloqueo.sh"

# bloqueo.sh va en segundo plano para que swayidle siga contando mientras la
# pantalla está bloqueada. Con -w, la suspensión espera a que se haya bloqueado.
exec swayidle -w \
    timeout "${BLOQUEO:-600}" "'$bloqueo' &" \
    timeout "${APAGADO:-900}" 'niri msg action power-off-monitors' \
    resume 'niri msg action power-on-monitors' \
    lock "'$bloqueo' &" \
    before-sleep "'$bloqueo' & sleep 1"
