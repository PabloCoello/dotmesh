#!/usr/bin/python3
"""Menú de sesión del escritorio niri (docs/DESIGN.md, «Escritorio niri»).

Bloquear, suspender, cerrar sesión, reiniciar y apagar. Se maneja con el ratón,
con las flechas e Intro o con la letra de cada opción. Las tres últimas cierran
las ventanas, así que piden una segunda pulsación. Escape, un clic fuera o una
segunda llamada lo cierran.

Comparte ventana, tema y dependencias con panel.py.
"""
import os
import sys

sys.dont_write_bytecode = True      # panel/ es una carpeta del repositorio
from panel import App, Gdk, GLib, Gtk, Ventana, caja, lanzar, texto  # noqa: E402

ESPERA = 4000   # milisegundos para confirmar

# letra, icono, nombre, orden, pide confirmación
OPCIONES = [
    ("L", "󰌾", "Bloquear", [os.path.expanduser("~/.config/niri/bloqueo.sh")], False),
    ("S", "󰖔", "Suspender", ["systemctl", "suspend"], False),
    ("E", "󰍃", "Cerrar sesión", ["niri", "msg", "action", "quit", "--skip-confirmation"], True),
    ("R", "󰜉", "Reiniciar", ["systemctl", "reboot"], True),
    ("P", "󰐥", "Apagar", ["systemctl", "poweroff"], True),
]


class Opcion(Gtk.Button):
    def __init__(self, ventana, letra, glifo, nombre, orden, confirmar):
        super().__init__()
        self.ventana, self.letra, self.nombre = ventana, letra, nombre
        self.orden, self.confirmar, self.armada = orden, confirmar, 0
        dibujo = texto(glifo, "glifo", xalign=0.5)
        self.titulo = texto(nombre, "fuerte", xalign=0.5)
        self.pie = texto(letra, "sub", xalign=0.5)
        self.add(caja(True, 6, dibujo, self.titulo, self.pie))
        self.set_size_request(136, -1)
        self.get_style_context().add_class("opcion")
        self.connect("clicked", self.pulsar)
        self.connect("focus-out-event", lambda *_: self.desarmar() and False)

    def pulsar(self, _=None):
        if self.confirmar and not self.armada:
            self.grab_focus()
            self.titulo.set_text(f"¿{self.nombre}?")
            self.pie.set_text("Pulsa otra vez")
            self.armada = GLib.timeout_add(ESPERA, self.desarmar)
            return
        lanzar(*self.orden)
        self.ventana.close()

    def desarmar(self):
        if self.armada:
            GLib.source_remove(self.armada)
            self.armada = 0
            self.titulo.set_text(self.nombre)
            self.pie.set_text(self.letra)
        return False


class Energia(Ventana):
    def __init__(self, app):
        super().__init__(app, "dotmesh-energia")
        self.apretada = None
        self.connect("key-release-event", self.soltar)
        fila = caja(False, 12)
        fila.get_style_context().add_class("panel")
        self.opciones = {}
        for datos in OPCIONES:
            o = self.opciones[datos[0]] = Opcion(self, *datos)
            fila.pack_start(o, True, True, 0)
        self.add(fila)
        self.show_all()
        self.opciones["L"].grab_focus()

    def soltar(self, *_):
        self.apretada = None
        return False

    def tecla(self, w, e):
        # Mantener una tecla la repite: sin esto, confirmaría la opción sola.
        if e.keyval == self.apretada:
            return True
        self.apretada = e.keyval
        o = self.opciones.get((Gdk.keyval_name(e.keyval) or "").upper())
        if o and not e.state & (Gdk.ModifierType.CONTROL_MASK | Gdk.ModifierType.MOD1_MASK):
            o.pulsar()
            return True
        return super().tecla(w, e)


if __name__ == "__main__":
    sys.exit(App("com.dotmesh.energia", Energia).run([]))
