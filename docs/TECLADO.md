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

En Ubuntu, la tecla de Bloq Mayús del Voyager es Super: los atajos de niri
salen directos desde la capa base, y los de aplicación van con el Ctrl de
arriba a la derecha o con las teclas de edición de Nav. En macOS y Windows esa
tecla sigue siendo Cmd y Ctrl, y el modificador del gestor de ventanas sale de
«WM 1×» en Nav.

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
| niri (Ubuntu) | `niri/.config/niri/config.kdl` | `make niri-config`; niri se instala a mano ([INSTALL.md](INSTALL.md)) |

### Rex y Ghostty

Los dos usan los chords `ctrl+alt` de la capa Meta del Voyager: h/j/k/l y las
flechas para el foco de panel, `z` para ampliar, `d` y `shift+d` para dividir,
`x` para cerrar, y `c`, `n`, `p` para las pestañas. Rex añade el prefijo `ctrl+b`
y el cambio de sesión (`w`, `g`), que Ghostty no tiene, y el modo copia (`v`, o
`ctrl+b [`), que recorre el historial del panel con movimientos de vim.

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

La configuración completa está en `niri/.config/niri/config.kdl` y la enlaza
`make niri-config`, que la valida con `niri validate` si niri está instalado.
La instalación de niri en Ubuntu 24.04 está en [INSTALL.md](INSTALL.md). Super
(`Mod`) hace de tecla WM, y los atajos repiten las letras de OmniWM:

| Acción | OmniWM (macOS) | niri (Ubuntu) |
|---|---|---|
| Foco, también a otra pantalla | WM+flechas | Super+flechas |
| Mover, también a otra pantalla | WM+Shift+flechas | Super+Shift+flechas |
| Ventana anterior | WM+Tab | Super+Tab |
| Escritorio anterior / siguiente | WM+PgUp / PgDn | Super+PgUp / PgDn (niri los apila en vertical) |
| Ir al escritorio N / llevar la ventana | WM+N / WM+Shift+N | Super+N / Super+Shift+N (1-5 en el Samsung, 6-9 en el LG; al llevarla, el foco no se mueve) |
| Escritorio anterior (ida y vuelta) | WM+Shift+Tab | Super+Shift+Tab |
| Vista general | WM+O | Super+O |
| Tamaños predefinidos | WM+. / WM+, | Super+. / Super+, |
| Columna más estrecha / ancha | WM+− / WM+= | Super+− / Super++ |
| Expandir / todo el ancho | WM+F / WM+Shift+F | Super+F / Super+Shift+F |
| Alto inicial | WM+R | Super+R |
| Ampliar sin tapar la barra | sin equivalente | Super+Enter |
| Pantalla completa | WM+Enter | Super+Shift+Enter |
| Columna en pestañas | WM+T | Super+T |
| Flotante ↔ mosaico / saltar el foco | WM+V / WM+Shift+V | Super+V / Super+Shift+V |
| Meter o sacar la ventana de la columna vecina | sin equivalente | Super+Shift+, / Super+Shift+. |
| Ventanas de la misma aplicación (tecla «Ventana→») | Cmd+º | Alt+º |
| Bloquear la pantalla | el del sistema | Super+L |
| Centro de control | sin equivalente | Super+N |
| Reloj y calendario | sin equivalente | Super+D |
| Apagar, reiniciar o cerrar sesión | el del sistema | Super+Shift+E |
| Historial del portapapeles | sin equivalente | Super+C |
| Lista de atajos | sin equivalente | Super+H |
| Paleta / lanzador | WM+Espacio | Super+Espacio (fuzzel) |
| Terminal flotante | WM+Esc | Super+Esc (abre un Ghostty flotante nuevo) |

niri no tiene scratchpad, ni terminal desplegable que se esconda, ni deshacer,
ni un segundo layout: esos atajos de OmniWM no tienen equivalente. Super+Esc,
que en niri suspende los atajos, pasa a Super+Shift+Esc. Ctrl+Alt+letra queda
libre para Ghostty.

Los atajos de niri solo usan teclas que el teclado español tiene sin AltGr ni
Shift: niri compara la tecla sin modificadores, así que «/», «[» y «]» no se
pueden pulsar.

Los nombres de las acciones salen de la configuración por defecto de niri
26.04, salvo `focus-window-previous` y `focus-workspace-previous`, que no
aparecen activos en ella: `make niri-config` avisa si alguno no existe.
