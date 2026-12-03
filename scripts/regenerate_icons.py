#!/usr/bin/env python3
"""Shrink InNOut's nine-dot mark to 35% of the canvas, centred, for every icon asset.

The group used to span 50% (dots 12.5%, gap 18.75%). The new group spans 35%
(dots 8.75%, gap 13.125%). Raster icons are edited in place (uniform background),
the adaptive foreground vectors are rewritten from the same numbers.
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
GROUP = 0.35
SHRINK = 0.7
BG_DISTANCE = 24


def dot_bbox(im: Image.Image) -> tuple[int, int, int, int]:
    rgb = im.convert("RGB")
    width, height = rgb.size
    corner = rgb.getpixel((width // 2, height // 2 - int(height * 0.45)))
    # The background is whatever sits just outside the mark's top row.
    probe = rgb.getpixel((width // 2, int(height * 0.18)))
    if sum(abs(a - b) for a, b in zip(probe, corner)) < BG_DISTANCE:
        probe = corner
    pixels = rgb.load()
    min_x, min_y, max_x, max_y = width, height, -1, -1
    for y in range(int(height * 0.1), int(height * 0.9)):
        for x in range(int(width * 0.1), int(width * 0.9)):
            r, g, b = pixels[x, y]
            if abs(r - probe[0]) + abs(g - probe[1]) + abs(b - probe[2]) > BG_DISTANCE:
                min_x, min_y = min(min_x, x), min(min_y, y)
                max_x, max_y = max(max_x, x), max(max_y, y)
    if max_x < min_x or max_y < min_y:
        raise RuntimeError("no dots found")
    return min_x, min_y, max_x + 1, max_y + 1


def shrink_raster(path: Path) -> None:
    im = Image.open(path).convert("RGBA")
    rgb = im.convert("RGB")
    box = dot_bbox(im)
    bg = rgb.getpixel((im.width // 2, int(im.height * 0.18)))
    bg_rgba = (*bg, 255)
    mark = im.crop(box)
    scale = (im.width * GROUP) / mark.width
    new_w = max(1, round(mark.width * scale))
    new_h = max(1, round(mark.height * scale))
    mark = mark.resize((new_w, new_h), Image.LANCZOS)
    draw = ImageDraw.Draw(im)
    draw.rectangle(box, fill=bg_rgba)
    left = (im.width - new_w) // 2
    top = (im.height - new_h) // 2
    im.paste(mark, (left, top), mark)
    im.save(path)


def dot_paths(viewport: float, colors: list[str]) -> str:
    group = viewport * GROUP
    radius = group * 0.125
    step = group * 0.375
    center = viewport / 2
    lines = []
    for row in range(3):
        for col in range(3):
            cx = center + (col - 1) * step
            cy = center + (row - 1) * step
            color = colors[row * 3 + col]
            lines.append(
                f'    <path android:fillColor="{color}" android:pathData="'
                f'M{cx:.3f},{cy:.3f} m-{radius:.3f},0 '
                f'a{radius:.3f},{radius:.3f} 0 1,0 {radius * 2:.3f},0 '
                f'a{radius:.3f},{radius:.3f} 0 1,0 -{radius * 2:.3f},0" />'
            )
    return "\n".join(lines)


VECTOR_COLORS = ["#A855F7"] * 3 + ["#FFFFFF"] * 3 + ["#A855F7", "#FFFFFF", "#A855F7"]


def write_vector(path: Path, viewport: int = 108) -> None:
    body = dot_paths(viewport, VECTOR_COLORS)
    path.write_text(
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{viewport}dp"\n'
        f'    android:height="{viewport}dp"\n'
        f'    android:viewportWidth="{viewport}"\n'
        f'    android:viewportHeight="{viewport}">\n'
        f"{body}\n"
        "</vector>\n"
    )


def main() -> None:
    res = ROOT / "android/app/src/main/res"
    for path in sorted(res.glob("mipmap-*/ic_launcher.webp")):
        shrink_raster(path)
    icon = ROOT / "assets/images/icon.png"
    shrink_raster(icon)
    ico = ROOT / "assets/images/icon.ico"
    ico_im = Image.open(icon).convert("RGBA")
    ico_im.save(ico, sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
    write_vector(res / "drawable/ic_launcher_foreground.xml")
    write_vector(res / "drawable/ic_launcher_foreground_tv.xml")
    print("icons rebuilt: group", GROUP, "shrink", SHRINK)


if __name__ == "__main__":
    main()
