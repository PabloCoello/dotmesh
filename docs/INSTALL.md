# Instalación

## Requisitos

Las herramientas que vayas a usar instaladas: un terminal (Rex en macOS, que se instala por separado; Ghostty en Ubuntu hasta que Rex tenga cliente Linux), VS Code, OpenCode, Codex, Claude Code.

**macOS (Apple Silicon o Intel)**

Homebrew es el gestor de dependencias:

```bash
brew install stow git-delta starship
brew install --cask ghostty visual-studio-code font-jetbrains-mono-nerd-font
```

El gestor de ventanas es OmniWM (omniwm.app). No es opcional si usas el Voyager:
las teclas de ventanas, escritorios y vista general del layout mandan atajos que
escucha OmniWM. Ver [OmniWM](#omniwm-macos) más abajo.

**Linux (Ubuntu/Debian)**

```bash
sudo apt install stow git git-delta bubblewrap socat
```

`bubblewrap` y `socat` son lo que usa el sandbox de Bash de Claude Code en
Linux. La plantilla lleva `sandbox.failIfUnavailable`, así que sin ellos la
sesión no arranca en vez de correr sin confinar: es deliberado, porque
`permissions.defaultMode` es `bypassPermissions` y el sandbox es el único freno.
`make health` los comprueba.

Starship no está en los repositorios de apt; instálalo con su script oficial:

```bash
curl -sS https://starship.rs/install.sh | sh
```

VS Code se instala desde su sitio oficial o vía su paquete `.deb`.

---

En los dos sistemas, la plantilla de Claude Code confina además la salida de
red: `sandbox.network.allowedDomains` deja siete dominios (Anthropic, npm,
GitHub y el GitLab propio) y `strictAllowlist` deniega el resto sin preguntar.
Los comandos de esta página que van a otros sitios, como el script de Starship
de arriba, los ejecutas tú en tu terminal y no les afecta; desde dentro de la
caja fallarían con `curl: (56) CONNECT tunnel failed`. Esta clave no llega con
`make stow`: entra con `make sync-claude-settings`, y `make health` avisa
mientras no lo hayas hecho.

OpenCode, Codex y Claude Code se instalan según las instrucciones de cada
proveedor. Después del primer arranque de cada uno se crean sus directorios de
config (`~/.config/opencode/`, `~/.codex/`, `~/.claude/`); a partir de ahí
dotmesh los reemplaza con symlinks.

## Instalación inicial

```bash
# Ajusta la ruta según tu sistema (~/Documents en macOS, ~/Documentos en Linux con locale es_ES)
git clone https://github.com/pablocoello/dotmesh.git ~/Documents/GitHub/dotmesh
cd ~/Documents/GitHub/dotmesh

make health         # comprueba que los binarios estén
make install        # backup en ~/dotfiles-backup + stow
exec zsh
```

`make install` ejecuta:

1. `scripts/backup-current-config.sh` → copia tus configs actuales a
   `~/dotfiles-backup/<timestamp>/`.
2. `stow -t ~ <paquete>` para cada paquete del repo.
3. `make review-install` → compila e instala la extensión `mesh-review` en VS Code
   (requiere `node` ≥22.6 y el CLI `code` en el PATH; falla con aviso si no están disponibles).
4. `make link-skills` → crea `~/.claude/skills` como symlink a
   `~/.agents/skills` para que Claude Code consuma la misma fuente de
   skills que OpenCode y Codex.

**Solo en Linux**, tras el install inicial:

```bash
make gnome-rice     # retint del escritorio GNOME (opcional; solo si usas GNOME)
make vscode-install # configura VS Code en ~/.config/Code/User/ (Linux no usa Stow para esto)
```

## Qué se instala

| Paquete | Destino |
|---|---|
| `shell` | `~/.zshrc` y `~/.config/shell/*.zsh` |
| `git` | `~/.gitconfig`, `~/.gitignore_global`, `~/.gitmessage` |
| `starship` | `~/.config/starship.toml` |
| `ghostty` | `~/.config/ghostty/{config,themes/dotmesh}` |
| `vscode` | `~/Library/Application Support/Code/User/` (macOS, vía Stow) · `~/.config/Code/User/` (Linux, vía `make vscode-install`) |
| `opencode` | `~/.config/opencode/{agents/,commands/,opencode.json,README.md}` |
| `codex` | `~/.codex/{config.toml,AGENTS.md,hooks.json}` |
| `claude` | `~/.claude/{settings.json,agents/,commands/,hooks/,mcp/,output-styles/,statusline.sh}` |
| `agents` | `~/.agents/skills/<skill>/` |

## Tras la instalación

```bash
exec zsh                                    # recarga la shell
starship --version                          # debe imprimir versión
git diff                                    # debe usar delta
make opencode-doctor                        # valida OpenCode sin arrancar servicios
opencode agent list                         # debe listar 2 primary + 5 subagentes
codex mcp list                              # debe listar notion/github/tavily/openalex/zotero
ls -la ~/.claude/skills                     # debe ser symlink a ~/.agents/skills
ls ~/.claude/agents/                        # debe listar 5 subagentes de Claude Code
```

Si OpenCode no carga las skills al instante, ejecuta `/setup` dentro de una
sesión OpenCode en cualquier proyecto (ver
[opencode/.config/opencode/README.md](../opencode/.config/opencode/README.md)).
En Claude Code el equivalente es `/setup` (custom) o el `/init` nativo.

## OmniWM (macOS)

`make install` ejecuta `make macos-omniwm`, que reasigna los atajos de OmniWM a
la gramática del layout del Voyager. Es idempotente y no-op en Linux y WSL. En
una máquina nueva, abre OmniWM una vez antes, para que cree
`~/.config/omniwm/settings.luau` y para concederle Accesibilidad:

```bash
open -a OmniWM             # concédele Accesibilidad
make macos-omniwm          # reasigna los atajos
```

El permiso de Accesibilidad (Ajustes del Sistema → Privacidad y seguridad →
Accesibilidad) no se puede scriptear: macOS lo protege con TCC. Qué atajos
cambia el script y por qué está en [TECLADO.md](TECLADO.md). OmniWM sustituye a
Rectangle, que ya no hace falta.

## niri en Ubuntu 24.04

niri es el gestor de ventanas de Ubuntu que equivale a OmniWM en macOS: ventanas
en columnas desplazables, escritorios por pantalla y los mismos atajos del
Voyager con Super en lugar de Ctrl+Opt+Cmd. Se instala junto a GNOME, no en su
lugar: en la pantalla de inicio de sesión eliges una sesión u otra, y GNOME
sigue disponible si algo falla.

Ubuntu 24.04 no trae niri en sus repositorios, y los PPA que cita la
documentación de niri son para Ubuntu 25.10 y posteriores. Por eso se compila
desde el código fuente. Los pasos siguen la guía oficial
([Getting Started](https://niri-wm.github.io/niri/Getting-Started.html)) para
la versión 26.04, que pide Rust 1.85 o posterior.

### 1. Compilar e instalar niri

Rust se instala con rustup, porque el de apt es anterior a 1.85:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
. "$HOME/.cargo/env"
```

Las dependencias necesitan que `noble-updates` esté activado en los
repositorios de apt. Sin él, los paquetes `-dev` piden versiones distintas de
las bibliotecas ya instaladas y apt rechaza la instalación por dependencias
incumplidas. Comprueba que aparece:

```bash
apt-cache policy | grep noble-updates
```

Si el comando no devuelve nada, añade el repositorio:

```bash
sudo tee /etc/apt/sources.list.d/noble-updates.sources >/dev/null <<'EOF'
Types: deb
URIs: http://es.archive.ubuntu.com/ubuntu/
Suites: noble-updates
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
sudo apt update
```

Dependencias de compilación (la lista de la guía oficial para Ubuntu 24.04):

```bash
sudo apt-get install -y gcc clang libudev-dev libgbm-dev libxkbcommon-dev \
  libegl1-mesa-dev libwayland-dev libinput-dev libdbus-1-dev libsystemd-dev \
  libseat-dev libpipewire-0.3-dev libpango1.0-dev libdisplay-info-dev
```

Compila la versión fijada. No uses `--all-features`, que la guía desaconseja:

```bash
git clone --branch v26.04 --depth 1 https://github.com/niri-wm/niri.git ~/src/niri
cd ~/src/niri
cargo build --release
```

Copia cada fichero a su sitio. `niri.desktop` hace que la sesión aparezca en la
pantalla de inicio, y `niri.service` y `niri-shutdown.target` la arrancan como
servicio de systemd, que es lo que necesitan los portales:

```bash
sudo install -Dm755 target/release/niri          /usr/local/bin/niri
sudo install -Dm755 resources/niri-session        /usr/local/bin/niri-session
sudo install -Dm644 resources/niri.desktop        /usr/local/share/wayland-sessions/niri.desktop
sudo install -Dm644 resources/niri-portals.conf   /usr/local/share/xdg-desktop-portal/niri-portals.conf
sudo install -Dm644 resources/niri.service        /etc/systemd/user/niri.service
sudo install -Dm644 resources/niri-shutdown.target /etc/systemd/user/niri-shutdown.target
```

Para actualizar, repite el `git clone` con la etiqueta nueva, compila y copia
de nuevo.

### 2. Las piezas que GNOME daba hechas

niri solo gestiona las ventanas. Lo demás lo pone cada programa:

| Pieza | Programa | Para qué |
|---|---|---|
| Lanzador | `fuzzel` | abrir aplicaciones con Super+Espacio |
| Barra | `waybar` 0.16.0, compilado (ver más abajo) | escritorios, reloj, red y sonido |
| Notificaciones | `mako-notifier` | muchas aplicaciones fallan sin un servicio de notificaciones |
| Bloqueo de pantalla | `gtklock` 4, compilado (ver más abajo), y `swaylock` de reserva | Super+L |
| Centro de control | `python3-gi`, `gir1.2-gtklayershell-0.1`; `wlsunset` es opcional y añade la luz nocturna | Super+N o la campana de la barra |
| Reloj y calendario | las del centro de control; `gir1.2-ecal-2.0` es opcional y añade las citas de las cuentas conectadas en la Configuración de GNOME | Super+D o un clic en la hora de la barra |
| Widgets del fondo | las del centro de control y `git`; cuentan los commits de `~/Documentos/GitHub` o de la carpeta que indique `DOTMESH_REPOS` | automático; al ejecutar `~/.config/niri/panel/widgets.py` se vuelven a colocar y a contar |
| Menú de sesión | las del centro de control | Super+Shift+E o clic derecho en la marca de la barra; Ctrl+Alt+Supr cierra la sesión sin él |
| Bloqueo al suspender | `swayidle` | automático; no bloquea ni apaga las pantallas por falta de uso. Para activarlo, `BLOQUEO` y `APAGADO` en `inactividad.sh`, en segundos |
| Historial del portapapeles | `cliphist`, `wl-clipboard` | Super+C |
| Fondo de pantalla | `swaybg` | los fondos Reflejo y Deriva; sin él queda un color liso |
| Agente de polkit | `mate-polkit` | pide la contraseña cuando una aplicación gráfica necesita permisos de administrador |
| Portales | `xdg-desktop-portal-gnome`, `xdg-desktop-portal-gtk`, `gnome-keyring` | compartir pantalla, diálogos de abrir fichero y llavero de contraseñas |
| Sonido y multimedia | `wireplumber`, `playerctl` | las teclas de volumen y reproducción de la capa Meta |
| Indicador de volumen y brillo | `libnotify-bin` | `osd.sh` enseña el valor en un aviso de mako; el brillo se cambia por logind, sin paquetes añadidos |

```bash
sudo apt install fuzzel mako-notifier swaylock swaybg mate-polkit \
  xdg-desktop-portal-gnome xdg-desktop-portal-gtk gnome-keyring playerctl \
  libnotify-bin python3-gi gir1.2-gtklayershell-0.1 wlsunset \
  swayidle cliphist wl-clipboard
```

El texto de la barra, el lanzador y los avisos usa Figtree, que instala
`make niri-config`. Los iconos salen de `JetBrainsMono Nerd Font`, que Ubuntu no
empaqueta; sin ella no se ven. Se instala para el usuario desde la publicación de Nerd Fonts:

```bash
mkdir -p ~/.local/share/fonts/JetBrainsMonoNerd
curl -fL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
  | tar -xJ -C ~/.local/share/fonts/JetBrainsMonoNerd
fc-cache -f
```

Waybar también se compila. Ubuntu 24.04 trae la versión 0.9.24, que no incluye
los módulos de niri, y la barra de dotmesh los usa para los escritorios. Estas dependencias se suman a las
del paso 1:

```bash
sudo apt install meson ninja-build scdoc wayland-protocols libgtkmm-3.0-dev \
  libjsoncpp-dev libsigc++-2.0-dev libnl-3-dev libnl-genl-3-dev libpulse-dev \
  libplayerctl-dev libdbusmenu-gtk3-dev libupower-glib-dev \
  libxkbregistry-dev libhowardhinnant-date-dev libgirepository1.0-dev
```

La barra enseña en cada escritorio su número y los iconos de sus aplicaciones.
Waybar 0.16.0 oculta el número al activar los iconos y los dibuja borrosos en
pantallas con escala 2; el parche de `scripts/patches/` corrige ambas cosas.
Meson descarga el código de `fmt`, `spdlog` y `gtk-layer-shell` y lo incluye en
el binario. Ejecuta los comandos desde la raíz de dotmesh:

```bash
git clone --branch 0.16.0 --depth 1 https://github.com/Alexays/Waybar.git ~/src/Waybar
git -C ~/src/Waybar apply "$PWD/scripts/patches/waybar-0.16.0-iconos-escritorio.patch"
cd ~/src/Waybar
meson subprojects download fmt spdlog gtk-layer-shell
meson setup build --prefix=/usr/local --buildtype=release \
  -Dtests=disabled -Dcava=disabled -Dgps=disabled -Dwireplumber=disabled \
  -Dniri=true -Dmpris=enabled -Dpipewire=enabled -Dpulseaudio=enabled \
  -Dlibnl=enabled -Ddbusmenu-gtk=enabled -Dupower_glib=enabled
ninja -C build
sudo install -Dm755 build/waybar         /usr/local/bin/waybar
sudo install -Dm644 build/waybar.service /etc/systemd/user/waybar.service
systemctl --user daemon-reload
systemctl --user enable waybar.service
```

La configuración de niri no arranca waybar, porque de eso se encarga
`waybar.service` al abrir la sesión gráfica. Si el paquete `waybar` de Ubuntu
está instalado, puede quedarse: el binario de `/usr/local/bin` y el servicio de
`/etc/systemd/user` tienen prioridad sobre los suyos. Para volver a la versión
de Ubuntu, borra esos dos ficheros y repite el `daemon-reload`.

La pantalla de bloqueo con hora usa gtklock 4, que también se compila. El de
Ubuntu 24.04 (2.1) bloquea con un protocolo que niri no admite. Hasta que esté
instalado, Super+L usa swaylock. Su biblioteca `gtk-session-lock` queda incluida
en el binario, y el parche añade los mensajes en castellano. Ejecuta los comandos
desde la raíz de dotmesh:

```bash
sudo apt install libpam0g-dev gettext
git clone --branch v0.2.0 --depth 1 https://github.com/Cu3PO42/gtk-session-lock.git ~/src/gtk-session-lock
git clone --branch v4.0.0 --depth 1 https://github.com/jovanlanik/gtklock.git ~/src/gtklock
git -C ~/src/gtklock apply "$PWD/scripts/patches/gtklock-4.0.0-castellano.patch"
cd ~/src/gtk-session-lock
meson setup build --prefix="$PWD/salida" --libdir=lib --buildtype=release \
  -Ddefault_library=static -Dintrospection=false -Dvapi=false
ninja -C build install
cd ~/src/gtklock
PKG_CONFIG_PATH=~/src/gtk-session-lock/salida/lib/pkgconfig \
  meson setup build --prefix=/usr/local --sysconfdir=/etc --buildtype=release
ninja -C build
sudo meson install -C build --no-rebuild
```

La instalación copia también `/etc/pam.d/gtklock`, sin el que gtklock rechazaría
cualquier contraseña. `bloqueo.sh` comprueba que existe antes de usarlo.

La configuración arranca el agente de polkit desde
`/usr/libexec/polkit-mate-authentication-agent-1`. Si `make health` no lo
encuentra, busca la ruta con `dpkg -L mate-polkit | grep agent` y corrígela en
`niri/.config/niri/config.kdl`.

El paquete `niri/` trae también la configuración de waybar, mako, fuzzel, gtklock
y swaylock, el centro de control, los fondos y la fuente; `make niri-config` lo enlaza junto a la de niri.
El detalle está en [DESIGN.md](DESIGN.md), «Escritorio niri».

Con una gráfica NVIDIA, instala además este perfil del controlador. Sin él, niri
retiene memoria de vídeo que ya no usa: unos 100 MB pasan a ser más de 1 GB. Se
aplica al volver a entrar en la sesión:

```bash
sudo install -Dm644 scripts/nvidia/50-niri-memoria-de-video.json \
  /etc/nvidia/nvidia-application-profiles-rc.d/50-niri-memoria-de-video.json
```

Si las ventanas parpadean al cambiar de tamaño, mira con `nvidia-smi` cuánta
memoria queda libre. Un modelo local puede ocuparla casi entera, y entonces el
kernel registra «Failed to allocate NVKMS memory» (`journalctl -k`).

### 3. Aplicaciones X11

Las aplicaciones que solo hablan X11 necesitan `xwayland-satellite`. niri lo
arranca solo cuando una de ellas lo pide, siempre que esté en el `PATH`. Ubuntu
24.04 no lo empaqueta; se compila con cargo siguiendo las instrucciones de su
[repositorio](https://github.com/Supreeeme/xwayland-satellite), que piden
`xwayland` y las cabeceras de xcb:

```bash
sudo apt install xwayland libxcb1-dev libxcb-cursor-dev
git clone --branch v0.8.3 --depth 1 https://github.com/Supreeeme/xwayland-satellite.git ~/src/xwayland-satellite
cd ~/src/xwayland-satellite
cargo build --release --locked
install -Dm755 target/release/xwayland-satellite ~/.local/bin/xwayland-satellite
```

Comprueba los paquetes de apt contra el README del repositorio antes de
compilar: esta lista no se ha probado en una instalación limpia.

### 4. Enlazar la configuración y entrar

```bash
make niri-config     # enlaza niri y el resto del escritorio, y valida niri
make health          # comprueba niri, su configuración y las piezas del paso 2
```

Cierra la sesión de GNOME, elige **niri** en la rueda de la pantalla de inicio
y entra. La sesión empieza con el escritorio vacío: Super+Espacio abre el
lanzador, Super+Shift+T una terminal y Super+H muestra los atajos principales.

`niri msg outputs` da los nombres, los modos y la posición de las pantallas. La
disposición común va en los bloques `output` de `niri/.config/niri/config.kdl`.
Lo que solo valga para una máquina va en `~/.config/niri/pantallas-local.kdl`,
que queda fuera del repositorio y tiene prioridad. Hace falta, por ejemplo, con
el Samsung Odyssey G80HS: es 6K, pero anuncia 4K como modo preferido y niri
elige ese si no se le indica otro.

```kdl
output "Samsung Electric Company Odyssey G80HS HNAL500017" {
    mode "6144x3456@59.994"
    scale 2
    position x=0 y=0
}
```

Qué atajos usa la configuración y cómo se corresponden con OmniWM está en
[TECLADO.md](TECLADO.md).

## Extensión mesh-review

`mesh-review` es una extensión de VS Code que permite dejar comentarios de revisión
anclados a fragmentos de texto en documentos Markdown. Los comentarios se guardan en
un sidecar JSON fuera del fichero fuente y nunca entran en el control de versiones.

### Prerrequisitos

- **Node.js ≥22.6** — comprueba con `node --version`.
- **VS Code con el CLI `code`** en el PATH — en macOS, instálalo desde la paleta de
  comandos con «Shell Command: Install 'code' command in PATH».

### Instalación

`make review-install` ya está incluido en `make install`, así que en una instalación
inicial no hace falta ejecutarlo por separado. Para reinstalar la extensión sin
repetir todo el proceso:

```bash
make review-install
```

Si `code` o `node` no están disponibles, el target falla con un aviso informativo y
no bloquea el resto de `make install`. Instala las herramientas necesarias y vuelve a
ejecutar `make review-install`.

### Verificación

```bash
make health | grep mesh-review
# ok  mesh-review   ← extensión instalada
# --  mesh-review   ← no instalada (ejecuta 'make review-install')
```

### Flujo de trabajo

1. Selecciona texto en un `.md` abierto en VS Code.
2. Ejecuta `Mesh Review: Add Comment` desde la paleta de comandos.
3. Elige el tipo (`edita`, `sugerencia`, `pregunta`, `verifica`, `nota`), opcionalmente
   un agente de enrutado (pista para ejecución orquestada; `(ninguno)` si no aplica),
   e introduce el texto del comentario.
4. La extensión crea un sidecar JSON en `.ai/review/<ruta-relativa>.json` (relativo
   al git root) y muestra la decoración en el editor.
5. Cuando quieras que un agente resuelva los comentarios, carga la skill `doc-review`
   y pide al agente que actúe sobre el documento: localizará el sidecar, resolverá
   cada comentario abierto y marcará `status: "resolved"` al terminar.

---

## Componentes vendorizados

Para comprobar componentes vendorizados sin modificar la instalación local:

```bash
make vendor-check
```

El target consulta solo metadatos upstream con `git ls-remote` y compara los refs
anotados en [`scripts/vendor/upstreams.tsv`](../scripts/vendor/upstreams.tsv).
No ejecuta código remoto, no clona repositorios y no actualiza ficheros. Si no
hay red, informa `network_unavailable` y termina con código 0. Si un componente
aparece como `manual/unknown`, no hay una referencia local fiable para compararlo
y la revisión debe hacerse a mano. Las URLs se limitan a repos HTTPS de GitHub
inventariados en el script; los valores que empiezan por `-` y los refs fuera de
`HEAD` o `refs/heads/*` se bloquean antes de llamar a Git. El script exige hashes
locales completos, desactiva credential helpers y aísla el entorno y la
configuración de Git para evitar reglas `url.*.insteadOf` locales. También
ejecuta `git -C /` para no leer `.git/config` del repo actual.

## MCP en Codex

Codex lee los servidores MCP directamente desde
[`codex/.codex/config.toml`](../codex/.codex/config.toml), bajo las tablas
`[mcp_servers.*]`. Tras `make stow`, la CLI debe mostrar los cinco servidores:

```bash
codex mcp list
```

La columna `Auth` puede aparecer como `Unsupported` para estos servidores. Es
normal: son MCP locales por `stdio` que reciben credenciales desde variables de
entorno. Ese estado solo indica que no admiten el flujo OAuth gestionado por
`codex mcp login`. Puedes comprobar la inyección de variables con:

```bash
codex mcp get github
```

Los tokens se heredan desde el entorno mediante `env_vars`. Para GitHub, Codex
no renombra variables al heredarlas; por eso `~/.zsh.secrets` debe exportar
`GITHUB_PERSONAL_ACCESS_TOKEN` derivada de `DOTMESH_GITHUB_PAT`. Ver
[SECRETS.md](SECRETS.md).

## MCP en Claude Code

Los 5 servidores MCP que usa OpenCode (notion, github, tavily, openalex,
zotero) están definidos como referencia en
[`claude/.claude/mcp/servers.reference.json`](../claude/.claude/mcp/servers.reference.json).
Stow no los aplica a `~/.claude.json` automáticamente porque ese fichero
lo gestiona el propio Claude Code y contiene estado de sesión. Para
aplicarlos manualmente, usa la CLI de Claude:

```bash
# Por servidor:
claude mcp add notion   npx -- -y @notionhq/notion-mcp-server
claude mcp add github   docker -- run -i --rm -e GITHUB_PERSONAL_ACCESS_TOKEN ghcr.io/github/github-mcp-server
claude mcp add tavily   npx -- -y tavily-mcp
claude mcp add openalex npx -- -y openalex-research-mcp
claude mcp add zotero   -e ZOTERO_LOCAL=true -- uvx zotero-mcp
```

Los tokens (`NOTION_TOKEN`, `DOTMESH_GITHUB_PAT`, `TAVILY_API_KEY`, etc.)
deben estar exportados en el entorno antes de lanzar `claude` — ver
[SECRETS.md](SECRETS.md). Verifica con `claude mcp list`.

> `DOTMESH_GITHUB_PAT` se llama así a propósito: `gh` consume
> `GH_TOKEN`/`GITHUB_TOKEN` por delante de su keyring, así que usar uno de
> esos nombres romperá `gh pr create` en cualquier agente que herede tu
> entorno. El bloque `env` del MCP en
> [`claude/.claude/mcp/servers.reference.json`](../claude/.claude/mcp/servers.reference.json)
> mapea explícitamente `DOTMESH_GITHUB_PAT` → `GITHUB_PERSONAL_ACCESS_TOKEN`
> para el proceso `docker`, que lo pasa al contenedor con `-e`.

## Personalización

| Cambio | Dónde |
|---|---|
| Aliases zsh | `shell/.config/shell/aliases.zsh` |
| Funciones zsh | `shell/.config/shell/functions.zsh` |
| PATH | `shell/.config/shell/path.zsh` |
| Variables de entorno | `shell/.config/shell/env.zsh` |
| Endpoints IA / Ollama | `shell/.config/shell/ai.zsh` |
| Prompt | `starship/.config/starship.toml` |
| Skill nueva | `agents/.agents/skills/<nombre>/SKILL.md` + `make restow` |

## Nota sobre `.gitignore_global` y ficheros de base de datos

`~/.gitignore_global` no ignora `*.sql`, `*.sqlite3` ni `*.db` para no ocultar
migraciones y fixtures versionadas. Si un proyecto de desarrollo tiene una base
de datos local con datos sensibles, añade esos patrones en el `.gitignore` del
propio proyecto:

```
*.sqlite3
*.db
*.sql  # solo si las migraciones no se versionan
```

## Windows + WSL2

### Requisitos previos (lado Windows)

- WSL2 habilitado (`wsl --install` en PowerShell como administrador).
- Ubuntu instalado (`wsl --install -d Ubuntu`).
- JetBrains Mono Nerd Font instalada en Windows (no en la distro): <https://www.nerdfonts.com/font-downloads>.
- Windows Terminal (opcional, recomendado).

### Bootstrap en la distro Ubuntu

Las dependencias del lado Linux son las mismas que en el bloque «Requisitos» de esta guía (Ubuntu/Debian). Añade `zsh` si no viene en tu imagen de Ubuntu. VS Code no se instala en la distro; `make install` configura el VS Code de Windows de forma automática.

```bash
sudo apt install zsh stow git git-delta bubblewrap socat
curl -sS https://starship.rs/install.sh | sh
```

Con las dependencias listas, clona el repo y ejecuta la instalación:

```bash
git clone https://github.com/pablocoello/dotmesh.git ~/Documentos/GitHub/dotmesh
cd ~/Documentos/GitHub/dotmesh

make health
make install
```

### Pasos manuales del lado Windows

#### VS Code

`make install` ya incluye `make vscode-install`. En WSL copia `settings.json` y `keybindings.json` a `%APPDATA%\Code\User\`. Si la detección automática del usuario Windows falla, exporta `WINUSER=<tu_usuario_windows>` antes de ejecutarlo.

#### Windows Terminal

```bash
make wsl-terminal
```

Alternativa directa: `bash windows-terminal/scripts/install.sh`. Añade el esquema `dotmesh` al `settings.json` de Windows Terminal; actívalo en Configuración > Perfiles > Apariencia > Esquema de colores.

#### Fuente

Instala JetBrains Mono Nerd Font en Windows (no en la distro WSL): <https://www.nerdfonts.com/font-downloads>. Configúrala en Windows Terminal: Configuración > Perfiles > Apariencia > Fuente.

#### Git Credential Manager (opcional)

Si tienes Git for Windows instalado en el lado Windows:

```bash
git config --global credential.helper \
  "$(wslpath -u 'C:/Program Files/Git/mingw64/bin/git-credential-manager.exe')"
```

Permite usar el keychain de Windows para los tokens de GitHub desde WSL.

### Lo que no funciona en WSL

- `ghostty`: no hay binario para WSL. Los symlinks de `make stow` son inofensivos.
- `make gnome-rice`: sin efecto (no hay GNOME en WSL).

---

## Desinstalación

```bash
cd ~/Documents/GitHub/dotmesh
make unstow                                 # elimina los symlinks
ls -1 ~/dotfiles-backup/                    # localiza el backup deseado
cp -R ~/dotfiles-backup/<timestamp>/. ~/    # restaura si lo necesitas
```
