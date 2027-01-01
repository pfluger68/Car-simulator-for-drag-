#!/usr/bin/env python3
"""Los números de carrera. Los carteles y las patentes salen de tools/hojas.gd.
Uso: python3 tools/carteles.py"""
from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

def font(kind, size): return ImageFont.truetype(os.path.join(ROOT, "assets/fonts/BarlowCondensed-%s.ttf" % kind), size)

def numeros():
    img = Image.new("RGB", (1000, 200)); d = ImageDraw.Draw(img); f = font("Bold", 232)
    for i in range(10): d.text((i * 100 + 50, 100), str(i), font=f, fill="white", anchor="mm")
    img.save(os.path.join(ROOT, "assets/texturas/numeros.webp"), quality=92)

numeros()
