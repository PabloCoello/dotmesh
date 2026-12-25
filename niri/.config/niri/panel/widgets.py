#!/usr/bin/python3
"""Widgets sobre el fondo de pantalla (docs/DESIGN.md, «Escritorio niri»).

Reloj y commits de los últimos siete días por hora del día en cada pantalla, y
el uso del equipo en las verticales. Quedan por debajo de las ventanas, no
reciben el teclado y siguen a las pantallas que se conectan o se quitan.

Lo arranca niri al iniciar la sesión. Ejecutarlo de nuevo no abre otro: vuelve
a colocar los widgets y a contar los commits.

Los commits son los del autor configurado en cada repositorio de
~/Documentos/GitHub, o de la carpeta que diga DOTMESH_REPOS. Solo se leen la
hora y el asunto, y nada sale del equipo.

Comparte tema y dependencias con panel.py.
"""
import datetime as dt
import glob
import math
import os
import sys

sys.dont_write_bytecode = True      # panel/ es una carpeta del repositorio
from panel import (AQUI, Gdk, GLib, Gtk, GtkLayerShell, Medidas, Pango,  # noqa: E402
                   caja, en_hilo, fecha_larga, leer, nombrar, texto)

REPOS = os.path.expanduser(os.environ.get("DOTMESH_REPOS") or "~/Documentos/GitHub")
SESION = os.environ.get("XDG_RUNTIME_DIR") or GLib.get_user_cache_dir()
DIAS_COMMITS = 7
CADA_COMMITS = 600          # segundos entre recuentos
CADA_MEDIDAS = 10
MARGEN, HUECO = 40, 20      # al borde de la pantalla y entre tarjetas
ANCHO, ALTO = 400, 168      # de cada tarjeta
CURVA = (358, 72)
SUAVIZADO = 0.7             # horas; ancho de la campana de cada commit
BORDE = GtkLayerShell.Edge
COLORES = {"reflejo": ("#FFD08A", "#FF9A5C", "#F27482"),
           "deriva": ("#4FD1C0", "#FFC06E", "#F58A86")}


# Commits ------------------------------------------------------------------

def horas_commits():
    """Hora del día (0 a 24) de cada commit propio reciente. None si no hay
    repositorios. Un commit repetido en varias copias, o reescrito por un
    rebase, conserva hora de autoría y asunto: cuenta una vez."""
    desde = dt.datetime.now().timestamp() - DIAS_COMMITS * 86400
    vistos, hay = set(), False
    for git in glob.glob(os.path.join(REPOS, "*", ".git")):
        repo = os.path.dirname(git)
        autor = leer("git", "-C", repo, "config", "user.email")
        if not autor:
            continue
        hay = True
        for linea in leer("git", "-C", repo, "log", "--branches", "--no-show-signature", "-F",
                          f"--author=<{autor}>", f"--since={DIAS_COMMITS}.days",
                          "--format=%at %s").splitlines():
            sello, _, asunto = linea.partition(" ")
            if sello.isdigit() and int(sello) >= desde:
                vistos.add((int(sello), asunto))
    if not hay:
        return None
    locales = [dt.datetime.fromtimestamp(s) for s, _ in vistos]
    return [t.hour + t.minute / 60 for t in locales]


def curva(horas, colores):
    """SVG con la densidad de commits a lo largo del día, al doble de tamaño
    para que se vea nítida en pantallas de escala 2. Las 0 h y las 24 h son el
    mismo instante, así que la distancia entre horas es circular."""
    ancho, alto = CURVA
    pasos = 144

    def densidad(h):
        total = 0
        for c in horas:
            d = abs(h - c)
            d = min(d, 24 - d)
            total += math.exp(-0.5 * (d / SUAVIZADO) ** 2)
        return total

    valores = [densidad(24 * i / pasos) for i in range(pasos + 1)]
    tope = max(valores) or 1
    puntos = " L".join(f"{ancho * i / pasos:.1f} {alto - 4 - (alto - 10) * v / tope:.1f}"
                       for i, v in enumerate(valores))
    a, b, c = colores
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{ancho * 2}" height="{alto * 2}" '
            f'viewBox="0 0 {ancho} {alto}"><defs><linearGradient id="g" gradientUnits="userSpaceOnUse" '
            f'x1="0" y1="0" x2="{ancho}" y2="0">'
            f'<stop offset="0" stop-color="{a}"/><stop offset=".55" stop-color="{b}"/>'
            f'<stop offset="1" stop-color="{c}"/></linearGradient></defs>'
            f'<path d="M{puntos} L{ancho} {alto} L0 {alto}Z" fill="url(#g)" fill-opacity=".34"/>'
            f'<path d="M{puntos}" fill="none" stroke="url(#g)" stroke-width="2.5" '
            f'stroke-linejoin="round"/></svg>')


