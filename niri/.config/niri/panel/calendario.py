#!/usr/bin/python3
"""Reloj y calendario del escritorio niri (docs/DESIGN.md, «Escritorio niri»).

Hora, fecha y mes; la rueda, los botones o RePág y AvPág cambian de mes, e
Inicio vuelve a hoy. Si hay algún calendario conectado, añade las citas de hoy
o del día que se pulse. Escape, un clic fuera o una segunda llamada lo cierran.

Las citas se leen del servicio de calendarios de GNOME (evolution-data-server),
que las sincroniza con las cuentas en línea del sistema. Aquí solo se consultan.

Comparte ventana, tema y dependencias con panel.py.
Opcional, para las citas: apt install gir1.2-ecal-2.0
"""
import calendar
import datetime as dt
import sys

import gi

sys.dont_write_bytecode = True      # panel/ es una carpeta del repositorio
from panel import (App, Gdk, GLib, Gtk, GtkLayerShell, Ventana,  # noqa: E402
                   caja, en_hilo, nombrar, texto)

try:
    gi.require_version("ECal", "2.0")
    gi.require_version("EDataServer", "1.2")
    from gi.repository import ECal, EDataServer
except (ImportError, ValueError):
    ECal = None

DIAS = "lunes martes miércoles jueves viernes sábado domingo".split()
MESES = ("enero febrero marzo abril mayo junio julio agosto septiembre "
         "octubre noviembre diciembre").split()
MAX_CITAS = 6
SIN_ESPERA = 0xFFFFFFFF     # abre el calendario con lo ya sincronizado, sin esperar a la red


def fecha_larga(d):
    return f"{DIAS[d.weekday()]}, {d.day} de {MESES[d.month - 1]}"


def duracion(minutos):
    h, m = divmod(minutos, 60)
    horas = f"{h} hora{'s' if h > 1 else ''}" if h else ""
    return " y ".join(t for t in (horas, f"{m} minuto{'s' if m > 1 else ''}" if m else "") if t)


# Citas --------------------------------------------------------------------

def calendarios():
    """Calendarios activos y abiertos; lista vacía si no hay o falta la pieza."""
    if not ECal:
        return []
    abiertos = []
    try:
        registro = EDataServer.SourceRegistry.new_sync(None)
    except GLib.Error:
        return []
    for fuente in registro.list_enabled(EDataServer.SOURCE_EXTENSION_CALENDAR):
        if not fuente.get_extension(EDataServer.SOURCE_EXTENSION_CALENDAR).get_selected():
            continue
        try:
            cliente = ECal.Client.connect_sync(fuente, ECal.ClientSourceType.EVENTS,
                                               SIN_ESPERA, None)
        except GLib.Error:
            continue        # un calendario que no abre no oculta los demás
        cliente.set_default_timezone(ECal.util_get_system_timezone())
        abiertos.append(cliente)
    return abiertos


