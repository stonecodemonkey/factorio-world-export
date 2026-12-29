"""Draws the mod's pictures: a globe with an arrow leaving it. Python's standard library only.

    python art/make_icons.py
"""
import math
import pathlib
import struct
import zlib

MOD = pathlib.Path(__file__).resolve().parent.parent / "world-export"


def segment(x, y, ax, ay, bx, by):
    t = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
    return math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay))


def ink(x, y, line):
    """Whether the point is drawn. The picture is 1 wide and 1 high. Thick lines are for the small icon, which
    has no room for the globe's curved lines."""
    cx, cy, r = 0.43, 0.43, 0.35
    arrow = min(segment(x, y, 0.52, 0.52, 0.9, 0.9), segment(x, y, 0.9, 0.9, 0.9, 0.64), segment(x, y, 0.9, 0.9, 0.64, 0.9))
    if arrow < line * 0.62:
        return True
    if arrow < line * 1.5:  # a gap around the arrow, so it stands out from the globe
        return False
    d = math.hypot(x - cx, y - cy)
    if abs(d - r) < line / 2:
        return True
    if d > r:
        return False
    if abs(y - cy) < line * 0.4:
        return True
    if line > 0.09:
        return abs(x - cx) < line * 0.4
    half = 0.45 * math.sqrt(max(0, r * r - (y - cy) ** 2))
    return abs(abs(x - cx) - half) < line * 0.45


def png(path, size, line, front, back=None):
    n, rows = 6, []
    for py in range(size):
        row = bytearray([0])
        for px in range(size):
            hits = sum(ink((px + (i + .5) / n) / size, (py + (j + .5) / n) / size, line) for i in range(n) for j in range(n)) / n / n
            row += bytes([*front, round(255 * hits)]) if back is None else bytes([*(round(f * hits + b * (1 - hits)) for f, b in zip(front, back)), 255])
        rows.append(bytes(row))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


png(MOD / "graphics" / "export-x56.png", 56, 0.075, (0, 0, 0))
png(MOD / "graphics" / "export-x24.png", 24, 0.095, (0, 0, 0))
png(MOD / "thumbnail.png", 144, 0.06, (255, 230, 192), (49, 48, 49))