# Interfaz -----------------------------------------------------------------

class Widget(Gtk.Window):
    """Superficie pegada al fondo de una pantalla, a la distancia que diga
    `sitio` ({borde: px}). No ocupa sitio ni recibe el teclado."""

    def __init__(self, monitor, tema, nombre, sitio):
        super().__init__()
        visual = self.get_screen().get_rgba_visual()
        if visual:
            self.set_visual(visual)
        self.set_app_paintable(True)
        self.get_style_context().add_class(tema)
        GtkLayerShell.init_for_window(self)
        GtkLayerShell.set_namespace(self, nombre)
        GtkLayerShell.set_layer(self, GtkLayerShell.Layer.BOTTOM)
        GtkLayerShell.set_keyboard_mode(self, GtkLayerShell.KeyboardMode.NONE)
        GtkLayerShell.set_exclusive_zone(self, -1)      # no la desplaza la barra
        GtkLayerShell.set_monitor(self, monitor)
        for borde, px in sitio.items():
            GtkLayerShell.set_anchor(self, borde, True)
            GtkLayerShell.set_margin(self, borde, round(px))


class Reloj(Widget):
    def __init__(self, monitor, tema, sitio, alto):
        super().__init__(monitor, tema, "dotmesh-reloj", sitio)
        self.hora = texto("", "suelto", "reloj")
        self.fecha = texto("", "suelto", "fecha")
        css = Gtk.CssProvider()
        css.load_from_data((f".reloj {{ font-size: {round(alto)}px; letter-spacing: {-alto * 0.045:.1f}px; "
                            f"margin: {-alto * 0.18:.0f}px 0 {-alto * 0.14:.0f}px; }}"
                            f".fecha {{ font-size: {round(alto * 0.19)}px; }}").encode())
        for e in (self.hora, self.fecha):
            e.set_ellipsize(Pango.EllipsizeMode.NONE)
            e.get_style_context().add_provider(css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)
        self.add(caja(True, round(alto * 0.02), self.hora, self.fecha))

    def pintar(self, ahora):
        self.hora.set_text(ahora.strftime("%H:%M"))
        self.fecha.set_text(fecha_larga(ahora))


class Commits(Widget):
    def __init__(self, monitor, tema, sitio):
        super().__init__(monitor, tema, "dotmesh-widget", sitio)
        self.tema, self.css = tema, None
        self.total = texto("", "cifra")
        self.leyenda = texto("", "sub", xalign=1)
        cabecera = caja(False, 8, self.total)
        cabecera.pack_end(self.leyenda, False, False, 0)
        self.grafica = nombrar(Gtk.Box(), "Commits por hora del día")
        self.grafica.set_size_request(*CURVA)
        self.grafica.get_style_context().add_class("grafica")
        eje = Gtk.Box(homogeneous=True)
        for i, h in enumerate((0, 6, 12, 18, 24)):
            eje.pack_start(texto(f"{h} h", "sub", xalign=i / 4), True, True, 0)
        cuerpo = caja(True, 6, cabecera, self.grafica, eje)
        cuerpo.get_style_context().add_class("widget")
        cuerpo.set_size_request(ANCHO, ALTO)
        self.add(cuerpo)

    def pintar(self, horas):
        n = len(horas)
        self.total.set_text(str(n))
        self.leyenda.set_text(f"{'commit' if n == 1 else 'commits'} en {DIAS_COMMITS} días")
        fichero = os.path.join(SESION, f"dotmesh-commits-{self.tema}.svg")
        with open(fichero, "w") as f:
            f.write(curva(horas, COLORES[self.tema]))
        css = Gtk.CssProvider()
        css.load_from_data(f'.grafica {{ background-image: url("{GLib.filename_to_uri(fichero)}"); }}'.encode())
        estilo = self.grafica.get_style_context()
        if self.css:
            estilo.remove_provider(self.css)
        estilo.add_provider(css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)
        self.css = css


