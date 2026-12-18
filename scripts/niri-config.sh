#!/usr/bin/env bash
# niri-config.sh
# Enlaza ~/.config/niri/config.kdl al paquete niri/ de dotmesh. Idempotente.
# No-op fuera de Linux y en WSL. No instala niri: eso está en docs/INSTALL.md.
#
# niri escribe su configuración por defecto la primera vez que arranca. Si ya
# existe un config.kdl que no es el enlace de dotmesh, se mueve a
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

if [ -e "$TARGET" ] && [ ! -L "$TARGET" ]; then
    BACKUP_DIR="$HOME/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_DIR"
    mv "$TARGET" "$BACKUP_DIR/niri-config.kdl"
    echo "  ok  config.kdl anterior movido a $BACKUP_DIR"
fi

mkdir -p "$HOME/.config/niri"
stow --no-folding -d "$DOTMESH" -t "$HOME" niri
echo "  ok  ~/.config/niri/config.kdl enlazado a dotmesh"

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