def citas(abiertos, dia):
    """Citas del día como (hora o None, título, minutos), repeticiones incluidas."""
    zona = ECal.util_get_system_timezone()
    un_dia = dt.timedelta(days=1)
    desde, hasta = (int(dt.datetime.combine(d, dt.time()).timestamp())
                    for d in (dia, dia + un_dia))
    lista = []

    def anotar(cita, inicio, fin, *_):
        titulo = cita.get_summary() or "Sin título"
        if inicio.is_date():
            a, b = (dt.date(t.get_year(), t.get_month(), t.get_day()) for t in (inicio, fin))
            if a <= dia < max(b, a + un_dia):
                lista.append((None, titulo, 0))
        else:
            a = inicio.as_timet_with_zone(inicio.get_timezone() or zona)
            b = fin.as_timet_with_zone(fin.get_timezone() or zona)
            if desde <= a < hasta or a < desde < b:
                lista.append((dt.datetime.fromtimestamp(a), titulo, (b - a) // 60))
        return True

    # El servicio sitúa los días enteros en UTC y los desplaza respecto a la hora
    # local: se le pide un día de margen por cada lado y se filtra aquí.
    for cliente in abiertos:
        try:
            cliente.generate_instances_sync(desde - 86400, hasta + 86400, None, anotar)
        except GLib.Error:
            continue
    # Dos cuentas pueden traer el mismo calendario (festivos): cada cita, una vez.
    return sorted(set(lista), key=lambda c: (c[0] is not None, c[0] or 0, c[1]))


# Interfaz -----------------------------------------------------------------

class Calendario(Ventana):
    def __init__(self, app):
        super().__init__(app, "dotmesh-calendario")
        self.set_size_request(440, -1)
        GtkLayerShell.set_anchor(self, GtkLayerShell.Edge.TOP, True)
        GtkLayerShell.set_margin(self, GtkLayerShell.Edge.TOP, 12)

        self.hoy = self.dia = dt.date.today()
        self.mes = self.hoy.replace(day=1)
        self.calendarios = []

        self.hora, self.fecha = texto("", "reloj"), texto("", "fecha")
        self.nombre_mes = texto("", "titulo")
        cabecera = caja(False, 0)
        cabecera.pack_start(self.nombre_mes, True, True, 0)
        for glifo, nombre, paso in (("󰅁", "Mes anterior", -1), ("󰅂", "Mes siguiente", 1)):
            b = nombrar(Gtk.Button(label=glifo), nombre)
            b.connect("clicked", lambda _, p=paso: self.mover(p))
            cabecera.pack_start(b, False, False, 0)
        self.rejilla = Gtk.Grid(column_homogeneous=True, column_spacing=2, row_spacing=2)
        self.titulo_citas = texto("", "titulo")
        self.lista = caja(True, 14)
        self.agenda = caja(True, 14, self.titulo_citas, self.lista)

        cuerpo = caja(True, 24, caja(True, 6, self.hora, self.fecha),
                      caja(True, 10, cabecera, self.rejilla), self.agenda)
        cuerpo.get_style_context().add_class("panel")
        cuerpo.get_style_context().add_class("calendario")
        self.add(cuerpo)

        self.add_events(Gdk.EventMask.SCROLL_MASK)
        self.connect("scroll-event", self.rueda)
        self.pintar_hora()
        self.pintar_mes()
        self.show_all()
        self.agenda.hide()
        self.set_focus(None)
        GLib.timeout_add_seconds(1, self.pintar_hora)
        en_hilo(calendarios, self.conectar)

    def pintar_hora(self):
        ahora = dt.datetime.now()
        self.hora.set_text(ahora.strftime("%H:%M"))
        self.fecha.set_text(fecha_larga(ahora))
        if ahora.date() != self.hoy:        # abierto al pasar la medianoche
            self.hoy = ahora.date()
            self.ir_a_hoy()
        return True

    def pintar_mes(self):
        for h in self.rejilla.get_children():
            h.destroy()
        nombre = MESES[self.mes.month - 1].capitalize()
        self.nombre_mes.set_text(f"{nombre} de {self.mes.year}")
        for i, letra in enumerate("LMXJVSD"):
            self.rejilla.attach(texto(letra, "sub", xalign=0.5), i, 0, 1, 1)
        # Siempre seis semanas: la ventana no cambia de alto al pasar de mes.
        dias = list(calendar.Calendar().itermonthdays(self.mes.year, self.mes.month))
        for i, n in enumerate(dias + [0] * (42 - len(dias))):
            if n:
                d = self.mes.replace(day=n)
                if self.calendarios:
                    celda = Gtk.Button(label=str(n))
                    celda.connect("clicked", lambda _, d=d: self.elegir(d))
                else:
                    celda = texto(str(n), xalign=0.5)
                c = celda.get_style_context()
                if d == self.hoy:
                    c.add_class("hoy")
                elif self.calendarios and d == self.dia:
                    c.add_class("elegido")
            else:
                celda = texto("")
                c = celda.get_style_context()
            c.add_class("dia")
            celda.set_halign(Gtk.Align.CENTER)      # hoy es un círculo, no una píldora
            self.rejilla.attach(celda, i % 7, 1 + i // 7, 1, 1)
        self.rejilla.show_all()

    def mover(self, paso):
        m = self.mes.year * 12 + self.mes.month - 1 + paso
        self.mes = dt.date(m // 12, m % 12 + 1, 1)
        self.pintar_mes()

    def ir_a_hoy(self):
        self.mes = self.hoy.replace(day=1)
        self.elegir(self.hoy)

    def rueda(self, _, e):
        paso = {Gdk.ScrollDirection.UP: -1, Gdk.ScrollDirection.DOWN: 1}.get(e.direction)
        if paso:
            self.mover(paso)
        return bool(paso)

    def tecla(self, w, e):
        paso = {Gdk.KEY_Page_Up: -1, Gdk.KEY_Page_Down: 1}.get(e.keyval)
        if paso:
            self.mover(paso)
        elif e.keyval == Gdk.KEY_Home:
            self.ir_a_hoy()
        else:
            return super().tecla(w, e)
        return True

    def conectar(self, abiertos):
        self.calendarios = abiertos
        if abiertos:
            self.elegir(self.dia)

    def elegir(self, dia):
        self.dia = dia
        self.pintar_mes()
        if self.calendarios:
            en_hilo(lambda: citas(self.calendarios, dia), lambda r: self.pintar_citas(dia, r))

    def pintar_citas(self, dia, lista):
        if dia != self.dia:         # ya se ha pulsado otro día
            return
        self.titulo_citas.set_text("Hoy" if dia == self.hoy else fecha_larga(dia).capitalize())
        for h in self.lista.get_children():
            h.destroy()
        for hora, titulo, minutos in lista[:MAX_CITAS]:
            marca = Gtk.Box()
            marca.get_style_context().add_class("marca")
            detalle = duracion(minutos) if hora else "Todo el día"
            datos = caja(True, 0, texto(titulo), *([texto(detalle, "sub")] if detalle else []))
            fila = caja(False, 12, marca, texto(hora.strftime("%H:%M") if hora else "", "fuerte",
                                                width_chars=5, yalign=0), datos)
            self.lista.pack_start(fila, False, False, 0)
        resto = len(lista) - MAX_CITAS
        if not lista or resto > 0:
            self.lista.pack_start(texto(f"Y {resto} más" if lista else "No hay citas", "sub"),
                                  False, False, 0)
        self.agenda.show_all()
        self.resize(1, 1)


if __name__ == "__main__":
    sys.exit(App("com.dotmesh.calendario", Calendario).run([]))
