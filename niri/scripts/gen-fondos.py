#!/usr/bin/env python3
"""Genera los fondos del escritorio niri (docs/DESIGN.md, «Escritorio niri»).

  reflejo  Sol sobre un mar de código: cada trazo del agua mide lo que una
           palabra del fichero de Python que se le pase con --codigo.
  deriva   Modelo de deriva y difusión: las trayectorias acumulan evidencia
           hasta cruzar el umbral, que hace de horizonte; la montaña es la
           densidad de los tiempos de decisión. Semilla fija.

Escribe cada fondo a la resolución exacta de las dos pantallas: 6144x3456
(Samsung, -h) y 2560x2880 (LG, -v). Las imágenes están versionadas; solo hace
falta regenerarlas si cambia el dibujo. Sin --codigo, reflejo usa este mismo
fichero; el mar versionado sale de un módulo de otro repositorio.

Dependencias: apt install python3-cairo python3-pil

Uso: gen-fondos.py [--codigo FICHERO.py] [reflejo|deriva ...]
"""
import argparse,math,os,random,tokenize
import cairo
from PIL import Image,ImageChops,ImageFilter

DESTINO=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','.local','share','backgrounds')
CODIGO=os.path.abspath(__file__)
TAMANOS={'h':(6144,3456),'v':(2560,2880)}

def hx(h,a=1): h=h.lstrip('#');return tuple(int(h[i:i+2],16)/255 for i in(0,2,4))+(a,)
def mix(stops,t):
    t=max(0,min(1,t))
    for (p,a),(q,b) in zip(stops,stops[1:]):
        if t<=q: k=(t-p)/(q-p) if q>p else 0; return tuple(a[i]+(b[i]-a[i])*k for i in range(3))
    return stops[-1][1][:3]
def st(*xs): return [(p,hx(c)) for p,c in xs]
def surf(W,H): s=cairo.ImageSurface(cairo.FORMAT_ARGB32,W,H);return s,cairo.Context(s)
def lin(c,x0,y0,x1,y1,stops):
    g=cairo.LinearGradient(x0,y0,x1,y1)
    for p,k in stops:g.add_color_stop_rgba(p,*k)
    c.set_source(g)
def rad(c,x,y,r,stops):
    g=cairo.RadialGradient(x,y,0,x,y,r)
    for p,k in stops:g.add_color_stop_rgba(p,*k)
    c.set_source(g)
def pil(s): return Image.frombuffer('RGBA',(s.get_width(),s.get_height()),bytes(s.get_data()),'raw','BGRA',s.get_stride(),1)
def out(im,n):
    im=im.convert('RGB'); no=Image.effect_noise(im.size,3).convert('L')   # tramado: evita bandas
    no=Image.merge('RGB',(no,)*3); im=ImageChops.add(im,no,1,-128)
    im.save(n,quality=90,subsampling=0); print('  ok ',n)
def glow(base,layer,r,k=1.0):
    b=layer.filter(ImageFilter.GaussianBlur(r)); 
    prem=Image.new('RGB',b.size); prem.paste(b.convert('RGB'),mask=b.split()[3]); return ImageChops.screen(base.convert('RGB'),prem.point(lambda v:min(255,int(v*k))))
# 1 deriva: modelo de deriva y difusion
def deriva(W,H,n):
    s,c=surf(W,H); u=H/1800; top=H*.36; x0=W*.07; y0=H*.80
    lin(c,0,0,0,H,[(0,hx('#06141c')),(.36,hx('#0d2f38')),(.37,hx('#0a242d')),(1,hx('#050e14'))]);c.paint()
    rad(c,W*.60,top,W*.42,[(0,hx('#ff7a3c',.38)),(.45,hx('#c8486a',.14)),(1,hx('#c8486a',0))]);c.rectangle(0,0,W,top);c.fill()
    rad(c,W*.60,top,W*.40,[(0,hx('#ff7a3c',.13)),(1,hx('#ff7a3c',0))]);c.rectangle(0,top,W,H);c.fill()
    R=random.Random(1717);L,d=surf(W,H);d.set_line_join(cairo.LINE_JOIN_ROUND);d.set_line_cap(cairo.LINE_CAP_ROUND)
    col=st((0,'#1f8f93'),(.3,'#4fc0b4'),(.55,'#f2b36a'),(.8,'#ff7f45'),(1,'#e8577a'));hits=[]
    dt=W/420
    for i in range(230):
        v=R.gauss(1.0,.30);x,y=x0,y0;pts=[(x,y)];sig=9.5*u
        slope=(y0-top)/(W*.52)
        while x<W+20 and y>top:
            x+=dt; y+=-slope*v*dt+R.gauss(0,sig); pts.append((x,y))
        if y<=top:
            a,b=pts[-2],pts[-1];t=(a[1]-top)/(a[1]-b[1]);pts[-1]=(a[0]+(b[0]-a[0])*t,top);hits.append(pts[-1][0])
        strong=i%23==0
        lin(d,x0,0,W,0,[(p,k[:3]+((.95 if strong else .30),)) for p,k in col]);d.set_line_width((2.6 if strong else 1.3)*u)
        d.move_to(*pts[0])
        for p,q in zip(pts[1:],pts[2:]): d.curve_to(p[0],p[1],p[0],p[1],(p[0]+q[0])/2,(p[1]+q[1])/2)
        d.line_to(*pts[-1]);d.stroke()
    # densidad de tiempos de decision sobre el umbral
    bw=W*.022;xs=[W*i/400 for i in range(401)];den=[sum(math.exp(-.5*((x-h)/bw)**2) for h in hits) for x in xs];m=max(den);hh=H*.20
    for k,(sc,al) in enumerate(((1,.9),)):
        c.move_to(0,top)
        for x,v in zip(xs,den):c.line_to(x,top-v/m*hh*sc)
        c.line_to(W,top);c.close_path();lin(c,0,top-hh,0,top,[(0,hx('#ffd9a0',al)),(.45,hx('#ff8a4c',al)),(1,hx('#b63d62',.55))]);c.fill()
    lin(c,0,0,W,0,[(0,hx('#4fc0b4',.0)),(.2,hx('#4fc0b4',.45)),(.6,hx('#ffd9a0',.95)),(1,hx('#ff7f45',.25))]);c.rectangle(0,top-1*u,W,2*u);c.fill()
    for x in hits: d.set_source_rgba(*hx('#ffe3bb',.9));d.arc(x,top,3*u,0,7);d.fill()
    d.set_source_rgba(*hx('#d8f3ee'));d.arc(x0,y0,8*u,0,7);d.fill()
    im=pil(s).convert('RGB');l=pil(L);im=glow(im,l,16*u,.9);im.paste(l.convert('RGB'),mask=l.split()[3]);out(im,n)
