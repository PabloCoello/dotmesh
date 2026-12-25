#!/usr/bin/env bash
# niri-config.sh
# Enlaza el paquete niri/ de dotmesh: la configuración de niri y el tema de
# su escritorio (waybar, mako, fuzzel, gtklock, swaylock, fondos y la fuente Figtree).
# Idempotente. No-op fuera de Linux y en WSL.
# No instala niri ni sus piezas: eso está en docs/INSTALL.md.
#
# niri escribe su configuración por defecto la primera vez que arranca. Si ya
# existe alguno de estos ficheros y no es el enlace de dotmesh, se mueve a
# ~/dotfiles-backup/<fecha>/ antes de enlazar, para que stow no choque con él.

set -e

DOTMESH="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="$HOME/.config/niri/config.kdl"

if [ "$(uname -s)" != "Linux" ]; then
    echo "  ok  niri-config solo aplica en Linux; no-op aquí"
    exit 0
fi
if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then
    echo "  ok  niri-config no aplica en WSL; no-op aquí"
    exit 0
fi
if ! command -v stow >/dev/null; then
    echo "  !!  falta stow: sudo apt install stow"
    exit 1
fi

BACKUP_DIR="$HOME/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
cd "$DOTMESH/niri"
find . -type f -not -path './scripts/*' -not -name .stow-local-ignore | sed 's|^\./||' | while read -r rel; do
    dest="$HOME/$rel"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        mv "$dest" "$BACKUP_DIR/$rel"
        echo "  ok  $rel anterior movido a $BACKUP_DIR"
    fi
done
cd "$DOTMESH"

stow --no-folding -d "$DOTMESH" -t "$HOME" niri
echo "  ok  niri, waybar, mako, fuzzel, gtklock y swaylock enlazados a dotmesh"

if command -v fc-cache >/dev/null; then
    fc-cache "$HOME/.local/share/fonts" || echo "  --  fc-cache ha fallado: Figtree puede no verse hasta la próxima sesión"
fi

if command -v niri >/dev/null; then
    if niri validate -c "$TARGET"; then
        echo "  ok  niri validate: configuración válida"
    else
        echo "  !!  niri validate rechaza la configuración: revisa el error de arriba"
        exit 1
    fi
else
    echo "  --  niri no está instalado: la configuración queda enlazada y sin validar"
fi
