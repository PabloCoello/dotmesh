#!/usr/bin/python3
"""Centro de control del escritorio niri (docs/DESIGN.md, «Escritorio niri»).

Conexiones, volumen, reproducción, uso del equipo y avisos recientes de mako.
Se abre en la pantalla con foco. Ejecutarlo de nuevo, pulsar Escape o hacer
clic en otra parte lo cierra. El proceso termina al cerrarse: no deja nada en
memoria.

Dependencias: apt install python3-gi gir1.2-gtklayershell-0.1
Opcionales: wlsunset (luz nocturna), swayidle (mantener activo), nvidia-smi (GPU y su memoria).
"""
import json
import os
import re
import shutil
import subprocess
import sys
import threading

import gi

try:
    gi.require_version("Gdk", "3.0")
    gi.require_version("Gtk", "3.0")
    gi.require_version("GtkLayerShell", "0.1")
    from gi.repository import Gdk, GLib, Gtk, GtkLayerShell, Pango
except (ImportError, ValueError):
    subprocess.run(["notify-send", "Centro de control",
                    "Falta una pieza: sudo apt install gir1.2-gtklayershell-0.1"])
    sys.exit(1)

AQUI = os.path.dirname(os.path.realpath(__file__))
# mako no borra su historial: se recuerda hasta qué aviso se ha limpiado. El
# fichero vive en el directorio de la sesión, como los números de mako.
LIMPIO = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "dotmesh-avisos-vistos")
LUZ = ["wlsunset", "-T", "4001", "-t", "4000", "-S", "06:00", "-s", "18:00"]
DESPIERTO = "^systemd-inhibit --what=idle --who=dotmesh "
DIAS = "lunes martes miércoles jueves viernes sábado domingo".split()
MESES = ("enero febrero marzo abril mayo junio julio agosto septiembre "
         "octubre noviembre diciembre").split()
MAX_AVISOS = 20
ALTO_AVISOS = 330


def leer(*orden):
    """Salida de una orden, o cadena vacía si falla o no está instalada."""
    try:
        return subprocess.run(orden, capture_output=True, text=True, timeout=4,
                              env={**os.environ, "LC_ALL": "C.UTF-8"}).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ""


