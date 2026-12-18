#!/usr/bin/env bash
# macos-omniwm.sh
# Reasigna los atajos de OmniWM (gestor de ventanas de macOS) a la gramática del
# layout del Voyager (repo keymesh). Idempotente. No-op fuera de macOS.
#
# Solo toca el campo `binding` de los atajos listados abajo y las opciones de
# OPTS (clave = valor del bloque focus). El resto de
# ~/.config/omniwm/settings.luau (reglas de apps, IDs de pantallas y escritorios)
# es de cada máquina y la propia app lo reescribe, por eso no se versiona entero.
#
# Gramática:
#   Ctrl+Opt+Cmd (WM)  -> gestor de ventanas. Es la tecla WM del Voyager en macOS.
#   + Shift            -> la misma acción moviendo en vez de enfocar.
#   Ctrl+Opt (sin Cmd) -> reservado a Rex (paneles y pestañas).
#   Opt solo           -> componer caracteres (| @ # en el layout español) y
#                         saltar palabra; OmniWM trae ahí sus atajos por defecto.
#
# WM no es Hyper (⌃⌥⇧⌘) porque Hyper ya incluye Shift: «WM+Shift+flecha» y
# «WM+flecha» llegarían iguales.
#
# OmniWM rechaza el fichero entero si encuentra un id de atajo que no conoce. El
# script nunca añade ids: falla sin escribir si alguno de la tabla no existe.

set -e

SETTINGS="${OMNIWM_SETTINGS:-$HOME/.config/omniwm/settings.luau}"

if [ "$(uname -s)" != "Darwin" ] && [ -z "${OMNIWM_SETTINGS:-}" ]; then
    echo "  ok  macos-omniwm solo aplica en macOS; no-op aquí"
    exit 0
fi

if [ ! -f "$SETTINGS" ]; then
    echo "  --  no existe $SETTINGS: abre OmniWM una vez para que lo cree"
    exit 0
fi

W="Control+Option+Command"
WS="Control+Option+Shift+Command"

# id|binding
MAP=(
    # Foco y movimiento con flechas: WM / WM+Shift. La mano derecha del Voyager
    # tiene las flechas en Nav.
    "focus.left|$W+Left Arrow"
    "focus.down|$W+Down Arrow"
    "focus.up|$W+Up Arrow"
    "focus.right|$W+Right Arrow"
    "move.left|$WS+Left Arrow"
    "move.down|$WS+Down Arrow"
    "move.up|$WS+Up Arrow"
    "move.right|$WS+Right Arrow"
    "focusPrevious|$W+Tab"
    "workspaceBackAndForth|$WS+Tab"

    # Escritorios. Escr←/Escr→ del Voyager mandan WM+PgUp/PgDn y Vista, WM+O.
    "switchWorkspace.previous|$W+Page Up"
    "switchWorkspace.next|$W+Page Down"
    "toggleOverview|$W+O"
    "switchWorkspace.0|$W+1"
    "moveToWorkspace.0|$WS+1"
    "switchWorkspace.1|$W+2"
    "moveToWorkspace.1|$WS+2"
    "switchWorkspace.2|$W+3"
    "moveToWorkspace.2|$WS+3"
    "switchWorkspace.3|$W+4"
    "moveToWorkspace.3|$WS+4"
    "switchWorkspace.4|$W+5"
    "moveToWorkspace.4|$WS+5"
    "switchWorkspace.5|$W+6"
    "moveToWorkspace.5|$WS+6"
    "switchWorkspace.6|$W+7"
    "moveToWorkspace.6|$WS+7"
    "switchWorkspace.7|$W+8"
    "moveToWorkspace.7|$WS+8"
    "switchWorkspace.8|$W+9"
    "moveToWorkspace.8|$WS+9"

    # Columnas y tamaños: salen de Opción.
    "toggleFullscreen|$W+Return"
    "toggleColumnTabbed|$W+T"
    "focusColumnFirst|$W+Home"
    "focusColumnLast|$W+End"
    "cycleSizeForward|$W+Period"
    "cycleSizeBackward|$W+Comma"
    "resizeContainerPrimarySpan.shrink|$W+Minus"
    "resizeContainerPrimarySpan.grow|$W+Equal"
    "resizeWindowSecondarySpan.shrink|$WS+Minus"
    "resizeWindowSecondarySpan.grow|$WS+Equal"
    "toggleContainerFullPrimarySpan|$WS+F"
    "balanceSizes|$WS+B"
    "raiseAllFloatingWindows|$WS+R"
    "toggleWorkspaceLayout|$WS+L"
    "undo|$W+Z"
    "redo|$WS+Z"

    # Salen de Ctrl+Opt+letra, que es de Rex.
    "expandContainerToAvailablePrimarySpan|$W+F"
    "resetWindowSecondarySpan|$W+R"
    "openCommandPalette|$W+Space"
    "openMenuAnywhere|$W+M"

    # Flotantes, scratchpad y terminal flotante. La tecla ` del Quake por
    # defecto no existe en el Voyager; Esc sí, en la esquina de la capa base.
    "toggleQuakeTerminal|$W+Escape"
    "toggleFocusedWindowFloating|$W+V"
    "toggleFloatingFocus|$WS+V"
    "toggleScratchpad.1|$W+S"
    "assignFocusedWindowToScratchpad.1|$WS+S"
    "toggleScratchpad.2|$W+D"
    "assignFocusedWindowToScratchpad.2|$WS+D"
    "toggleScratchpad.3|$W+G"
    "assignFocusedWindowToScratchpad.3|$WS+G"
)

