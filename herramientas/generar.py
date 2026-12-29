#!/usr/bin/env python3
"""Convierte los dibujos de mascotas/ y los movimientos en los datos que usan la app y la web.

    python3 herramientas/generar.py            genera los datos
    python3 herramientas/generar.py --lamina X.png   además, una lámina con todos los cuadros

Solo usa Python, sin instalar nada.
"""
import json, struct, sys, zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
ANCHO, ALTO = 20, 16
CUADROS = {"corre": 4, "quieto": 2, "duerme": 2}


def leer(archivo):
    """Lee una mascota. El formato está explicado en README.md."""
    m = {"id": archivo.stem, "nombre": "", "animal": ""}
    colores, piezas, lineas, pieza = {}, {}, {}, None

    def error(n, texto):
        raise SystemExit(f"{archivo.name}, línea {n}: {texto}")

    for n, linea in enumerate(archivo.read_text(encoding="utf-8").splitlines(), 1):
        linea = linea.rstrip()
        if not linea:
            pieza = None
            continue
        if pieza is not None:
            if len(linea) != ANCHO:
                error(n, f"la fila mide {len(linea)} y tiene que medir {ANCHO}")
            for c in linea:
                if c != "." and c not in colores:
                    error(n, f"el color «{c}» no está definido")
            piezas[pieza][1].append(linea)
            continue
        clave, _, resto = linea.partition(" ")
        if clave in ("nombre", "animal"):
            m[clave] = resto
        elif clave == "color":
            letra, valor = resto.split()
            colores[letra] = valor.lstrip("#").upper()
        elif clave == "pieza":
            pieza, fila = resto.split()
            piezas[pieza] = (int(fila), [])
        elif clave in CUADROS or clave == "salto":
            lineas[clave] = (n, resto.split())
        else:
            error(n, f"no entiendo «{clave}»")
    if len(colores) > 15:
        raise SystemExit(f"{archivo.name}: caben 15 colores y hay {len(colores)}")

    indice = {letra: i + 1 for i, letra in enumerate(colores)}
    saltos = [int(x) for x in lineas.get("salto", (0, ["0"] * 4))[1]]
    m.update(ancho=ANCHO, alto=ALTO, paleta=list(colores.values()), cuadros={})
    for nombre, cuantos in CUADROS.items():
        n, montajes = lineas[nombre]
        if len(montajes) != cuantos:
            error(n, f"{nombre} necesita {cuantos} cuadros")
        m["cuadros"][nombre] = []
        for i, montaje in enumerate(montajes):
            subir = saltos[i] if nombre == "corre" else 0
            lienzo = [[0] * ANCHO for _ in range(ALTO)]
            for p in montaje.split("+"):
                if p not in piezas:
                    error(n, f"falta la pieza «{p}»")
                fila, filas = piezas[p]
                for y, texto in enumerate(filas):
                    for x, c in enumerate(texto):
                        yy = y + fila - subir
                        if c != "." and 0 <= yy < ALTO:
                            lienzo[yy][x] = indice[c]
            m["cuadros"][nombre].append("".join(f"{v:X}" for f in lienzo for v in f))
    return m


def png(ruta, ancho, alto, pixeles):
    """Guarda un PNG RGB. pixeles es un bytearray de ancho*alto*3."""
    filas = b"".join(b"\0" + bytes(pixeles[y * ancho * 3:(y + 1) * ancho * 3]) for y in range(alto))
    trozo = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    Path(ruta).write_bytes(b"\x89PNG\r\n\x1a\n" + trozo(b"IHDR", struct.pack(">IIBBBBB", ancho, alto, 8, 2, 0, 0, 0))
                           + trozo(b"IDAT", zlib.compress(filas, 9)) + trozo(b"IEND", b""))


