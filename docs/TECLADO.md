# Teclado: atajos que asume el layout del Voyager

El firmware del ZSA Voyager vive en el repo keymesh y manda la misma tecla
física en macOS, Ubuntu y Windows, aunque el atajo que envía cambie con el
sistema. Para que esas teclas hagan algo, el gestor de ventanas y el terminal de
cada sistema tienen que escuchar en los mismos atajos. Este documento recoge qué
configura dotmesh para ello y qué falta todavía.

## Reparto de modificadores

| Uso | macOS | Ubuntu | Windows |
|---|---|---|---|
| Atajos de aplicación | Cmd | Ctrl | Ctrl |
| Gestor de ventanas (tecla WM del Voyager) | Ctrl+Opt+Cmd | Super | Win |
| Paneles y pestañas del terminal | Ctrl+Opt | Ctrl+Alt | Ctrl+Alt |
| Shell y editor | Ctrl | Ctrl | Ctrl |
| Componer caracteres | Opt | AltGr | AltGr |

Añadir Shift a un atajo del gestor de ventanas hace la misma acción moviendo la
ventana en vez del foco. Por eso en macOS el modificador del gestor es Ctrl+Opt+Cmd
y no Hyper (⌃⌥⇧⌘): Hyper ya incluye Shift, y «WM+Shift+flecha» llegaría igual que
«WM+flecha».

Opción queda libre porque en el layout español de mac escribe `|`, `@` y `#`, y
porque Opt+←/→ es el salto de palabra.

## Qué configura dotmesh

| Pieza | Dónde | Cómo llega a la máquina |
|---|---|---|
| Rex (macOS y Windows) | `rex/.config/rex/init.lua` | `make stow` |
| Ghostty (Ubuntu) | `ghostty/.config/ghostty/config` | `make stow` |
| OmniWM (macOS) | `scripts/macos-omniwm.sh` | `make macos-omniwm`, incluido en `make install` |
| niri (Ubuntu) | fragmento de este documento | a mano, cuando Ubuntu pase a niri |

### Rex y Ghostty

Los dos usan los chords `ctrl+alt` de la capa Meta del Voyager: h/j/k/l y las
flechas para el foco de panel, `z` para ampliar, `d` y `shift+d` para dividir,
`x` para cerrar, y `c`, `n`, `p` para las pestañas. Rex añade el prefijo `ctrl+b`
y el cambio de sesión (`w`, `g`), que Ghostty no tiene.

En Ghostty, Ctrl+C copia si hay texto seleccionado y, si no, llega al programa
como interrupción (`performable:ctrl+c=copy_to_clipboard`).

Para validar los cambios sin aplicarlos:

```bash
REX_CONFIG=rex/.config/rex/init.lua rex config check
ghostty +validate-config --config-file=ghostty/.config/ghostty/config
```

`rex config check` necesita el socket del servidor de Rex, así que dentro del
sandbox de Bash falla.

### OmniWM

OmniWM guarda sus atajos en `~/.config/omniwm/settings.luau`, junto con las
reglas de aplicaciones y los identificadores de pantallas y escritorios de cada
máquina, y la propia aplicación reescribe el fichero. Por eso dotmesh no lo
versiona entero: `make macos-omniwm` reescribe solo el campo `binding` de los
atajos que lista y dos opciones del bloque `focus`, deja una copia del fichero anterior en `~/dotfiles-backup/` y
no hace nada si ya está al día.

| Acción | Atajo |
|---|---|
| Foco entre ventanas y pantallas | Ctrl+Opt+Cmd+flechas |
| Mover la ventana, también a otra pantalla | Ctrl+Opt+Shift+Cmd+flechas |
| Escritorio anterior / siguiente | Ctrl+Opt+Cmd+PgUp / PgDn |
| Ir al escritorio N / llevar la ventana | Ctrl+Opt+Cmd+N / Ctrl+Opt+Shift+Cmd+N |
| Vista general | Ctrl+Opt+Cmd+O |
| Paleta de comandos | Ctrl+Opt+Cmd+Espacio |
| Terminal flotante (Quake, Ghostty) | Ctrl+Opt+Cmd+Esc |
| Ventana flotante ↔ mosaico / saltar el foco entre ellas | Ctrl+Opt+Cmd+V / Ctrl+Opt+Shift+Cmd+V |
| Mostrar el scratchpad 1, 2, 3 / guardar la ventana en él | Ctrl+Opt+Cmd+S, D, G / con Shift |

El resto de atajos que OmniWM traía en Opción o en Ctrl+Opción+letra pasan a
Ctrl+Opt+Cmd con la misma letra; la tabla completa está en el script. Quedan en
Ctrl+Opción los atajos con dígitos, Inicio y Fin (foco de columna), porque Rex
no los usa.

OmniWM rechaza el fichero entero si encuentra un identificador de atajo que no
conoce. El script nunca añade identificadores y no escribe nada si alguno de su
tabla no existe en la versión instalada o si el cambio deja dos atajos con la
misma combinación. Tras ejecutarlo, comprueba en OmniWM que ha cargado la
configuración.

Las opciones `focus.crossesMonitorAtEdge` y `focus.moveCrossesMonitorAtEdge`
quedan en `true`: en la ventana del borde, la flecha hacia fuera pasa el foco
(o, con Shift, la ventana) a la pantalla de al lado, como
`focus-column-or-monitor-*` en niri. Sin ellas, cambiar de pantalla exige
`focusMonitorNext` (Ctrl+Cmd+Tab).

### niri

Ubuntu sigue en GNOME. Cuando pase a niri, añade este fragmento al bloque
`binds` de `~/.config/niri/config.kdl`, con Super como modificador (`Mod`):

```kdl
binds {
    // Foco y movimiento: al llegar al borde pasan a la otra pantalla.
    Mod+Left        { focus-column-or-monitor-left; }
    Mod+Right       { focus-column-or-monitor-right; }
    Mod+Up          { focus-window-up; }
    Mod+Down        { focus-window-down; }
    Mod+Shift+Left  { move-column-left-or-to-monitor-left; }
    Mod+Shift+Right { move-column-right-or-to-monitor-right; }
    Mod+Shift+Up    { move-window-up; }
    Mod+Shift+Down  { move-window-down; }

    // Escritorios en vertical y vista general: los de niri por defecto.
    Mod+Page_Up   { focus-workspace-up; }
    Mod+Page_Down { focus-workspace-down; }
    Mod+O repeat=false { toggle-overview; }
}
```

En la configuración por defecto de niri, Mod+Shift+flechas cambia el foco de
pantalla y mover usa Mod+Ctrl. El fragmento sustituye esas combinaciones, así que
quita las originales para no tener dos binds en la misma tecla. Los nombres de
las acciones están escritos de memoria: compruébalos con `niri validate` antes
de recargar.