# clave|valor dentro de `focus = { ... }`. Con las dos a true, WM+flecha en la
# ventana del borde salta al monitor de al lado (y con Shift lleva la ventana),
# igual que focus-column-or-monitor de niri en Ubuntu.
OPTS=(
    "crossesMonitorAtEdge|true"
    "moveCrossesMonitorAtEdge|true"
)

TMP="$(mktemp "${TMPDIR:-/tmp}/omniwm-settings.XXXXXX")"
trap 'rm -f "$TMP"' EXIT
cp "$SETTINGS" "$TMP"

missing=0
for entry in "${MAP[@]}"; do
    id="${entry%%|*}"
    binding="${entry#*|}"
    n=$(ID="$id" B="$binding" perl -0 -i -pe '
        $c += s/binding = "[^"]*"(,\s*id = "\Q$ENV{ID}\E",)/binding = "$ENV{B}"$1/g;
        END { print STDERR $c + 0 }
    ' "$TMP" 2>&1 >/dev/null)
    if [ "$n" != "1" ]; then
        echo "  !!  atajo $id: $n coincidencias (se esperaba 1)"
        missing=1
    fi
done

for entry in "${OPTS[@]}"; do
    key="${entry%%|*}"
    val="${entry#*|}"
    n=$(K="$key" V="$val" perl -0 -i -pe '
        s{(\n    focus = \{.*?\n    \},)}{ my $b = $1; $c += ($b =~ s/(\n        \Q$ENV{K}\E = )[^,]*,/$1$ENV{V},/g); $b }se;
        END { print STDERR $c + 0 }
    ' "$TMP" 2>&1 >/dev/null)
    if [ "$n" != "1" ]; then
        echo "  !!  opción focus.$key: $n coincidencias (se esperaba 1)"
        missing=1
    fi
done

if [ "$missing" = "1" ]; then
    echo "  !!  no se escribe nada: la tabla no cuadra con esta versión de OmniWM"
    exit 1
fi

dups=$(grep -o 'binding = "[^"]*"' "$TMP" | grep -v -e '"Unassigned"' -e '"Default"' | sort | uniq -d)
if [ -n "$dups" ]; then
    echo "  !!  combinaciones repetidas tras el cambio; no se escribe nada:"
    echo "$dups" | sed 's/^/      /'
    exit 1
fi

if cmp -s "$TMP" "$SETTINGS"; then
    echo "  ok  atajos de OmniWM ya al día"
else
    BACKUP_DIR="$HOME/dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_DIR"
    cp -p "$SETTINGS" "$BACKUP_DIR/omniwm-settings.luau"
    # Se escribe sobre el mismo inodo: OmniWM vigila el fichero y recarga en
    # caliente, y así conserva sus permisos.
    cat "$TMP" > "$SETTINGS"
    echo "  ok  ${#MAP[@]} atajos y ${#OPTS[@]} opciones de OmniWM aplicados (copia en $BACKUP_DIR)"
fi

# Lo que quede en Opción sola sigue pisando caracteres del layout español.
left=$(grep -o 'binding = "Option+[^"]*"' "$SETTINGS" || true)
if [ -n "$left" ]; then
    echo "  !!  atajos de OmniWM que siguen en Opción:"
    echo "$left" | sed 's/^/      /'
fi

echo "  ->  comprueba en OmniWM que ha cargado la configuración: si no reconoce"
echo "      algo, rechaza el fichero entero y sigue con la anterior"
