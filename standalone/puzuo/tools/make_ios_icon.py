"""Generate a full-bleed opaque 1024x1024 RGB PNG iOS app icon from seal.svg.

iOS forbids alpha channels on App Store / Home Screen 1024x1024 icons and
applies its own squircle corner mask. seal.svg has transparent rounded corners,
so this script fills the entire 1024x1024 canvas with the seal vermilion
(#a13b28), draws the cream inner frame inset cleanly inside Apple HIG's safe
zone, and rasterizes the dougong mark from seal.svg at 4x supersampling.

    python3 tools/make_ios_icon.py

Output: project/assets/ios_icon_1024.png (24-bit RGB, PNG color type 2, no alpha).
Needs Python 3.8+ and Pillow.
"""
from __future__ import annotations

import pathlib
import re
import struct
import sys
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
SVG_PATH = ROOT / "project" / "assets" / "seal.svg"
OUT_PATH = ROOT / "project" / "assets" / "ios_icon_1024.png"

SIZE = 1024
SCALE = 4  # 4096x4096 supersampled canvas -> crisp Lanczos 1024x1024 output
BG_COLOR = (0xA1, 0x3B, 0x28)       # #a13b28
FRAME_COLOR = (0xF7, 0xE9, 0xBF)    # #f7e9bf
MARK_COLOR = (0xF7, 0xEC, 0xC9)     # #f7ecc9


def _parse_svg_subpaths(d: str) -> list[list[tuple[float, float]]]:
    """Parse absolute M/H/V/L/Q/Z commands as used by seal.svg."""
    tokens = re.findall(r"[A-Za-z]|[-+]?(?:\d+\.?\d*|\.\d+)", d)
    subpaths: list[list[tuple[float, float]]] = []
    current: list[tuple[float, float]] = []
    i = 0
    cmd = ""
    cx = cy = 0.0
    sx = sy = 0.0
    while i < len(tokens):
        tok = tokens[i]
        if tok.isalpha():
            cmd = tok
            i += 1
        if cmd == "M":
            x, y = float(tokens[i]), float(tokens[i + 1])
            i += 2
            if current:
                subpaths.append(current)
            current = [(x, y)]
            cx, cy = x, y
            sx, sy = x, y
            cmd = "L"
        elif cmd == "L":
            x, y = float(tokens[i]), float(tokens[i + 1])
            i += 2
            current.append((x, y))
            cx, cy = x, y
        elif cmd == "H":
            x = float(tokens[i])
            i += 1
            current.append((x, cy))
            cx = x
        elif cmd == "V":
            y = float(tokens[i])
            i += 1
            current.append((cx, y))
            cy = y
        elif cmd == "Q":
            qx, qy = float(tokens[i]), float(tokens[i + 1])
            x, y = float(tokens[i + 2]), float(tokens[i + 3])
            i += 4
            steps = 32
            for s in range(1, steps + 1):
                t = s / steps
                u = 1.0 - t
                px = u * u * cx + 2 * u * t * qx + t * t * x
                py = u * u * cy + 2 * u * t * qy + t * t * y
                current.append((px, py))
            cx, cy = x, y
        elif cmd in ("Z", "z"):
            if current:
                if current[-1] != (sx, sy):
                    current.append((sx, sy))
                subpaths.append(current)
                current = []
            cx, cy = sx, sy
            cmd = ""
        else:
            raise ValueError(f"Unsupported SVG path command: {cmd!r} at token {i}")
    if current:
        subpaths.append(current)
    return subpaths


def _verify_opaque_png(path: pathlib.Path, size: int = SIZE) -> None:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path} is not a valid PNG")
    width, height, bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
    if (width, height) != (size, size):
        raise ValueError(f"Expected {size}x{size}, got {width}x{height}")
    if color_type != 2 or bit_depth != 8:
        raise ValueError(f"Expected opaque 8-bit RGB PNG (color_type=2), got color_type={color_type}, bit_depth={bit_depth}")


def main() -> int:
    tree = ET.parse(SVG_PATH)
    svg_root = tree.getroot()
    ns = {"svg": "http://www.w3.org/2000/svg"}
    path_el = svg_root.find("svg:path", ns)
    if path_el is None:
        path_el = svg_root.find("path")
    if path_el is None or "d" not in path_el.attrib:
        raise RuntimeError(f"Could not find <path d=...> in {SVG_PATH}")

    subpaths = _parse_svg_subpaths(path_el.attrib["d"])

    w = SIZE * SCALE
    img = Image.new("RGB", (w, w), BG_COLOR)
    draw = ImageDraw.Draw(img)

    # Inner cream border scaled comfortably inside iOS squircle mask.
    inset = 96 * SCALE
    draw.rounded_rectangle(
        [inset, inset, w - inset, w - inset],
        radius=128 * SCALE,
        outline=FRAME_COLOR,
        width=18 * SCALE,
    )

    # Center and scale the 256x256 seal mark inside the safe frame (~0.76x).
    # In seal.svg the mark spans x:46..210 (center 128), y:62..202 (center 132).
    factor = (SIZE * 0.78 / 256.0) * SCALE
    cx_out = w * 0.5
    cy_out = w * 0.5
    for poly in subpaths:
        pts = [((x - 128.0) * factor + cx_out, (y - 132.0) * factor + cy_out) for x, y in poly]
        draw.polygon(pts, fill=MARK_COLOR)

    final = img.resize((SIZE, SIZE), Image.Resampling.LANCZOS).convert("RGB")
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT_PATH, format="PNG", optimize=True)
    _verify_opaque_png(OUT_PATH, SIZE)
    print(f"wrote {OUT_PATH} ({OUT_PATH.stat().st_size} bytes, {SIZE}x{SIZE} opaque RGB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
