#!/usr/bin/env python3
"""Render the 1280x640 GitHub social preview card for hmg_logger."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 640
BG = (14, 20, 23)
ORANGE = (232, 163, 61)
GREEN_BG = (20, 50, 42)
GREEN_TEXT = (126, 231, 135)
TEXT = (232, 237, 243)
MUTED = (160, 184, 190)
TERM_BG = (8, 13, 16)
TERM_BAR = (22, 32, 42)
TERM_BORDER = (30, 41, 51)
TERM_TEXT = (196, 222, 232)

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "social-preview.png"
FONTS = Path("C:/Windows/Fonts")


def font(name, size):
    try:
        return ImageFont.truetype(str(FONTS / name), size)
    except OSError:
        return ImageFont.truetype(name, size)


def rounded_pill(draw, x, y, text, fnt):
    pad_x, h = 20, 44
    width = draw.textlength(text, font=fnt) + pad_x * 2
    draw.rounded_rectangle((x, y, x + width, y + h), radius=h // 2, fill=GREEN_BG)
    draw.text((x + pad_x, y + h // 2), text, font=fnt, fill=GREEN_TEXT, anchor="lm")
    return x + width


def main():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)

    # Left orange accent stripe, like the hmg_diag card.
    d.rectangle((0, 0, 12, H), fill=ORANGE)

    # Icon: green rounded square with an orange storage/drive glyph.
    d.rounded_rectangle((72, 134, 172, 234), radius=24, fill=GREEN_BG)
    d.rounded_rectangle((96, 158, 148, 206), radius=8, outline=ORANGE, width=5)
    d.line((108, 190, 136, 190), fill=ORANGE, width=5)
    d.ellipse((103, 168, 111, 176), fill=ORANGE)
    d.ellipse((133, 168, 141, 176), fill=ORANGE)

    # Title: hmg_ white, logger orange.
    title_font = font("segoeuib.ttf", 80)
    x = 196
    y = 132
    d.text((x, y), "hmg_", font=title_font, fill=TEXT)
    x += d.textlength("hmg_", font=title_font)
    d.text((x, y), "logger", font=title_font, fill=ORANGE)

    # Subtitle.
    sub_font = font("segoeui.ttf", 30)
    lines = (
        "A NEMESIS data recorder that captures",
        "every head-unit log while you drive.",
        "No USB port lost, no laptop, no missed data.",
    )
    y = 262
    for line in lines:
        d.text((72, y), line, font=sub_font, fill=TEXT)
        y += 42

    # Feature pills.
    pill_font = font("segoeuib.ttf", 21)
    px = 72
    for label in ("No USB port", "No laptop", "Always recording"):
        px = rounded_pill(d, px, 404, label, pill_font) + 14

    # Repo URL.
    d.text((72, 482), "github.com/distantsoil/hmg_logger",
           font=font("segoeui.ttf", 24), fill=MUTED)

    # Terminal card on the right, clipped by the canvas edge.
    tx, ty, tw, th = 690, 72, 670, 620
    d.rounded_rectangle((tx, ty, tx + tw, ty + th), radius=26, fill=TERM_BG,
                        outline=TERM_BORDER, width=2)
    d.rounded_rectangle((tx, ty, tx + tw, ty + 68), radius=26, fill=TERM_BAR)
    d.rectangle((tx + 2, ty + 40, tx + tw - 2, ty + 68), fill=TERM_BAR)

    for i, colour in enumerate((ORANGE, (63, 185, 80), (72, 96, 112))):
        cx = tx + 34 + i * 30
        cy = ty + 34
        d.ellipse((cx - 7, cy - 7, cx + 7, cy + 7), fill=colour)

    d.text((tx + 132, ty + 34), "NEMESIS / hmg.logger / logger",
           font=font("consolab.ttf", 22), fill=TEXT, anchor="lm")

    term = [
        "HMG Logger",
        "==========",
        "mode     : continuous",
        "service  : hmg.logger/logger",
        "output   : /data/nemesis/logs/hmg.logger",
        "",
        "-- recording --",
        "main     : main-000001-20261219-213000.log",
        "system   : system-000001-20261219-213000.log",
        "radio    : radio-000001-20261219-213000.log",
        "events   : events-000001-20261219-213000.log",
        "kernel   : kernel-000001-20261219-213000.log",
        "",
        "-- rotation --",
        "segment  : 5 minutes",
        "keep     : 72 per buffer",
        "storage  : internal (no USB needed)",
        "",
        "-- CarPlay --",
        "port     : untouched",
    ]
    term_font = font("consolab.ttf", 19)
    ty_text = ty + 84
    for i, line in enumerate(term):
        colour = TEXT if i < 2 else TERM_TEXT
        d.text((tx + 28, ty_text), line, font=term_font, fill=colour)
        ty_text += 24

    img.save(OUT)
    print(f"Wrote {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
