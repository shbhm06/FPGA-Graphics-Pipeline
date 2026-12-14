#!/usr/bin/env python3
"""
ppm_tool.py : helpers for the images the testbenches dump (standard library only)

  python ppm_tool.py png   <in.ppm> [out.png]   convert PPM -> PNG (opens in Windows Photos)
  python ppm_tool.py check <in.ppm>             compare against the Python model of the test card
  python ppm_tool.py ref   <out.ppm> [W H]      write the expected test card (default 160x120)

`check` works for both the 160x120 framebuffer dump and the 640x480 frame
captured from the VGA pins (it scales the model up by 4 for the latter).
"""
import struct
import sys
import zlib


# ---------------------------------------------------------------------------
# PPM read / write (P3 = ASCII, P6 = binary)
# ---------------------------------------------------------------------------
def read_ppm(path):
    with open(path, "rb") as f:
        data = f.read()
    # strip comments, split into tokens for the header
    magic = data[:2]
    if magic == b"P3":
        toks = [t for line in data.decode().splitlines()
                if not line.startswith("#") for t in line.split()]
        w, h, maxv = int(toks[1]), int(toks[2]), int(toks[3])
        vals = list(map(int, toks[4:4 + w * h * 3]))
    elif magic == b"P6":
        toks, pos = [], 2
        while len(toks) < 3:
            while data[pos:pos + 1].isspace():
                pos += 1
            start = pos
            while not data[pos:pos + 1].isspace():
                pos += 1
            toks.append(int(data[start:pos]))
        w, h, maxv = toks
        pos += 1
        vals = list(data[pos:pos + w * h * 3])
    else:
        raise ValueError(f"{path}: not a PPM file")
    if len(vals) != w * h * 3:
        raise ValueError(f"{path}: expected {w*h*3} values, got {len(vals)} (sim cut short?)")
    pixels = [tuple(vals[i:i + 3]) for i in range(0, len(vals), 3)]
    return w, h, pixels


def write_ppm(path, w, h, pixels):
    with open(path, "w") as f:
        f.write(f"P3\n{w} {h}\n255\n")
        for r, g, b in pixels:
            f.write(f"{r} {g} {b}\n")


def write_png(path, w, h, pixels):
    raw = bytearray()
    for y in range(h):
        raw.append(0)                       # filter type: none
        for r, g, b in pixels[y * w:(y + 1) * w]:
            raw += bytes((r, g, b))

    def chunk(tag, body):
        c = struct.pack(">I", len(body)) + tag + body
        return c + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


# ---------------------------------------------------------------------------
# Python model of rtl/test_pattern.v (same integer maths)
# ---------------------------------------------------------------------------
BARS = [0xFFF, 0xFF0, 0x0FF, 0x0F0, 0xF0F, 0xF00, 0x00F, 0x000]


def test_card_rgb444(w=160, h=120):
    bar_w, step_w, ramp_y = w // 8, w // 16, (2 * h) // 3
    out = []
    for y in range(h):
        for x in range(w):
            if x == 0 or x == w - 1 or y == 0 or y == h - 1:
                c = 0xF80
            elif y >= ramp_y:
                g = (x // step_w) & 0xF
                c = (g << 8) | (g << 4) | g
            else:
                c = BARS[min(x // bar_w, 7)]
            out.append(c)
    return out


def rgb444_to_888(c):
    return (((c >> 8) & 0xF) * 17, ((c >> 4) & 0xF) * 17, (c & 0xF) * 17)


def test_card(w=160, h=120, scale=1):
    small = [rgb444_to_888(c) for c in test_card_rgb444(w, h)]
    if scale == 1:
        return small
    return [small[(y // scale) * w + (x // scale)]
            for y in range(h * scale) for x in range(w * scale)]


# ---------------------------------------------------------------------------
def cmd_png(args):
    src = args[0]
    dst = args[1] if len(args) > 1 else src.rsplit(".", 1)[0] + ".png"
    w, h, px = read_ppm(src)
    write_png(dst, w, h, px)
    print(f"{src} -> {dst}")


def cmd_check(args):
    w, h, px = read_ppm(args[0])
    scale = 4 if (w, h) == (640, 480) else 1
    expected = test_card(w // scale, h // scale, scale)
    bad = [(i % w, i // w, got, exp)
           for i, (got, exp) in enumerate(zip(px, expected)) if got != exp]
    if not bad:
        print(f"MATCH: {args[0]} == Python model ({w}x{h}, every pixel)")
        return 0
    print(f"MISMATCH: {len(bad)} of {w*h} pixels differ in {args[0]}. First few:")
    for x, y, got, exp in bad[:10]:
        print(f"  ({x},{y}) got {got} expected {exp}")
    return 1


def cmd_ref(args):
    w = int(args[1]) if len(args) > 2 else 160
    h = int(args[2]) if len(args) > 2 else 120
    write_ppm(args[0], w, h, test_card(w, h))
    print(f"wrote {args[0]} ({w}x{h})")


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("png", "check", "ref"):
        print(__doc__)
        sys.exit(2)
    cmd = {"png": cmd_png, "check": cmd_check, "ref": cmd_ref}[sys.argv[1]]
    sys.exit(cmd(sys.argv[2:]) or 0)