def pintar(pixeles, ancho, m, cuadro, x0, y0, escala):
    for i, c in enumerate(cuadro):
        v = int(c, 16)
        if not v:
            continue
        rgb = bytes.fromhex(m["paleta"][v - 1])
        px, py = x0 + (i % m["ancho"]) * escala, y0 + (i // m["ancho"]) * escala
        for y in range(py, py + escala):
            pixeles[(y * ancho + px) * 3:(y * ancho + px + escala) * 3] = rgb * escala


def lamina(ruta, mascotas, escala=8):
    paso_x, paso_y = (ANCHO + 2) * escala, (ALTO + 3) * escala
    ancho, alto = paso_x * 8, paso_y * len(mascotas)
    pixeles = bytearray(ancho * alto * 3)
    for fila, m in enumerate(mascotas):
        for col, cuadro in enumerate(c for grupo in m["cuadros"].values() for c in grupo):
            pintar(pixeles, ancho, m, cuadro, col * paso_x + escala, fila * paso_y + escala, escala)
    png(ruta, ancho, alto, pixeles)


# --- Movimientos ---------------------------------------------------------------------------
#
# Un movimiento es una lista de ventanas que se repite cada `periodo` segundos (2, 5 o 10: son las
# fuentes que hay en ios/Compartido). Cada ventana enseña un cuadro entre `d` y `h`. Tienen que durar
# menos de 1 s, para poder solaparse un poco con la siguiente: si no, hay parpadeos.
# `x` va de 0 (pegada a la punta izquierda de la isla) a 1 (pegada a la derecha). `v` es mirando atrás.

# ritmo (cuadros por segundo): periodo, segundos que tarda en cruzar la isla y segundos parada en cada punta
RITMOS = {4: (10, 4, 1), 6: (5, 2, .5), 8: (5, 1.5, 1)}


def ventana(d, h, c, x, v=False):
    return dict(d=round(d, 4), h=round(h, 4), c=c, x=round(x, 4), v=v)


def corre(desde, dura, x0, x1, ritmo, v=False):
    n = round(dura * ritmo)
    return [ventana(desde + i / ritmo, desde + (i + 1) / ritmo, f"corre{i % 4}", x0 + (x1 - x0) * (i + .5) / n, v) for i in range(n)]


def parada(desde, dura, x, v):
    """En la punta: llega mirando hacia fuera y, si le da tiempo, se da la vuelta."""
    return [ventana(desde + i / 2, desde + (i + 1) / 2, f"quieto{i % 2}", x, v != (i > 0)) for i in range(round(dura * 2))]


def ida_y_vuelta(ritmo, cuadros=None):
    periodo, cruzar, parar = RITMOS[ritmo]
    r = min(ritmo, cuadros or ritmo)
    ventanas = (corre(0, cruzar, 0, 1, r) + parada(cruzar, parar, 1, False)
                + corre(cruzar + parar, cruzar, 1, 0, r, True) + parada(2 * cruzar + parar, parar, 0, True))
    return dict(periodo=periodo, ventanas=ventanas)


def movimientos():
    todo = {"corretea": {}, "sitio": {}, "descansa": {}}
    for r in RITMOS:
        todo["corretea"][str(r)] = dict(isla=ida_y_vuelta(r), grande=ida_y_vuelta(r, 6))
        en_sitio = lambda x: dict(periodo=2, ventanas=corre(0, 2, x, x, r))
        duerme = lambda x: dict(periodo=2, ventanas=[ventana(i / 2, (i + 1) / 2, f"duerme{i // 2}", x) for i in range(4)])
        todo["sitio"][str(r)] = dict(isla=en_sitio(.12), grande=en_sitio(.5))
        todo["descansa"][str(r)] = dict(isla=duerme(.12), grande=duerme(.5))
    return todo


def icono(ruta, m, escala=44, fondo="2B1B5A"):
    lado = 1024
    pixeles = bytearray(bytes.fromhex(fondo) * (lado * lado))
    pintar(pixeles, lado, m, m["cuadros"]["corre"][1], (lado - ANCHO * escala) // 2, (lado - ALTO * escala) // 2, escala)
    png(ruta, lado, lado, pixeles)


if __name__ == "__main__":
    mascotas = [leer(a) for a in sorted((RAIZ / "mascotas").glob("*.txt"))]
    if "--lamina" in sys.argv:
        lamina(sys.argv[sys.argv.index("--lamina") + 1], mascotas)
    escenas = movimientos()
    texto = lambda d: json.dumps(d, ensure_ascii=False, separators=(",", ":"))
    (RAIZ / "web/mascotas.json").write_text(texto(mascotas), encoding="utf-8")
    (RAIZ / "web/datos.js").write_text(f"window.ISLOTE={texto(dict(mascotas=mascotas, escenas=escenas))};", encoding="utf-8")
    ios = RAIZ / "ios"
    if ios.is_dir():
        (ios / "Islote/mascotas.json").write_text(texto(mascotas), encoding="utf-8")
        (ios / "Compartido/escenas.json").write_text(texto(escenas), encoding="utf-8")
        carpeta = ios / "Islote/Assets.xcassets/AppIcon.appiconset"
        carpeta.mkdir(parents=True, exist_ok=True)
        icono(carpeta / "icono.png", next((m for m in mascotas if m["id"] == "miga"), mascotas[0]))
    print(f"{len(mascotas)} mascotas: {', '.join(m['nombre'] for m in mascotas)}")
