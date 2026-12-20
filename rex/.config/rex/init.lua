-- Rex: configuración de dotmesh (paquete rex/, enlazado por stow).
-- Los chords ctrl+alt son los de la capa Meta del Voyager (repo keymesh) y
-- vienen de la configuración de Herdr. Ghostty, el terminal de Ubuntu, repite
-- los de paneles y pestañas en ghostty/.config/ghostty/config.

-- Herdr prefix ctrl+b: pass it through to programs that use it themselves.
rex.bind("ctrl+b>ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- Pane focus (config.toml:147-152)
rex.bind("ctrl+b>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+alt+h", "pane.focus", { direction = "left" })
rex.bind("ctrl+b>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+alt+j", "pane.focus", { direction = "down" })
rex.bind("ctrl+b>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+alt+k", "pane.focus", { direction = "up" })
rex.bind("ctrl+b>l", "pane.focus", { direction = "right" })
rex.bind("ctrl+alt+l", "pane.focus", { direction = "right" })

-- Foco de panel con flechas: el Voyager llega con Ctrl y Alt de un toque en
-- Nav más las flechas de la mano derecha.
rex.bind("ctrl+alt+left", "pane.focus", { direction = "left" })
rex.bind("ctrl+alt+down", "pane.focus", { direction = "down" })
rex.bind("ctrl+alt+up", "pane.focus", { direction = "up" })
rex.bind("ctrl+alt+right", "pane.focus", { direction = "right" })

-- Panes (config.toml:155-158)
rex.bind("ctrl+b>z", "pane.zoom")
rex.bind("ctrl+alt+z", "pane.zoom")
rex.bind("ctrl+b>v", "pane.split", { direction = "right" })
rex.bind("ctrl+alt+d", "pane.split", { direction = "right" })
rex.bind("ctrl+b>-", "pane.split", { direction = "down" })
rex.bind("ctrl+alt+shift+d", "pane.split", { direction = "down" })
rex.bind("ctrl+b>x", "pane.close")
rex.bind("ctrl+alt+x", "pane.close")

-- Tabs (config.toml:161-163)
rex.bind("ctrl+b>c", "client.tab.new")
rex.bind("ctrl+alt+c", "client.tab.new")
rex.bind("ctrl+b>n", "client.tab.next")
rex.bind("ctrl+alt+n", "client.tab.next")
rex.bind("ctrl+b>p", "client.tab.previous")
rex.bind("ctrl+alt+p", "client.tab.previous")

-- Sessions (config.toml:166-167)
rex.bind("ctrl+b>w", "session.switch")
rex.bind("ctrl+alt+w", "session.switch")
rex.bind("ctrl+b>g", "session.switch")
rex.bind("ctrl+alt+g", "session.switch")

-- Modo copia: recorre el historial del panel con movimientos de vim (hjkl,
-- w/b/e, v/V para seleccionar, y para copiar, / y ? para buscar, n/N para la
-- siguiente coincidencia). ctrl+b [ como en tmux; ctrl+alt+v desde la tecla
-- «Copia» de Meta.
-- Rex casa las teclas por el carácter que escriben sin Mayúsculas. En el
-- layout español ninguna tecla escribe / ni [ sin modificador, así que sus
-- atajos de búsqueda (/ y shift+/) no llegan. / es shift+7 y ? es shift+', pero
-- atarlos sin modo roba esos caracteres al terminal. Por eso entrar en el modo
-- copia activa también el modo de Rex «copia», que solo existe mientras dura, y
-- las teclas que salen del modo copia salen también de él.
local function copia(acciones)
  return function()
    for _, a in ipairs(acciones) do rex.client.queue(a[1], a[2] or {}) end
  end
end
rex.action{ name = "copia_entrar", title = "Modo copia (layout español)",
  run = copia{ { "pane.copy_mode.enter" }, { "client.mode.enter", { name = "copia" } } } }
rex.action{ name = "copia_salir", title = "Salir del modo copia",
  run = copia{ { "pane.copy_mode.exit" }, { "client.mode.exit" } } }
rex.action{ name = "copia_copiar", title = "Copiar y salir del modo copia",
  run = copia{ { "pane.copy_mode.yank" }, { "client.mode.exit" } } }
rex.action{ name = "copia_copiar_linea", title = "Copiar hasta fin de línea y salir",
  run = copia{ { "pane.copy_mode.copy_to_line_end" }, { "client.mode.exit" } } }

rex.bind("ctrl+b>[BracketLeft]", "copia_entrar")
rex.bind("ctrl+alt+v", "copia_entrar")
rex.bind("shift+cmd+c", "copia_entrar")
rex.bind("copia/shift+7", "pane.copy_mode.search", { direction = "forward" })
rex.bind("copia/shift+'", "pane.copy_mode.search", { direction = "backward" })
rex.bind("copia/escape", "copia_salir")
rex.bind("copia/q", "copia_salir")
rex.bind("copia/y", "copia_copiar")
rex.bind("copia/shift+y", "copia_copiar_linea")
