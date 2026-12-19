"""Draws the images of Texils: python3 draw.py (writes the PNGs next to it).

Every image with several frames is a strip, frames side by side, as the manifest
expects. Each image comes at the scales 1 to 6; at scale k a block is 8k pixels
square. The game takes the largest scale that fits the display.
"""

import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
CLEAR = (0, 0, 0, 0)
SCALES = [1, 2, 3, 4, 5, 6]
BLOCK = 8


def write(name, frames):
    """Writes `frames`, each a list of rows of RGBA tuples, as one strip."""
    height, width = len(frames[0]), len(frames[0][0])
    raw = b"".join(
        b"\0" + b"".join(bytes(frame[y][x]) for frame in frames for x in range(width))
        for y in range(height)
    )

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    head = struct.pack(">IIBBBBB", width * len(frames), height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(os.path.join(HERE, name), "wb") as f:
        f.write(png)


def frame(width, height, paint):
    return [[paint(x, y) for x in range(width)] for y in range(height)]


def shade(colour, k):
    return tuple(max(0, min(255, round(c * k))) for c in colour[:3]) + (255,)


# The seven pieces' colours, in the order of pieces.luau: I O T S Z J L.
COLOURS = [
    (40, 220, 230),
    (240, 220, 40),
    (170, 60, 220),
    (60, 210, 70),
    (230, 50, 50),
    (50, 90, 230),
    (245, 140, 30),
]


# A row cleared, for a moment before it goes.
CLEARED = (230, 230, 230)


def block(colour, size):
    """A block with a light edge above and left, a dark one below and right."""
    edge = max(1, size // 8)

    def paint(x, y):
        if x < edge or y < edge:
            return shade(colour, 1.35)
        if x >= size - edge or y >= size - edge:
            return shade(colour, 0.55)
        # A small shine near the top left.
        if edge * 2 <= x < edge * 3 and edge * 2 <= y < edge * 4 or edge * 2 <= y < edge * 3 and edge * 2 <= x < edge * 4:
            return shade(colour, 1.5)
        return shade(colour, 1.0)

    return frame(size, size, paint)


def wall(size):
    """Grey stone of the well's walls and floor, in bricks."""
    half = size // 2

    def paint(x, y):
        row = y // half
        if y % half == half - 1 or (x + half * (row % 2)) % size == size - 1:
            return (70, 70, 80, 255)
        return (130, 130, 145, 255)

    return frame(size, size, paint)


def back(size):
    """The inside of the well, empty: nearly black, a dot in each corner so the
    grid shows where light falls."""
    dot = max(1, size // 8)

    def paint(x, y):
        if (x < dot or x >= size - dot) and (y < dot or y >= size - dot):
            return (45, 45, 60, 255)
        return (14, 14, 22, 255)

    return frame(size, size, paint)


FONT = {
    "0": ["111", "101", "101", "101", "111"],
    "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"],
    "3": ["111", "001", "111", "001", "111"],
    "4": ["101", "101", "111", "001", "001"],
    "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"],
    "7": ["111", "001", "001", "001", "001"],
    "8": ["111", "101", "111", "101", "111"],
    "9": ["111", "101", "111", "001", "111"],
}
GLYPH = 3


def glyph(rows):
    """A digit of the font, GLYPH times, on black with a border of a pixel left
    and right and two above and below."""

    def paint(x, y):
        u, v = (x - 1) // GLYPH, (y - 2) // GLYPH
        if 0 <= u < 3 and 0 <= v < 5 and x >= 1 and y >= 2 and rows[v][u] == "1":
            return (240, 240, 240, 255)
        return (0, 0, 0, 255)

    return frame(3 * GLYPH + 2, 5 * GLYPH + 4, paint)


def scaled(frame, k):
    """`frame` k times as large, each pixel a block."""
    return [[pixel for pixel in row for _ in range(k)] for row in frame for _ in range(k)]


for k in SCALES:
    size = BLOCK * k
    tiles = [block(c, size) for c in COLOURS] + [wall(size), back(size), block(CLEARED, size)]
    write(f"tiles_{k}.png", tiles)
    write(f"digits_{k}.png", [scaled(glyph(FONT[c]), k) for c in "0123456789"])


def icon():
    """The game's icon for the phones and harbour, 32 pixels square: a corner
    of the well in the dark, lit round a falling T and, dimmer, round the
    pieces lying below."""
    size = 4
    plan = [
        "W......W",
        "W..TTT.W",
        "W...T..W",
        "W......W",
        "W......W",
        "WJ...ZZW",
        "WJJJOZZW",
        "WWWWWWWW",
    ]
    kinds = {"I": 0, "O": 1, "T": 2, "S": 3, "Z": 4, "J": 5, "L": 6}
    tiles = {key: block(COLOURS[i], size) for key, i in kinds.items()}
    tiles["W"] = wall(size)
    tiles["."] = back(size)
    lights = [(18, 8, 9, 1.0), (6, 26, 7, 0.5), (24, 24, 7, 0.25)]  # x, y, reach, strength
    pixels = []
    for y in range(32):
        row = []
        for x in range(32):
            r, g, b, a = tiles[plan[y // size][x // size]][y % size][x % size]
            lit = sum(s * max(0.0, 1 - ((x - lx) ** 2 + (y - ly) ** 2) ** 0.5 / reach) for lx, ly, reach, s in lights)
            k = min(1.0, lit * 1.8)
            row.append((round(r * k), round(g * k), round(b * k), a))
        pixels.append(row)
    return pixels


write("icon.png", [icon()])
