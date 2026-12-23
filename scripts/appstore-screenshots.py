#!/usr/bin/env python3
"""Composes 2880x1800 Mac App Store screenshots from scripts/snapshots.sh captures.

Usage: appstore-screenshots.py <captures folder> <output folder>   (needs Pillow)
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
W, H = 2880, 1800
# Text, sky colors and captures (file, scale) per slide.
SLIDES = [
    ("cards", (0x0B2A6B, 0x3E7BD6), ["dark-panel-cards:1.5"]),
    ("views", (0x36205E, 0xC8553C), ["dark-panel-grid:1.0", "dark-panel-list:1.0", "dark-panel-tiles:1.0"]),
    ("light", (0x2F62B8, 0x9CC2F2), ["light-panel-list:1.7"]),
    ("settings", (0x131B46, 0x4A5FA8), ["light-settings-menuBar:1.15", "light-settings-location:1.15"]),
    ("languages", (0x3E659C, 0xC97A2B), ["AR:dark-panel-grid:1.5"]),
]
TEXT = {
    "tr": {
        "cards": ("Vakitler menü\nçubuğunda", "Şu anki vakit ve kalan süre\nher an gözünün önünde."),
        "views": ("Dört farklı görünüm", "Kartlar, liste, kutular ve gökyüzü."),
        "light": ("Sade ve net", "Açık ve koyu görünüme\nkendiliğinden uyar."),
        "settings": ("İstediğin gibi ayarla", "Menü çubuğunda ne görüneceğini ve konumu sen seç."),
        "languages": ("14 dil", "Arapça, Farsça ve Urduca için\nsağdan sola yerleşim."),
    },
    "en": {
        "cards": ("Prayer times in\nyour menu bar", "The current prayer and the\ntime remaining, always in sight."),
        "views": ("Four ways to see the day", "Cards, list, boxes and sky."),
        "light": ("Clear and simple", "Follows light and dark\nappearance automatically."),
        "settings": ("Set it up your way", "Choose what the menu bar shows and where you are."),
        "languages": ("14 languages", "With right-to-left layout for\nArabic, Persian and Urdu."),
    },
}


def font(size, weight):
    f = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", size)
    f.set_variation_by_name(weight)
    return f


def rgb(value):
    return tuple((value >> s) & 255 for s in (16, 8, 0))


def sky(top, bottom):
    strip = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(rgb(top), rgb(bottom))))
    return strip.resize((W, H)).convert("RGBA")


def place(canvas, image, x, y):
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 120), (x, y + 24), image.getchannel("A"))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(40)))
    canvas.alpha_composite(image, (x, y))


def load(spec, language):
    parts = spec.split(":")
    if len(parts) == 3:
        language = parts[0].lower()
    image = Image.open(SRC / f"{language}-{parts[-2]}.png").convert("RGBA")
    scale = float(parts[-1])
    return image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)


for language, texts in TEXT.items():
    folder = OUT / language
    folder.mkdir(parents=True, exist_ok=True)
    for index, (name, colors, specs) in enumerate(SLIDES, 1):
        canvas = sky(*colors)
        draw = ImageDraw.Draw(canvas)
        title, subtitle = texts[name]
        images = [load(spec, language) for spec in specs]
        if len(images) == 1:
            image = images[0]
            draw.multiline_text((240, 620), title, font=font(148, "Bold"), fill="white", spacing=24)
            top = 620 + draw.multiline_textbbox((0, 0), title, font=font(148, "Bold"), spacing=24)[3] + 60
            draw.multiline_text((246, top), subtitle, font=font(76, "Regular"), fill=(255, 255, 255, 225), spacing=22)
            place(canvas, image, W - image.width - 240, (H - image.height) // 2)
        else:
            draw.text((W // 2, 200), title, font=font(150, "Bold"), fill="white", anchor="ma")
            draw.text((W // 2, 400), subtitle, font=font(72, "Regular"), fill=(255, 255, 255, 225), anchor="ma")
            gap = 70
            x = (W - sum(i.width for i in images) - gap * (len(images) - 1)) // 2
            for image in images:
                place(canvas, image, x, 620)
                x += image.width + gap
        canvas.convert("RGB").save(folder / f"{index}-{name}.png")
