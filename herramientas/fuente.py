#!/usr/bin/env python3
"""Crea las tres fuentes que hacen de obturador en la isla. Solo hace falta si se quieren cambiar.

    pip install fonttools && python3 herramientas/fuente.py

En IslotePar los números pares son un bloque lleno y los impares están vacíos: un contador de segundos
escrito con ella se ve un segundo sí y otro no. En IsloteCinco se ven el 0 y el 5: un segundo de cada cinco.
En IsloteDiez, solo el 0.
"""
from pathlib import Path
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

DESTINO = Path(__file__).resolve().parent.parent / "ios/Compartido"
NUMEROS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]


def dibujo(lleno):
    p = TTGlyphPen(None)
    if lleno:
        p.moveTo((0, -220)); p.lineTo((0, 820)); p.lineTo((1000, 820)); p.lineTo((1000, -220)); p.closePath()
    return p.glyph()


for familia, llenos in (("IslotePar", {0, 2, 4, 6, 8}), ("IsloteCinco", {0, 5}), ("IsloteDiez", {0})):
    otros = {"space": 32, "colon": 58, "period": 46, "comma": 44, "hyphen": 45}
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder([".notdef"] + NUMEROS + list(otros))
    fb.setupCharacterMap({**{48 + i: n for i, n in enumerate(NUMEROS)}, **{v: k for k, v in otros.items()}})
    fb.setupGlyf({".notdef": dibujo(False), **{n: dibujo(i in llenos) for i, n in enumerate(NUMEROS)},
                  **{n: dibujo(False) for n in otros}})
    fb.setupHorizontalMetrics({".notdef": (1000, 0), **{n: (1000, 0) for i, n in enumerate(NUMEROS)},
                               **{n: (100, 0) for n in otros}})
    fb.setupHorizontalHeader(ascent=800, descent=-200)
    fb.setupNameTable({"familyName": familia, "styleName": "Regular", "psName": familia, "fullName": familia,
                       "uniqueFontIdentifier": familia + "-1", "version": "Version 1.0"})
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, sTypoLineGap=0, usWinAscent=820, usWinDescent=220)
    fb.setupPost()
    fb.save(DESTINO / f"{familia}.ttf")
