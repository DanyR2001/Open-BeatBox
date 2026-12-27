"""Draws the app icon for every system. Needs Pillow: python3 tool/make_icons.py"""

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BOARD, EDGE, INK = "#cda273", "#a97d4f", "#21170f"
PADS = ("#d63a2c", "#f3b61f", "#2a6fc0", "#2f9455")
SIZE = 1024


def draw(scale=1.0, background=True):
    """Four arcade buttons over the name. `scale` leaves room for icons that the system crops."""
    image = Image.new("RGBA", (SIZE, SIZE), BOARD if background else (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)

    def place(value):
        return SIZE / 2 + (value - SIZE / 2) * scale

    for index, color in enumerate(PADS):
        x, y = 330 + 364 * (index % 2), 235 + 300 * (index // 2)
        for radius, fill in ((140, INK), (122, color)):
            pen.ellipse([place(x - radius), place(y - radius), place(x + radius), place(y + radius)], fill=fill)
    font = ImageFont.truetype(ROOT / "fonts/BarlowCondensed-Bold.ttf", 250 * scale)
    pen.text((SIZE / 2, place(830)), "BeatBox", font=font, fill=INK, anchor="mm")
    return image


def rounded(image, margin):
    """macOS and Windows do not cut the corners by themselves."""
    side = SIZE - 2 * margin
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle([margin, margin, SIZE - margin, SIZE - margin], side * 0.22, fill=255)
    small = Image.new("RGBA", (SIZE, SIZE), BOARD)
    small.paste(image.resize((side, side), Image.LANCZOS), (margin, margin))
    small.putalpha(mask)
    return small


def save(image, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(path)


def main():
    square = draw()
    res = ROOT / "android/app/src/main/res"
    for density, factor in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        save(rounded(square, 0), res / f"mipmap-{density}/ic_launcher.png", int(48 * factor))
        save(draw(0.58, background=False), res / f"mipmap-{density}/ic_launcher_foreground.png", int(108 * factor))

    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for entry in json.loads((ios / "Contents.json").read_text())["images"]:
        points, times = float(entry["size"].split("x")[0]), int(entry["scale"][0])
        save(square.convert("RGB"), ios / entry["filename"], round(points * times))

    mac = rounded(square, 90)
    for size in (16, 32, 64, 128, 256, 512, 1024):
        save(mac, ROOT / f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{size}.png", size)
    rounded(square, 0).save(ROOT / "windows/runner/resources/app_icon.ico", sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])


if __name__ == "__main__":
    main()