def lanzar(*orden):
    try:
        subprocess.Popen(orden, start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def en_hilo(tarea, al_acabar):
    """Ejecuta `tarea` fuera del hilo de la interfaz y le pasa el resultado."""
    def correr():
        resultado = tarea()
        GLib.idle_add(lambda: al_acabar(resultado) and False)
    threading.Thread(target=correr, daemon=True).start()


# Estado del sistema -------------------------------------------------------

def estado_wifi():
    if leer("nmcli", "radio", "wifi") != "enabled":
        return False, "Desactivada"
    for linea in leer("nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device").splitlines():
        tipo, estado, nombre = (linea.split(":", 2) + ["", ""])[:3]
        if tipo == "wifi" and estado == "connected":
            return True, nombre.replace("\\:", ":")
    return True, "Sin conexión"


def estado_bluetooth():
    if "Powered: yes" not in leer("bluetoothctl", "show"):
        return False, "Desactivado"
    nombres = [l.split(" ", 2)[2] for l in leer("bluetoothctl", "devices", "Connected").splitlines()
               if l.startswith("Device ") and l.count(" ") >= 2]
    return True, ", ".join(nombres) or "Activado"


def estado_silencio():
    activo = "do-not-disturb" in leer("makoctl", "mode").split()
    return activo, "Activado" if activo else "Desactivado"


def estado_luz():
    activa = bool(leer("pgrep", "-x", "-u", str(os.getuid()), "wlsunset"))
    return activa, "Activada" if activa else "Desactivada"


def estado_despierto():
    activo = bool(leer("pgrep", "-f", "-u", str(os.getuid()), DESPIERTO))
    return activo, "Sin bloqueo automático" if activo else "Se bloquea a los 10 min"


def volumen(nodo):
    m = re.match(r"Volume: ([\d.]+)( \[MUTED\])?", leer("wpctl", "get-volume", nodo))
    return (round(float(m[1]) * 100), bool(m[2])) if m else (None, False)


def avisos():
    try:
        grupos = json.loads(leer("makoctl", "history"))["data"]
    except (ValueError, KeyError):
        return []
    lista = [{k: v.get("data") for k, v in a.items()} for g in grupos for a in g]
    try:
        with open(LIMPIO) as f:
            pid, tope = f.read().split()
        if pid == leer("pgrep", "-o", "-x", "mako"):
            lista = [a for a in lista if a["id"] > int(tope)]
    except (OSError, ValueError):
        pass
    return lista[:MAX_AVISOS]


def tiempos_cpu():
    with open("/proc/stat") as f:
        v = [int(x) for x in f.readline().split()[1:9]]
    return sum(v), v[3] + v[4]


def medir_memoria():
    with open("/proc/meminfo") as f:
        m = {l.split(":")[0]: int(l.split()[1]) for l in f}
    return m["MemTotal"] - m["MemAvailable"], m["MemTotal"]


def gigas(kib):
    return f"{kib / 1048576:.1f} GB".replace(".", ",")


def fecha_larga(d):
    return f"{DIAS[d.weekday()]}, {d.day} de {MESES[d.month - 1]}"


# Interfaz -----------------------------------------------------------------

def texto(t, *clases, **k):
    e = Gtk.Label(label=t, xalign=k.pop("xalign", 0), **k)
    e.set_ellipsize(Pango.EllipsizeMode.END)
    for c in clases:
        e.get_style_context().add_class(c)
    return e


def icono(t):
    e = Gtk.Label(label=t, width_chars=2)
    e.get_style_context().add_class("icono")
    return e


def caja(vertical, hueco, *hijos):
    c = Gtk.Box(orientation=Gtk.Orientation.VERTICAL if vertical else Gtk.Orientation.HORIZONTAL,
                spacing=hueco)
    for h in hijos:
        c.pack_start(h, False, False, 0)
    return c


def nombrar(widget, nombre):
    a = widget.get_accessible()
    if a:
        a.set_name(nombre)
    return widget


class Tecla(Gtk.Button):
    """Botón de dos estados que relee el estado real después de pulsarlo."""

    def __init__(self, glifo, nombre, estado, cambiar, largo=14):
        super().__init__()
        self.estado, self.cambiar, self.activa = estado, cambiar, False
        self.detalle = texto("…", "sub", max_width_chars=largo)
        self.add(caja(False, 12, icono(glifo),
                      caja(True, 0, texto(nombre, "fuerte"), self.detalle)))
        self.get_style_context().add_class("tecla")
        self.connect("clicked", self.pulsar)
        self.releer()

    def releer(self):
        en_hilo(self.estado, self.pintar)

    def pintar(self, r):
        self.activa, detalle = r
        self.detalle.set_text(detalle)
        c = self.get_style_context()
        (c.add_class if self.activa else c.remove_class)("activa")
        self.set_sensitive(True)

    def pulsar(self, _):
        self.set_sensitive(False)
        activar = not self.activa
        # La espera deja que el servicio aplique el cambio antes de releerlo.
        en_hilo(lambda: self.cambiar(activar),
                lambda _: GLib.timeout_add(600, lambda: self.releer() and False))


class Nivel(Gtk.Box):
    """Deslizador de volumen de un nodo de PipeWire; el icono lo silencia."""

    def __init__(self, nodo, nombre, glifos):
        super().__init__(spacing=10)
        self.nodo, self.glifos, self.leyendo = nodo, glifos, False
        self.glifo = icono(glifos[0])
        mudo = nombrar(Gtk.Button(), f"Silenciar {nombre}")
        mudo.add(self.glifo)
        mudo.connect("clicked", lambda _: (leer("wpctl", "set-mute", nodo, "toggle"), self.releer()))
        self.barra = nombrar(Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 5), nombre)
        self.barra.set_draw_value(False)
        self.barra.connect("value-changed", self.mover)
        self.valor = texto("", xalign=1, width_chars=5)
        self.pack_start(mudo, False, False, 0)
        self.pack_start(self.barra, True, True, 0)
        self.pack_start(self.valor, False, False, 0)
        self.releer()

    def releer(self):
        v, mudo = volumen(self.nodo)
        self.set_sensitive(v is not None)
        self.leyendo = True
        self.barra.set_value(v or 0)
        self.leyendo = False
        self.glifo.set_text(self.glifos[1 if mudo else 0])
        self.valor.set_text("—" if v is None else f"{v} %")

    def mover(self, barra):
        if self.leyendo:
            return
        v = round(barra.get_value())
        self.valor.set_text(f"{v} %")
        lanzar("wpctl", "set-volume", self.nodo, f"{v}%")


