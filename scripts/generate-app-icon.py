#!/usr/bin/env python3
"""Write the 1024x1024 opaque App Store icon. Re-run from the repo root."""

import math
import struct
import zlib
from pathlib import Path

SIZE = 1024


def pixel(x: int, y: int) -> tuple[int, int, int]:
    cx = (SIZE - 1) / 2
    cy = (SIZE - 1) / 2
    dx = x - cx
    dy = y - cy
    dist = math.hypot(dx, dy)
    ink = blend((26, 37, 61), (8, 12, 28), min(1.0, dist / (SIZE * 0.72)))

    if inside_craft(dx, dy):
        return (126, 224, 198)

    core = SIZE * 0.085
    if dist <= core:
        highlight = max(0.0, 1 - dist / core)
        return blend((242, 193, 78), (255, 244, 214), highlight * 0.85)

    ring = abs(dist - SIZE * 0.30)
    if ring < SIZE * 0.016:
        edge = 1 - ring / (SIZE * 0.016)
        return blend(ink, (126, 224, 198), edge)

    return ink


def inside_craft(dx: float, dy: float) -> bool:
    # A small chevron sitting on the top of the ring. Image y grows downward,
    # so "up" is negative dy.
    radius = SIZE * 0.30
    local_x = dx
    local_y = dy + radius
    nose = (0.0, -SIZE * 0.055)
    left = (-SIZE * 0.042, SIZE * 0.028)
    notch = (0.0, SIZE * 0.006)
    right = (SIZE * 0.042, SIZE * 0.028)
    point = (local_x, local_y)
    return point_in_triangle(point, nose, left, notch) or point_in_triangle(point, nose, notch, right)


def point_in_triangle(p, a, b, c) -> bool:
    def sign(p1, p2, p3):
        return (p1[0] - p3[0]) * (p2[1] - p3[1]) - (p2[0] - p3[0]) * (p1[1] - p3[1])

    d1 = sign(p, a, b)
    d2 = sign(p, b, c)
    d3 = sign(p, c, a)
    has_neg = d1 < 0 or d2 < 0 or d3 < 0
    has_pos = d1 > 0 or d2 > 0 or d3 > 0
    return not (has_neg and has_pos)


def blend(base, ink, amount):
    amount = max(0.0, min(1.0, amount))
    return tuple(int(base[i] + (ink[i] - base[i]) * amount) for i in range(3))


def write_png(path: Path) -> None:
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            raw.extend(pixel(x, y))
    compressed = zlib.compress(bytes(raw), 9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    path.write_bytes(png)


if __name__ == "__main__":
    destination = Path(__file__).resolve().parents[1] / "GameStarter" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    write_png(destination)
    print(f"Wrote {destination} ({destination.stat().st_size} bytes)")
