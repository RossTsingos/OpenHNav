#!/usr/bin/env python3
"""Render the OpenHNav card status screens (800x480 RGB PNG, the MMI 3G panel size).

usage: make_screens.py OUTDIR
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 800, 480
BG, LINE, TXT, DIM, RED, GRN = (10, 10, 12), (38, 38, 44), (238, 238, 240), (150, 150, 158), (200, 24, 48), (40, 180, 90)
FB = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FR = "/System/Library/Fonts/Supplemental/Arial.ttf"

SCREENS = {
    # name: (kicker, title, accent, body lines, footer)
    "install_running": ("BLUETOOTH AUDIO  ·  INSTALLING", "WORKING", RED,
                        ["Keep the MMI on and the card in.", "This takes under a minute."],
                        "DO NOT REMOVE THE SD CARD"),
    "install_done": ("BLUETOOTH AUDIO  ·  INSTALLED", "DONE", GRN,
                     ["1. Press any key, then remove the card.",
                      "2. Restart MMI: hold MENU + knob + top-right soft key.",
                      "3. On the phone: forget the car, then pair again."],
                     "KEEP THE openhnav FOLDER FROM THE CARD"),
    "uninstall_running": ("BLUETOOTH AUDIO  ·  REMOVING", "WORKING", RED,
                          ["Keep the MMI on and the card in.", "This takes under a minute."],
                          "DO NOT REMOVE THE SD CARD"),
    "uninstall_done": ("BLUETOOTH AUDIO  ·  REMOVED", "DONE", GRN,
                       ["1. Press any key, then remove the card.",
                        "2. Restart MMI: hold MENU + knob + top-right soft key.",
                        "Factory Bluetooth start-up is restored."],
                       "KEEP THE openhnav FOLDER FROM THE CARD"),
    "failed": ("BLUETOOTH AUDIO  ·  STOPPED", "NOT COMPLETED", RED,
               ["The card stopped instead of guessing.",
                "Press any key and remove the card.",
                "The reason is in openhnav/log.txt on the card."],
               "SEND openhnav/log.txt FOR ANALYSIS"),
}


def spaced(draw, xy, text, font, fill, gap=3):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill)
        x += draw.textlength(ch, font=font) + gap


def render(kicker, title, accent, body, footer):
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    small, big = ImageFont.truetype(FB, 13), ImageFont.truetype(FB, 56)
    text = ImageFont.truetype(FR, 19)
    for i, h in enumerate((16, 24, 18)):          # logo bars
        d.rectangle([28 + i * 7, 31 - h, 31 + i * 7, 31], fill=DIM if i == 0 else accent)
    spaced(d, (62, 13), "OPENHNAV", small, TXT)
    spaced(d, (660, 13), "MMI 3G HIGH", small, DIM)
    d.line([0, 44, W, 44], fill=LINE)
    d.line([0, 440, W, 440], fill=LINE)
    spaced(d, (100, 150), kicker, small, DIM, gap=4)
    d.rectangle([100, 172, 141, 174], fill=accent)
    d.text((98, 190), title, font=big, fill=TXT)
    y = 285
    for line in body:
        d.text((100, y), line, font=text, fill=DIM if not line[:1].isdigit() else TXT)
        y += 30
    d.ellipse([28, 455, 34, 461], fill=accent)
    spaced(d, (44, 451), footer, small, accent)
    return im


def main(out):
    os.makedirs(out, exist_ok=True)
    for name, spec in SCREENS.items():
        render(*spec).save(os.path.join(out, name + ".png"), optimize=True)
        print("screen", name)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