class Medida(Gtk.Box):
    def __init__(self, nombre):
        super().__init__(spacing=12)
        self.barra = nombrar(Gtk.ProgressBar(valign=Gtk.Align.CENTER), nombre)
        self.valor = texto("", "fuerte", xalign=1, width_chars=8)
        self.pack_start(texto(nombre, "sub", width_chars=5), False, False, 0)
        self.pack_start(self.barra, True, True, 0)
        self.pack_start(self.valor, False, False, 0)

    def poner(self, parte, t):
        self.barra.set_fraction(max(0, min(1, parte)))
        self.valor.set_text(t)


class Medidas(Gtk.Box):
    """Uso del equipo, medido cada `cada` segundos mientras exista."""

    def __init__(self, cada):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=9)
        self.cpu, self.ram = Medida("CPU"), Medida("RAM")
        self.gpu, self.vram = Medida("GPU"), Medida("VRAM")
        self.nvidia = shutil.which("nvidia-smi")
        for m in [self.cpu, self.gpu, self.vram, self.ram] if self.nvidia else [self.cpu, self.ram]:
            self.pack_start(m, False, False, 0)
        self.antes = tiempos_cpu()
        self.cpu.poner(0, "…")
        self.viva = True
        self.connect("destroy", self.parar)
        GLib.timeout_add(400, lambda: self.medir() and False)
        GLib.timeout_add_seconds(cada, self.medir)

    def parar(self, _):
        self.viva = False

    def medir(self):
        if not self.viva:
            return False
        total, libre = tiempos_cpu()
        dt, dl = total - self.antes[0], libre - self.antes[1]
        if dt > 0:
            uso = 1 - dl / dt
            self.cpu.poner(uso, f"{round(uso * 100)} %")
        self.antes = total, libre
        usada, toda = medir_memoria()
        self.ram.poner(usada / toda, gigas(usada))
        if self.nvidia:
            en_hilo(lambda: leer("nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total",
                                 "--format=csv,noheader,nounits"), self.pintar_gpu)
        return True

    def pintar_gpu(self, t):
        try:
            uso, usada, total = (int(x) for x in t.splitlines()[0].split(","))
        except (ValueError, IndexError):
            return
        if self.viva:
            self.gpu.poner(uso / 100, f"{uso} %")
            self.vram.poner(usada / total, gigas(usada * 1024))