class Equipo(Widget):
    def __init__(self, monitor, tema, sitio):
        super().__init__(monitor, tema, "dotmesh-widget", sitio)
        medidas = Medidas(CADA_MEDIDAS)
        medidas.set_valign(Gtk.Align.CENTER)
        cuerpo = Gtk.Box()
        cuerpo.pack_start(medidas, True, True, 0)
        cuerpo.get_style_context().add_class("widget")
        cuerpo.set_size_request(ANCHO, ALTO)
        self.add(cuerpo)


class Widgets(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="com.dotmesh.widgets")
        self.relojes, self.commits, self.todos = [], [], []
        self.horas, self.pendiente = None, 0

    def do_activate(self):
        if self.todos:
            self.colocar()
            self.contar()
            return
        self.hold()             # sigue vivo aunque se quede sin pantallas
        css = Gtk.CssProvider()
        css.load_from_path(os.path.join(AQUI, "panel.css"))
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER)
        pantalla = Gdk.Screen.get_default()
        pantalla.connect("monitors-changed", self.recolocar)
        pantalla.connect("size-changed", self.recolocar)
        self.colocar()
        self.minuto()
        self.contar()
        GLib.timeout_add_seconds(CADA_COMMITS, self.contar)

    def recolocar(self, *_):
        """Al conectar una pantalla llegan varias señales: se atiende la última."""
        if self.pendiente:
            GLib.source_remove(self.pendiente)
        self.pendiente = GLib.timeout_add(800, self.colocar)

    def colocar(self):
        self.pendiente = 0
        for w in self.todos:
            w.destroy()
        self.relojes, self.commits, self.todos = [], [], []
        d = Gdk.Display.get_default()
        for i in range(d.get_n_monitors()):
            m = d.get_monitor(i)
            g = m.get_geometry()
            if g.height > g.width:
                self.vertical(m, g)
            else:
                self.apaisada(m, g)
        for r in self.relojes:
            r.pintar(dt.datetime.now())
        self.todos = self.relojes + self.commits + self.todos
        for w in self.todos:
            w.show_all()
        self.pintar_commits()
        return False

    def apaisada(self, m, g):
        """Reflejo: el reloj en el cielo, sobre el sol, y los commits en el mar."""
        self.relojes.append(Reloj(m, "reflejo", {BORDE.LEFT: g.width * 0.71, BORDE.TOP: g.height * 0.095},
                                  g.height * 0.115))
        self.commits.append(Commits(m, "reflejo", {BORDE.RIGHT: MARGEN, BORDE.BOTTOM: MARGEN}))

    def vertical(self, m, g):
        """Deriva: todo abajo a la derecha, donde el fondo queda vacío."""
        izquierda = max(MARGEN, g.width - MARGEN - 2 * ANCHO - HUECO)
        abajo = g.height * 0.07
        self.relojes.append(Reloj(m, "deriva", {BORDE.LEFT: izquierda, BORDE.BOTTOM: abajo + ALTO + 48},
                                  g.height * 0.085))
        self.commits.append(Commits(m, "deriva", {BORDE.RIGHT: MARGEN, BORDE.BOTTOM: abajo}))
        self.todos.append(Equipo(m, "deriva", {BORDE.RIGHT: MARGEN + ANCHO + HUECO, BORDE.BOTTOM: abajo}))

    def minuto(self):
        ahora = dt.datetime.now()
        for r in self.relojes:
            r.pintar(ahora)
        GLib.timeout_add(int(60000 - (ahora.second * 1000 + ahora.microsecond / 1000)) + 50, self.minuto)
        return False

    def contar(self):
        en_hilo(horas_commits, self.contados)
        return True

    def contados(self, horas):
        self.horas = horas
        self.pintar_commits()

    def pintar_commits(self):
        for w in self.commits:
            w.set_visible(self.horas is not None)       # sin repositorios, sin tarjeta
            if self.horas is not None:
                w.pintar(self.horas)


if __name__ == "__main__":
    sys.exit(Widgets().run([]))
