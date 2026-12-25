# Sistema de diseño dotmesh — Paper · Ink · Syntax

Este documento es la fuente de verdad del lenguaje visual que comparten las
herramientas de este repositorio. Nace del sistema de diseño personal `dotmesh`
(prototipado en [claude.ai/design](https://claude.ai/design)) y aquí queda
traducido a configuración real: tema de VS Code, tema de Ghostty,
paleta de Starship, colores de delta/Git, el retint del escritorio GNOME y la
esfera del reloj (Connect IQ, repo hermano [`dotmesh-watch`](../../dotmesh-watch)).

La idea es una sola voz, tranquila y coherente, desde el prompt de la shell
hasta el editor: **monocromo primero** (en la línea del blanco y negro que está
sacando Microsoft) con **acentos de sintaxis muteados** usados solo donde el
color tiene significado: código, estado de Git, estado de build. El color es el
trabajo; el cromo se aparta.

## Los tres registros

- **Paper** — superficies claras (blanco y casi blanco). Para contextos de luz.
- **Ink** — lienzo casi negro (`#121212`) para terminal y editor. Gris neutro,
  sin tinte azul, y un paso más profundo que la primera versión para una lectura
  más larga sin que el texto claro «brille» contra el fondo.
- **Graphite** — rampa de grises neutros que hace todo el trabajo estructural:
  texto, bordes, segmentos del prompt, cromo. El cromo se mantiene monocromo a
  propósito.
- **Syntax** — siete acentos muteados. Tres elegidos a mano (peach, lilac, teal)
  y cuatro compañeros armonizados en el mismo registro de baja saturación. Solo
  aparecen como **señal**, nunca como decoración.

## Paleta

### Ink (superficies oscuras)

| Token | Hex | Uso |
|---|---|---|
| `ink-0` | `#121212` | lienzo base (fondo de editor y terminal) |
| `ink-1` | `#181818` | panel elevado (sidebar, barra de título) |
| `ink-2` | `#202020` | overlay / hover |
| `ink-3` | `#2a2a2a` | línea sobre oscuro |

### Graphite (rampa neutra)

`#181818` · `#212121` · `#2e2e2e` · `#424242` · `#5c5c5c` · `#767676` ·
`#9e9e9e` · `#c6c6c6` · `#dedede` · `#ececec` · `#f6f6f6`

Texto sobre Ink: primario `#cecece`, secundario `#9e9e9e`, atenuado `#6e6e6e`.
El primario baja desde `#e9eaec`: sobre el lienzo más profundo un casi-blanco
rondaba ~15:1 y cansaba la vista; aquí queda en ~11:1, tranquilo pero muy por
encima de AA. Para los segmentos del prompt de Starship el texto sube a
`#eaeaea` (mantiene AA en cada segmento del degradado grafito).

### Chrome (powerline)

Rampa de grafito puro para los segmentos tipo powerline (prompt de Starship y la
powerline de la esfera del reloj). Cada escalón es más claro que el anterior para
que se lean las costuras; el texto va en un gris claro fijo que mantiene contraste
sobre todos:

`#2e2e2e` (os / usuario) · `#383838` (directorio) · `#424242` (git) ·
`#4D4D4D` (lenguajes / batería) · `#545454` (docker / conda) · `#5c5c5c` (hora) ·
texto `#EAEAEA`.

VS Code usa `#474747` para los números de línea (valor propio del tema, fuera de
la rampa powerline).

El **blanco de prompt** `#F0F1F3` es el tono más brillante de la voz oscura: el
valor vivo del prompt (p. ej. la hora en la esfera). El cromo sigue siendo
monocromo; el color solo entra en los iconos de cada segmento.

### Syntax (los siete acentos)

| Token | Hex | Significado |
|---|---|---|
| peach | `#FFAA7A` | números, constantes; cambios sin guardar |
| lilac | `#CBAACB` | palabras clave, decoradores |
| teal | `#6CB6B0` | especial, regex, escape, cursor |
| blue | `#8FB4E3` | funciones, métodos |
| sage | `#A8CBA0` | cadenas; adiciones; prompt correcto |
| gold | `#E3C58A` | tipos, clases |
| rose | `#E59A9A` | errores, etiquetas, eliminaciones |

Sobre Paper, las señales usan hermanos algo más profundos (`signal-*`) para que
contrasten en blanco; sobre Ink se usan los pasteles directamente.

## Tipografía

- **Hanken Grotesk** para interfaz y display (neutra, ligeramente cálida).
- **JetBrains Mono** para todo lo que es código: editor, prompt, metadatos y
  números. **Ligaduras activadas.**

> Sustitución: el sistema de diseño usa Hanken Grotesk como sustituto de una
> grotesca tipo Segoe (propietaria). En las herramientas reales la voz mono es
> JetBrains Mono.

## Mapa de sintaxis (canónico)

Esta es la asignación que siguen tanto el tema de VS Code como delta y la paleta
del prompt. Cualquier ajuste de color empieza aquí.

| Categoría | Color |
|---|---|
| comentarios | `#6e6e6e` (cursiva) |
| texto / variables | `#cecece` |
| palabras clave, control, `storage` | lilac `#CBAACB` |
| funciones, métodos | blue `#8FB4E3` |
| cadenas | sage `#A8CBA0` |
| números, booleanos | peach `#FFAA7A` |
| tipos, clases | gold `#E3C58A` |
| especial, `self`, regex, escape | teal `#6CB6B0` |
| operadores, puntuación | `#9e9e9e` |
| etiquetas HTML/XML | rose `#E59A9A` |
| atributos | gold `#E3C58A` |
| inválido / error | rose `#E59A9A` (subrayado) |

## Cómo lo consume cada herramienta

| Superficie | Fichero | Qué aplica |
|---|---|---|
| Editor | [`vscode/themes/dotmesh-color-theme.json`](../vscode/themes/dotmesh-color-theme.json) | tema `dotmesh` (cromo Ink monocromo + sintaxis) |
| Editor | [`vscode/Library/Application Support/Code/User/settings.json`](../vscode/Library/Application%20Support/Code/User/settings.json) | activa el tema `dotmesh` y la fuente JetBrains Mono |
| Editor | [`nvim/.config/nvim/colors/dotmesh.lua`](../nvim/.config/nvim/colors/dotmesh.lua) | colorscheme `dotmesh` de Neovim: paleta en `lua/dotmesh/palette.lua`, mismo mapa de sintaxis que el tema de VS Code, `g:terminal_color_0..15` iguales a los ANSI de Ghostty y tema de lualine a juego |
| Revisión | [`vscode/review-extension/`](../vscode/review-extension/) | fondo `rgba(108,182,176,0.18)` (teal con alpha, compatible con tema claro) en el rango anclado; etiqueta de tipo al final de línea (rose `#E59A9A` edita · gold `#E3C58A` sugerencia · blue `#8FB4E3` pregunta · peach `#FFAA7A` verifica · teal `#6CB6B0` nota · sage `#A8CBA0` referencia · lilac `#CBAACB` supuesto); `#6e6e6e` en comentarios resueltos |
| Revisión | [`nvim/.config/nvim/lua/mesh_review/`](../nvim/.config/nvim/lua/mesh_review/) | cliente Neovim con el mismo mapa tipo→color. Neovim no admite alpha en un grupo de resaltado, así que el 0.18 se precalcula mezclando el color del tipo sobre el fondo real de `Normal` (teal sobre Ink-0 da `#22302E`); en el signcolumn, la letra del tipo y una barra `▎` en su color; etiqueta `● tipo` al final de la línea anclada; `#6e6e6e` en hilos despegados |
| Terminal | [`ghostty/.config/ghostty/themes/dotmesh`](../ghostty/.config/ghostty/themes/dotmesh) | tema de Ghostty (fondo Ink + ANSI de sintaxis) |
| Prompt | [`starship/.config/starship.toml`](../starship/.config/starship.toml) | paleta `dotmesh`: segmentos grafito + iconos de sintaxis |
| VCS | [`git/.gitconfig`](../git/.gitconfig) | colores de delta y de Git (sage/rose/gold/blue) |
| Escritorio | [`gnome/`](../gnome/) | retint GNOME sobre Yaru: superficies Ink en apps (gtk.css), tipografía y tinte Ink del dock. El PNG de malla Ink (teal · sage · rose como señales) se enlaza, pero el rice no fija el fondo |
| Escritorio | [`niri/`](../niri/) | escritorio niri (Ubuntu): anillo de foco teal de 2 px, esquinas de 12 px, sombra neutra, barra waybar flotante en Ink-1, lanzador fuzzel, notificaciones mako y bloqueo swaylock con los mismos tokens. Detalle en «Escritorio niri» |
| Esfera | [`../dotmesh-watch`](../../dotmesh-watch) | esfera Connect IQ (Epix Pro): hora-prompt blanca, powerline grafito, sintaxis como señal (peach = Claude) |

El cromo es monocromo en todas: en VS Code los bordes duros desaparecen y los
paneles se separan solo por tono (Ink-1 sidebar sobre Ink-0 editor); en el prompt
los segmentos forman un degradado grafito y solo los iconos llevan color.

## Activar y revertir

Los temas se añaden **junto a los anteriores**, no los reemplazan:

- **VS Code**: ya queda activo vía `settings.json` (`workbench.colorTheme:
  "dotmesh"`). Para volver atrás, elige otro tema en la paleta de comandos. El
  tema se instala como extensión empaquetada, o sea una copia: editar su JSON en
  el repo no llega a VS Code con solo recargar la ventana. Vuelve a ejecutar
  `vscode/scripts/install.sh` (refresca la copia instalada sin depender de la
  red) y recarga la ventana.
- **Neovim**: se aplica al final de `nvim/.config/nvim/init.lua`, no como plugin:
  el colorscheme vive dentro de la propia configuración, y declararlo como spec
  de lazy con `dir = stdpath("config")` chocaba con la entrada local del plugin
  mesh-review (mismo directorio, lazy funde ambas y ejecuta un solo `config`).
  Para revertir en caliente, `:colorscheme material` (material.nvim sigue
  instalado, sólo deja de cargarse al arranque); para hacerlo permanente, cambia
  esa línea de `init.lua`.
- **Ghostty**: activo vía `theme = dotmesh` en `ghostty/.config/ghostty/config`.
  Para revertir, cambia el valor `theme` y recarga Ghostty.
- **Starship**: activo vía `palette = 'dotmesh'`. Para revertir, cámbialo a
  `palette = 'legacy'` (paleta heredada; conserva los colores del esquema
  anterior y ya incluye todas las claves de icono que los módulos necesitan).
- **delta/Git**: el cambio de colores es directo; revertir es un `git checkout`
  de `git/.gitconfig`.
- **Escritorio (GNOME, solo Linux)**: `make gnome-rice` enlaza los `gtk.css` y
  el PNG de la malla, y aplica la capa dconf (acento, tipografía, dock); el fondo
  de pantalla no se toca. Para revertir, `stow -D -t ~ gnome` quita los
  `gtk.css` y el PNG de la malla, y se restaura el volcado dconf previo (detalle en [`gnome/README.md`](../gnome/README.md)). Es
  un retint sobre Yaru, no un tema a medida; el Shell se queda en Yaru-dark con
  el blur de `blur-my-shell`.

Tras editar cualquier paquete, aplica con `make restow <paquete>` y recarga
(`exec zsh` para el prompt; recargar ventana en VS Code). El tema de VS Code es
la excepción: como es una extensión empaquetada, recargar no basta; hay que
volver a ejecutar `vscode/scripts/install.sh` (ver «Activar y revertir»).

## Escritorio niri

En Ubuntu con niri, el escritorio tiene tema propio. Paper, Ink y Syntax siguen
mandando en el terminal, el editor y Git; el escritorio que los rodea es más
colorido y toma sus colores del fondo de pantalla. `make niri-config` enlaza
todo desde el paquete `niri/`.

### Fondos

`niri/scripts/gen-fondos.py` dibuja los dos fondos a la resolución de cada
pantalla, y las imágenes están versionadas en `niri/.local/share/backgrounds/`.

- **Reflejo**: un sol sobre un mar de código. Cada trazo del agua mide lo que
  una palabra de un fichero de Python real. Es el fondo por defecto.
- **Deriva**: un modelo de deriva y difusión. Las trayectorias acumulan
  evidencia hasta cruzar el umbral, que hace de horizonte, y la montaña es la
  densidad de los tiempos de decisión. Va en las pantallas verticales y en el
  bloqueo.

`fondo.sh` elige la imagen de cada pantalla al arrancar niri. Una imagen propia
en `~/.local/share/backgrounds/fondo.png` sustituye a las dos.

### Colores

| Token | Reflejo | Deriva | Uso |
|---|---|---|---|
| `degradado` | `#FFD08A` → `#FF9A5C` → `#F27482` | `#4FD1C0` → `#FFC06E` → `#F58A86` | solo el anillo de la ventana con foco y la curva de commits |
| `acento` | `#FF9A5C` | `#FFC06E` | dónde estás: escritorio con foco, día de hoy, opción elegida en el menú de sesión y, en Reflejo, en el lanzador |
| `azul` | `#8DB4FF` | `#8DB4FF` | lo encendido y los niveles: botones activos, barras, citas, micrófono o pantalla en uso, letras que coinciden en el lanzador y campo de contraseña |
| `tinta` | `#1D1512` | `#101B1C` | texto sobre `acento`; sobre `azul`, `#0E1A2E` |
| `panel` | `#082228` | `#071B21` | islas, lanzador, avisos y bloqueo, con transparencia |
| `texto-2` | `#BCD0CF` | `#B4CACB` | texto secundario; el principal es blanco |

El degradado se reserva para esos dos sitios; el resto de la interfaz usa
colores planos. El azul es el complementario del dorado y el naranja de los
fondos, y es el mismo en las dos pantallas. El anillo de niri solo admite dos
colores, así que usa los extremos del degradado. El relleno del indicador de
mako lleva texto blanco encima y usa un azul más oscuro, `#3F66B0`. La alerta es
`#FF5F6D` (`#FF8A93` cuando es texto) y el aviso leve, `#FFD08A`.

### Forma y tipografía

Las ventanas llevan esquinas de 16 px, los paneles de 18, el centro de control de 24 y las islas de la barra
son píldoras de 38 px de alto. La interfaz usa **Figtree**, versionada con su
licencia OFL en `niri/.local/share/fonts/`. JetBrains Mono queda para el
terminal; en la barra solo aporta los iconos y las columnas del calendario.

### Piezas

| Pieza | Fichero | Qué aplica |
|---|---|---|
| Compositor | `niri/.config/niri/config.kdl` | huecos de 12 px, anillo de foco de 3 px en degradado (el de Deriva en el LG); las ventanas sin foco, al 90 % de opacidad con el fondo desenfocado |
| Barra | `niri/.config/waybar/` | islas sobre barra transparente: marca y escritorios con los iconos de sus aplicaciones, fecha y hora, y estado; la campana abre el centro de control y con el clic derecho activa «no molestar» |
| Centro de control | `niri/.config/niri/panel/` | Super+N o la campana: conexiones, volumen, reproducción, uso del equipo y avisos recientes; usa el tema de la pantalla en la que se abre |
| Reloj y calendario | `niri/.config/niri/panel/calendario.py` | Super+D o un clic en la hora: hora grande, fecha y mes, con el día de hoy en un círculo con el acento; si hay calendarios, las citas de hoy o del día que se pulse |
| Widgets del fondo | `niri/.config/niri/panel/widgets.py` | sobre el fondo y por debajo de las ventanas: reloj grande y tarjeta con los commits propios de los últimos siete días según la hora; en las pantallas verticales, también el uso del equipo |
| Lanzador | `niri/.config/fuzzel/fuzzel.ini` | panel translúcido con desenfoque, selección naranja |
| Notificaciones | `niri/.config/mako/config` | tarjeta petróleo; las críticas, con filo de alerta y sin caducidad |
| Indicador | `niri/.config/niri/osd.sh` y la regla `[app-name=dotmesh-osd]` de mako | píldora abajo, al centro, al cambiar volumen, micrófono o brillo; el valor se lee en el relleno azul y dura segundo y medio |
| Bloqueo | `niri/.config/gtklock/`, que abre `niri/.config/niri/bloqueo.sh` | fondo Deriva, hora y fecha grandes y campo de contraseña con borde azul |
| Bloqueo de reserva | `niri/.config/swaylock/config` | entra si gtklock falta o falla: fondo Deriva; anillo claro, naranja al teclear, teal al verificar, rojo si falla y ámbar con Bloq Mayús |
| Menú de sesión | `niri/.config/niri/panel/energia.py` | Super+Shift+E: bloquear, suspender, cerrar sesión, reiniciar y apagar; la opción con foco lleva el acento y las tres últimas piden una segunda pulsación |
| Historial del portapapeles | `niri/.config/niri/portapapeles.sh` | Super+C: lista de fuzzel con el mismo tema que el lanzador; vive en memoria y se vacía al iniciar cada sesión |

El tema Deriva de la barra se aplica por el nombre del conector (`DP-6`). Si el
LG cambia de puerto, hay que actualizarlo en `waybar/style.css`,
`gtklock/style.css` y `swaylock/config`. Los cambios de estilo de waybar piden
`systemctl --user restart waybar`; mako se recarga con `makoctl reload` y niri
relee su fichero solo.

## Iconografía

Las herramientas reales usan **Nerd Fonts** (glifos powerline en Starship,
MesloLGS/JetBrainsMono Nerd Font en el terminal) y el **Material Icon Theme** en
el árbol de VS Code. Esos glifos se conservan tal cual; el tema solo cambia su
color. No se usan emoji: el estado se expresa con glifos del propio tipo
(`✓ ✗ ●`) y con los iconos de línea ya presentes.

## Tokens adicionales por superficie

### GTK (libadwaita / GTK4)

Libadwaita distingue dos roles del acento:

| Token | Hex | Rol |
|---|---|---|
| `accent_bg_color` | `#6CB6B0` | relleno de botones y selecciones (teal canónico) |
| `accent_fg_color` | `#121212` | texto sobre relleno teal |
| `accent_color`    | `#84C4BF` | acento como texto / icono sobre fondo oscuro (variante más clara de teal) |

GTK3 usa los mismos tres tokens. `theme_bg_color` se fija en `#181818` (ink-1) en
lugar de `#121212` (ink-0) de forma intencionada: en GTK3 ese color rige las
superficies elevadas (toolbars, sidebars, diálogos), donde el escalón de elevación
ink-1 es semánticamente correcto; el lienzo de contenido (`theme_base_color`) sí
va en ink-0.

## Limitaciones conocidas

- **Fuente de Ghostty**: la config pide `JetBrainsMono Nerd Font`. Si no está
  instalada, Ghostty cae a la mono del sistema y los glifos powerline de Starship
  no se ven. Instálala con `brew install --cask font-jetbrains-mono-nerd-font`.
- **`syntax-theme` de delta**: se usa `ansi`, que delega en la paleta ANSI del
  terminal (el tema Ghostty dotmesh la define alineada con la sintaxis). Las decoraciones de
  `+/-`, cabeceras de hunk y números de línea van siempre en colores foreground
  dotmesh explícitos, independientes del tema de bat.
- El sistema de diseño completo (tokens, componentes, kits de UI) vive fuera de
  este repo, en el proyecto de Claude Design. Aquí solo se integra la capa de
  configuración real.