class Ventana(Gtk.ApplicationWindow):
    """Ventana flotante con el tema de la pantalla con foco; energia.py la usa.
    Va en la capa superior para verse también sobre una pantalla completa."""

    def __init__(self, app, nombre):
        super().__init__(application=app)
        # Fondo transparente: el panel redondeado lo dibuja la CSS.
        visual = self.get_screen().get_rgba_visual()
        if visual:
            self.set_visual(visual)
        self.set_app_paintable(True)

        GtkLayerShell.init_for_window(self)
        GtkLayerShell.set_namespace(self, nombre)
        GtkLayerShell.set_layer(self, GtkLayerShell.Layer.OVERLAY)
        GtkLayerShell.set_keyboard_mode(self, GtkLayerShell.KeyboardMode.ON_DEMAND)
        self.elegir_pantalla()

        self.connect("key-press-event", self.tecla)
        self.connect("focus-out-event", self.sin_foco)

    def elegir_pantalla(self):
        """Pantalla con foco según niri; GTK 3 no conoce los conectores."""
        try:
            o = json.loads(leer("niri", "msg", "--json", "focused-output"))["logical"]
        except (ValueError, KeyError, TypeError):
            return
        if o["height"] > o["width"]:
            self.get_style_context().add_class("deriva")
        d = Gdk.Display.get_default()
        m = d.get_monitor_at_point(o["x"] + o["width"] // 2, o["y"] + o["height"] // 2)
        if m:
            GtkLayerShell.set_monitor(self, m)

    def sin_foco(self, *_):
        """Se oculta ya, pero el proceso espera un momento: si el clic ha sido
        en la campana, la segunda llamada lo encuentra vivo y no lo reabre."""
        self.hide()
        GLib.timeout_add(700, lambda: self.close() and False)
        return False

    def tecla(self, _, e):
        if e.keyval == Gdk.KEY_Escape:
            self.close()
            return True
        return False


class Panel(Ventana):
    def __init__(self, app):
        super().__init__(app, "dotmesh-panel")
        self.set_size_request(440, -1)
        for borde in (GtkLayerShell.Edge.TOP, GtkLayerShell.Edge.RIGHT):
            GtkLayerShell.set_anchor(self, borde, True)
            GtkLayerShell.set_margin(self, borde, 12)

        self.cuerpo = caja(True, 18)
        self.cuerpo.get_style_context().add_class("panel")
        self.add(self.cuerpo)
        self.conexiones()
        self.niveles()
        self.musica()
        self.cuerpo.pack_start(Medidas(2), False, False, 0)
        self.lista_avisos()
        self.show_all()
        self.set_focus(None)     # sin marca de foco hasta que se use el tabulador
        self.pintar_musica()

    def conexiones(self):
        def si(x): return "on" if x else "off"

        def luz(x):
            lanzar(*LUZ) if x else leer("pkill", "-x", "-u", str(os.getuid()), "wlsunset")

        def silencio(_):
            leer(os.path.expanduser("~/.config/waybar/avisos.sh"), "toggle")

        def despierto(x):
            if x:
                lanzar("systemd-inhibit", "--what=idle", "--who=dotmesh",
                       "--why=Mantener activo", "sleep", "infinity")
            else:
                leer("pkill", "-f", "-u", str(os.getuid()), DESPIERTO)

        teclas = [
            Tecla("󰤨", "Wi-Fi", estado_wifi, lambda x: leer("nmcli", "radio", "wifi", si(x))),
            Tecla("󰂯", "Bluetooth", estado_bluetooth, lambda x: leer("bluetoothctl", "power", si(x))),
            Tecla("󰂛", "No molestar", estado_silencio, silencio),
        ]
        if shutil.which("wlsunset"):
            teclas.append(Tecla("󰖔", "Luz nocturna", estado_luz, luz))
        if shutil.which("swayidle"):
            teclas.append(Tecla("󰅶", "Mantener activo", estado_despierto, despierto, largo=26))
        rejilla = Gtk.Grid(column_spacing=10, row_spacing=10, column_homogeneous=True)
        for i, t in enumerate(teclas):
            t.set_hexpand(True)
            # La última ocupa la fila entera si el número es impar.
            sola = i % 2 == 0 and i == len(teclas) - 1
            rejilla.attach(t, i % 2, i // 2, 2 if sola else 1, 1)
        self.cuerpo.pack_start(rejilla, False, False, 0)

    def niveles(self):
        self.cuerpo.pack_start(caja(
            True, 6,
            Nivel("@DEFAULT_AUDIO_SINK@", "Volumen", "󰕾󰝟"),
            Nivel("@DEFAULT_AUDIO_SOURCE@", "Micrófono", "󰍬󰍭")), False, False, 0)

    def musica(self):
        self.pista, self.artista = texto("", "fuerte"), texto("", "sub")
        self.pausa = icono("󰐊")
        datos = caja(True, 0, self.pista, self.artista)
        self.tarjeta = caja(False, 6)
        self.tarjeta.get_style_context().add_class("tarjeta")
        self.tarjeta.pack_start(datos, True, True, 0)
        for glifo, nombre, orden in ((icono("󰒮"), "Anterior", "previous"),
                                     (self.pausa, "Reproducir o pausar", "play-pause"),
                                     (icono("󰒭"), "Siguiente", "next")):
            b = nombrar(Gtk.Button(valign=Gtk.Align.CENTER), nombre)
            b.add(glifo)
            b.connect("clicked", lambda _, o=orden: (
                leer("playerctl", o), GLib.timeout_add(300, lambda: self.pintar_musica() and False)))
            self.tarjeta.pack_start(b, False, False, 0)
        self.cuerpo.pack_start(self.tarjeta, False, False, 0)

    def pintar_musica(self):
        def pintar(t):
            estado, titulo, artista = (t.split("\t") + ["", "", ""])[:3]
            self.pista.set_text(titulo)
            self.artista.set_text(artista)
            self.artista.set_visible(bool(artista))
            self.pausa.set_text("󰏤" if estado == "Playing" else "󰐊")
            self.tarjeta.set_visible(bool(titulo))
        if not self.pista.get_text():
            self.tarjeta.hide()
        en_hilo(lambda: leer("playerctl", "metadata", "-f",
                             "{{status}}\t{{title}}\t{{artist}}"), pintar)

    def lista_avisos(self):
        borrar = Gtk.Button(label="Borrar todo")
        borrar.connect("clicked", self.borrar)
        cabecera = caja(False, 0)
        cabecera.pack_start(texto("Avisos", "titulo"), True, True, 0)
        cabecera.pack_start(borrar, False, False, 0)
        self.borrador = borrar
        self.lista = caja(True, 8)
        rollo = self.rollo = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER)
        rollo.add(self.lista)
        self.cuerpo.pack_start(caja(True, 10, cabecera, rollo), False, False, 0)
        self.avisos = avisos()
        self.pintar_avisos()

    def pintar_avisos(self):
        for h in self.lista.get_children():
            h.destroy()
        for a in self.avisos:
            # El cuerpo de un aviso puede traer marcado; aquí va como texto.
            cuerpo = re.sub(r"<[^>]+>", "", a.get("body") or "").replace("\n", " ")
            origen = "" if a.get("app-name") in (None, "", "notify-send") else a["app-name"]
            filas = [texto(a.get("summary") or "Aviso", "fuerte")]
            filas += [texto(t, "sub") for t in (cuerpo, origen) if t]
            t = caja(True, 1, *filas)
            t.get_style_context().add_class("tarjeta")
            self.lista.pack_start(t, False, False, 0)
        if not self.avisos:
            vacio = texto("No hay avisos", "sub", xalign=0.5)
            vacio.set_margin_top(14)
            vacio.set_margin_bottom(14)
            self.lista.pack_start(vacio, False, False, 0)
        self.borrador.set_sensitive(bool(self.avisos))
        self.lista.show_all()
        # Alto justo para la lista, con tope; a partir de ahí, se desplaza.
        self.rollo.set_min_content_height(min(ALTO_AVISOS, self.lista.get_preferred_height()[1]))

    def borrar(self, _):
        tope = max(a["id"] for a in self.avisos)
        with open(LIMPIO, "w") as f:
            f.write(f"{leer('pgrep', '-o', '-x', 'mako')} {tope}\n")
        self.avisos = []
        self.pintar_avisos()
        self.resize(1, 1)


class App(Gtk.Application):
    def __init__(self, nombre, ventana):
        super().__init__(application_id=nombre)
        self.ventana, self.panel = ventana, None

    def do_activate(self):
        if self.panel:          # segunda llamada: cierra
            self.quit()
            return
        css = Gtk.CssProvider()
        css.load_from_path(os.path.join(AQUI, "panel.css"))
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER)
        self.panel = self.ventana(self)
        self.panel.connect("destroy", lambda _: self.quit())


if __name__ == "__main__":
    sys.exit(App("com.dotmesh.panel", Panel).run([]))
