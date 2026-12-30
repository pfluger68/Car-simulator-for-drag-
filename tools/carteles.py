#!/usr/bin/env python3
"""Carteles de comercios y de calles, en una sola textura (3 columnas x 15 filas),
y los números de carrera.
Todos los nombres son inventados. Uso: python3 tools/carteles.py"""
from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H, COLS, ROWS = 2048, 1536, 3, 15
SHOPS = [("Panadería La Espiga", "8a4b22", "f7e6c0"), ("Almacén Don Cosme", "1f4d3a", "f2e9d0"), ("Ferretería El Tornillo", "b5401f", "fff3d6"),
    ("Farmacia del Muelle", "e9efe8", "1d7a4c"), ("Kiosco Luna", "25356b", "ffd95a"), ("Gomería La Rueda", "26282b", "f2b632"),
    ("Repuestos El Cigüeñal", "a3241f", "ffffff"), ("Bar La Ochava", "3a2218", "e9c27a"), ("Pizzería Nonna Pía", "f0e3c4", "b02a1c"),
    ("Librería El Tintero", "2f4a73", "f5efe0"), ("Zapatería Paso Firme", "4a2e3f", "f0d9c0"), ("Peluquería Nilda", "d98aa0", "3b1e2c"),
    ("Carnicería El Novillo", "f1ece2", "a01d1d"), ("Verdulería La Huerta", "3f7a35", "fff6cf"), ("Heladería Escarcha", "bfe3ea", "2b4a7a"),
    ("Óptica Buen Ojo", "10333f", "9fe0e6"), ("Bazar Mil Cosas", "e0a42a", "3a2410"), ("Lavadero Burbuja", "3d8fb8", "ffffff"),
    ("Hotel Costanera", "5a1f2a", "ecd08c"), ("Inmobiliaria Techo", "ecebe6", "24405f"), ("Veterinaria Patitas", "68a35b", "ffffff"),
    ("Relojería Tic Tac", "1f1f24", "d9b45a"), ("Cerrajería La Llave", "d8c23c", "20201c"), ("Electricidad Chispa", "23489a", "ffe04d"),
    ("Mueblería El Roble", "6a452a", "f1dfbd"), ("Rotisería El Pollito", "e3651d", "fff5dc"), ("Fiambrería La Picadita", "7a1f1f", "f6dfae"),
    ("Mercería Botón", "8c6aa8", "fbf3ff"), ("Bicicletería Dos Ruedas", "1f6b6b", "fdf2d2"), ("Vinería La Barrica", "4b1130", "e8c9a0")]
STREETS = ["Los Talas", "Ombú", "El Ceibo", "Lapacho", "Algarrobo", "Jacarandá", "Timbó", "Los Aromos", "Quebracho", "Ñandubay", "Sauce", "Paraíso", "Molle", "Chañar", "Espinillo"]

def font(kind, size): return ImageFont.truetype(os.path.join(ROOT, "assets/fonts/BarlowCondensed-%s.ttf" % kind), size)

def main():
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for i, (text, back, ink) in enumerate(SHOPS + [(s, "17457a", "f4f6f8") for s in STREETS]):
        x0, x1 = round(W * (i % COLS) / COLS), round(W * (i % COLS + 1) / COLS)
        y0, y1 = round(H * (i // COLS) / ROWS), round(H * (i // COLS + 1) / ROWS)
        d.rectangle([x0, y0, x1, y1], fill="#" + back)
        d.rectangle([x0 + 9, y0 + 9, x1 - 10, y1 - 10], outline="#" + ink, width=3)
        street = i >= len(SHOPS)
        size = 74
        while d.textlength(text if street else text.upper(), font=font("Bold", size)) > (x1 - x0) * 0.88: size -= 2
        d.text(((x0 + x1) / 2, (y0 + y1) / 2), text if street else text.upper(), font=font("Bold", size), fill="#" + ink, anchor="mm")
    img.save(os.path.join(ROOT, "assets/texturas/carteles.webp"), quality=92)

def numeros():
    img = Image.new("RGB", (1000, 200)); d = ImageDraw.Draw(img); f = font("Bold", 232)
    for i in range(10): d.text((i * 100 + 50, 100), str(i), font=f, fill="white", anchor="mm")
    img.save(os.path.join(ROOT, "assets/texturas/numeros.webp"), quality=92)

main()
numeros()
