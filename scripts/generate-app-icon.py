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
    slate = blend((28, 32, 38), (12, 14, 18), min(1.0, dist / (SIZE * 0.72)))

    if in_cog(dx, dy, SIZE * 0.34, SIZE * 0.22, 10):
        highlight = max(0.0, 1 - dist / (SIZE * 0.34))
        return blend((168, 112, 48), (236, 196, 108), highlight * 0.7)

    marble = math.hypot(dx - SIZE * 0.18, dy + SIZE * 0.16)
    if marble <= SIZE * 0.07:
        shine = max(0.0, 1 - marble / (SIZE * 0.07))
        return blend((196, 200, 206), (255, 255, 255), shine * 0.8)

    return slate


def in_cog(dx: float, dy: float, outer: float, inner: float, teeth: int) -> bool:
    radius = math.hypot(dx, dy)
    if radius <= inner * 0.35:
        return False
    angle = math.atan2(dy, dx)
    tooth = abs(math.sin(angle * teeth)) > 0.55
    if radius <= inner:
        return True
    return tooth and radius <= outer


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
    destination = Path(__file__).resolve().parents[1] / "Cogflow" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    write_png(destination)
    print(f"Wrote {destination} ({destination.stat().st_size} bytes)")
