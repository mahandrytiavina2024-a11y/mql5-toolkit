#!/usr/bin/env python3
"""Draw an image in the terminal as truecolor half-blocks or an ASCII ramp.

Standalone: Pillow is the only third-party dependency.
"""
from __future__ import annotations

import argparse
import shutil
import sys

RAMP = " .:-=+*#%@"
HALF = "\u2580"
RESET = "\x1b[0m"


def enable_vt() -> None:
    """Turn on ANSI processing in a Windows console."""
    if sys.platform != "win32":
        return
    try:
        import ctypes

        handle = ctypes.windll.kernel32.GetStdHandle(-11)
        mode = ctypes.c_uint32()
        if ctypes.windll.kernel32.GetConsoleMode(handle, ctypes.byref(mode)):
            ctypes.windll.kernel32.SetConsoleMode(handle, mode.value | 0x0004)
    except Exception:
        pass


def rgb(r: int, g: int, b: int, bg: bool = False) -> str:
    return f"\x1b[{'48' if bg else '38'};2;{r};{g};{b}m"


def fit(iw: int, ih: int, w: int, h: int, mode: str) -> tuple[int, int]:
    """Target pixel grid: half mode packs two square pixels per text row."""
    if mode == "half":
        scale = min(w / iw, (2 * h) / ih)
        return max(1, int(iw * scale)), max(2, int(ih * scale))
    scale = min(w / iw, h / (ih * 0.5))
    return max(1, int(iw * scale)), max(1, int(ih * scale * 0.5))


def render_half(pixels: list[list[tuple[int, int, int]]]) -> str:
    lines = []
    for y in range(0, len(pixels) - 1, 2):
        top, bot = pixels[y], pixels[y + 1]
        buf, last = [], None
        for x in range(len(top)):
            key = (top[x], bot[x])
            if key != last:
                buf.append(rgb(*top[x]) + rgb(*bot[x], bg=True))
                last = key
            buf.append(HALF)
        lines.append("".join(buf) + RESET)
    return "\n".join(lines)


def render_ascii(pixels: list[list[tuple[int, int, int]]]) -> str:
    lines = []
    hi = len(RAMP) - 1
    for row in pixels:
        buf, last = [], None
        for r, g, b in row:
            lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
            ch = RAMP[int(lum * hi)]
            if (r, g, b) != last:
                buf.append(rgb(r, g, b))
                last = (r, g, b)
            buf.append(ch)
        buf.append(RESET)
        lines.append("".join(buf))
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Draw an image in the terminal (truecolor half-blocks or ASCII).")
    ap.add_argument("image", help="path to a jpg/png/webp/bmp image")
    ap.add_argument("--width", type=int, default=100, help="width in characters (default 100)")
    ap.add_argument("--height", type=int, default=0, help="height in rows (default: terminal - 1)")
    ap.add_argument("--mode", choices=("half", "ascii"), default="half",
                    help="half = truecolor half-blocks, ascii = colored character ramp")
    args = ap.parse_args()

    try:
        from PIL import Image
    except ImportError:
        print("Pillow is required: py -m pip install pillow", file=sys.stderr)
        return 2

    try:
        img = Image.open(args.image).convert("RGB")
    except Exception as exc:
        print(f"cannot open {args.image!r}: {exc}", file=sys.stderr)
        return 1

    h = args.height or max(1, shutil.get_terminal_size((80, 24)).lines - 1)
    pw, ph = fit(img.width, img.height, args.width, h, args.mode)
    small = img.resize((pw, ph), Image.Resampling.LANCZOS)
    px = small.load()
    pixels = [[px[x, y] for x in range(pw)] for y in range(ph)]

    enable_vt()
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    sys.stdout.write(render_half(pixels) if args.mode == "half" else render_ascii(pixels))
    sys.stdout.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