# 2 reflejo: el sol sobre un mar de codigo
def tokens():
    f=CODIGO;rows={}
    for t in tokenize.generate_tokens(open(f).readline):
        if t.type in(tokenize.NAME,tokenize.NUMBER,tokenize.STRING,tokenize.OP,tokenize.COMMENT) and t.start[0]==t.end[0]: rows.setdefault(t.start[0],[]).append((t.start[1],t.end[1],t.type))
    r=[]
    for k in sorted(rows):
        z=[]
        for a,b,ty in rows[k]:
            if z and (a-z[-1][1])<1: z[-1][1]=b
            else: z.append([a,b])
        r.append(z)
    return [z for z in r if len(z)>1]
def reflejo(W,H,n):
    s,c=surf(W,H);u=H/1800;hz=H*.52;sx=W*(.66 if W>H else .5);sr=H*.185
    lin(c,0,0,0,hz,[(0,hx('#07232e')),(.40,hx('#14505a')),(.72,hx('#7a7f72')),(.90,hx('#ee9a5e')),(1,hx('#ff8648'))]);c.rectangle(0,0,W,hz);c.fill()
    rad(c,sx,hz,W*.5,[(0,hx('#ffc27a',.55)),(.5,hx('#ff8648',.16)),(1,hx('#ff8648',0))]);c.rectangle(0,0,W,hz);c.fill()
    c.save();c.rectangle(0,0,W,hz);c.clip();c.arc(sx,hz-sr*.18,sr,0,7);lin(c,0,hz-sr*1.2,0,hz,[(0,hx('#fff0cf')),(.6,hx('#ffcf87')),(1,hx('#ff9a55'))]);c.fill();c.restore()
    lin(c,0,hz,0,H,[(0,hx('#12444d')),(.25,hx('#0b2d37')),(1,hx('#05131a'))]);c.rectangle(0,hz,W,H);c.fill()
    T=tokens()[20:];y=hz+7*u;i=0;warm=st((0,'#ffe2ae'),(.25,'#ffb066'),(.6,'#f0703f'),(1,'#b0415c'));cool=hx('#5fb8b4')
    while y<H+20*u:
        t=(y-hz)/(H-hz);h=(3+15*t)*u;cw=(5.5+13*t)*u;x=-((i*733)%90)*cw*.3
        while x<W:
            for a,b in T[i%len(T)]:
                xa,xb=x+a*cw,x+b*cw-cw*.35
                if xb<0 or xa>W: continue
                m=(xa+xb)/2;spread=sr*(.72+.75*t);g=math.exp(-.5*((m-sx)/spread)**2);al=.10+.14*(1-t)
                k=warm and mix(warm,t);r=[cool[j]+(k[j]-cool[j])*min(1,g*1.8) for j in range(3)]
                c.set_source_rgba(*r,min(1,al+g*(.95-.25*t)));rr=h/2;xb=max(xb,xa+h)
                c.new_sub_path();c.arc(xb-rr,y+rr,rr,-math.pi/2,math.pi/2);c.arc(xa+rr,y+rr,rr,math.pi/2,3*math.pi/2);c.close_path();c.fill()
            x+=(max(b for a,b in T[i%len(T)])+6)*cw;i+=1
        y+=h*2.05+2*u
    out(pil(s),n)
if __name__=='__main__':
    p=argparse.ArgumentParser(description='Genera los fondos del escritorio niri')
    p.add_argument('--codigo',default=CODIGO); p.add_argument('--destino',default=DESTINO)
    p.add_argument('fondos',nargs='*',metavar='reflejo|deriva')
    o=p.parse_args(); CODIGO=os.path.expanduser(o.codigo); F={'reflejo':reflejo,'deriva':deriva}
    for f in o.fondos or F:
        if f not in F: p.error(f'fondo desconocido: {f}')
        for k,(w,h) in TAMANOS.items(): F[f](w,h,os.path.join(o.destino,f'{f}-{k}.jpg'))
