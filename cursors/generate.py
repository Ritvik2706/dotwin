#!/usr/bin/env python3
"""Builds the Island cursor sets into cursors/: python3 cursors/generate.py

island/ has an arrow; islandring/ is the same set with a lime dot instead, whose crosshair arms show links and loading,
and every shape in lime with a black edge, like the keyboard's keypress glow (kbrgb).

Made to go with the bar's black pill: soft black shapes with a clean white edge, all
drawn with one round pen. The arrow has no tail. Waiting is a small island with a drop
of light running through it, and resizing shows the edge being dragged between two
arrowheads. The hand for links is the one from the older Reliquary set, unchanged
(reliquary/ holds that set as built; its generator is in git history). Each .cur holds
32, 48 and 64 px images. Needs Pillow.
"""
import math
import struct
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).parent
SIZES = (32, 48, 64)
SS = 8                      # supersampling
GRID = 32                   # shapes are drawn on a 32x32 grid
EDGE = 1.0                  # white edge, in grid units: one whole pixel at 32 px
BLACK = (0, 0, 0, 255)
WHITE = (255, 255, 255, 255)
RED = (255, 40, 56, 255)
LIME = (101, 254, 8, 255)   # PRESS_COLOR in kbrgb/src/config.rs
FONT = '/mnt/c/Windows/Fonts/segoeuib.ttf'   # the help cursor's question mark
FRAMES = 36                 # of the waiting animation, at 30 a second


# A shape is (points, radius): the polygon through the points, drawn with a round pen
# of that radius, so every corner is soft. One point is a disc, two are a pill.

def turn(shape, degrees, centre=(16, 16)):
    points, r = shape
    a = math.radians(degrees)
    cx, cy = centre
    return [(cx + (x - cx) * math.cos(a) - (y - cy) * math.sin(a),
             cy + (x - cx) * math.sin(a) + (y - cy) * math.cos(a)) for x, y in points], r


def stamp(draw, shape, k, fill, grow=0):
    points, r = shape
    r = (r + grow) * k
    points = [(x * k, y * k) for x, y in points]
    if len(points) > 2:
        draw.polygon(points, fill=fill)
    for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
        length = math.hypot(x1 - x0, y1 - y0)
        if length:
            nx, ny = (y0 - y1) / length * r, (x1 - x0) / length * r
            draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=fill)
        draw.ellipse([x0 - r, y0 - r, x0 + r, y0 + r], fill=fill)


def render(size, layers, ink=BLACK, light=WHITE):
    """`layers` are (black shapes, white shapes on them, text), each over the one before.
    `ink` and `light` change the colours."""
    big = size * SS
    k = big / GRID
    out = Image.new('RGBA', (big, big), (255, 255, 255, 0))
    draw = ImageDraw.Draw(out)
    for shapes, details, text in layers:
        for shape in shapes:
            stamp(draw, shape, k, light, EDGE)
        for shape in shapes:
            stamp(draw, shape, k, ink)
        for shape in details:
            stamp(draw, shape, k, light)
        if text:
            char, x, y, height = text
            draw.text((x * k, y * k), char, font=ImageFont.truetype(FONT, round(height * k)), fill=light, anchor='mm')
    return out.resize((size, size), Image.LANCZOS)


ARROW = [(3.5, 3.5), (3.5, 18.6), (8.0, 14.3), (14.4, 13.7)], 1.5     # left side upright, like the usual pointer
ARROW_TIP = (2, 2)



# The pointer of islandring: a plain dot, lime with a black edge so it shows on anything.
# The user found a ring round it distracting and a soft glow ugly: keep it a clean dot.
DOT = [(16, 16)], 4.5


def render_lime(size, shapes, details=(), text=None):
    return render(size, [(shapes, details, text)], LIME, BLACK)


def arms(inner, outer, pen=1, degrees=0):
    arm = [(16, 16 - inner), (16, 16 - outer)], pen
    return [turn(arm, degrees + a) for a in (0, 90, 180, 270)]


def searching(phase, inner, outer, pen, shift):
    """The arms click round a quarter turn, moving `shift` outwards on the way, then rest."""
    t = min(1, phase / 0.6)
    t = t * t * (3 - 2 * t)
    out = shift * math.sin(math.pi * t)
    return arms(inner + out, outer + out, pen, 90 * t)


# Over something clickable the dot turns into a crosshair: it goes red and shrinks while
# four arms spring out of it. (dot's radius, arms' inner and outer ends) for each frame;
# the last one stays. Red from the first frame, so it reacts at once.
LOCK = [(4, 3.4, 6), (2.8, 4, 6.8), (1.9, 6, 8.7), (1.9, 5.3, 8)]
LOCK_TIMES = [1, 1, 2, 60 * 60 * 60]     # an .ani always loops, so hold for an hour


def with_red_dot(img, radius):
    img.alpha_composite(render(img.width, [([([(16, 16)], radius)], [], None)], RED, BLACK))
    return img


def render_lock(size, dot, inner, outer):
    return with_red_dot(render_lime(size, arms(inner, outer)), dot)


# Resizing and moving, without arrows: the dot stretches the way it can go and parts like
# liquid into drops that taper outwards, with a red dot left on the spot, as over links. (where a
# drop's round end is, its radius, how far its tip reaches, the neck's radius) for each
# frame; the last one stays.
FLOW = [(3, 3.3, 7, 3.9), (5.4, 3, 9.8, 1.3), (7.7, 2.8, 12.6, 0), (6.8, 2.9, 11.6, 0)]
FLOW_TIMES = LOCK_TIMES


def taper(x0, r0, x1, r1, steps=24):
    """Discs along the middle line from x0 to x1 to the left of the centre."""
    return [([(16 - x0 - (x1 - x0) * i / steps, 16)], r0 + (r1 - r0) * i / steps) for i in range(steps + 1)]


def flow(angles, at, r, tip, neck):
    four = len(angles) > 2
    if four:                # smaller drops, to fit
        at, r = at + 0.6, r * 0.72
    drop = taper(at, r, tip - 0.7, 0.7)
    if neck:
        drop += taper(0, neck, at, max(neck, r * 0.6))
    return [turn(disc, a) for a in angles for disc in drop]


def render_flow(size, angles, step):
    return with_red_dot(render_lime(size, flow(angles, *step)), 1.7)


def render_dot_help(size):
    out = render_lime(size, [DOT])
    out.alpha_composite(render_lime(size, [([(24.5, 24.5)], 5)], [], ('?', 24.5, 24.5, 9)))
    return out


# "Not allowed": the usual ring and slash.
BARRED = [([(16 + 7 * math.cos(a), 16 + 7 * math.sin(a)), (16 + 7 * math.cos(b), 16 + 7 * math.sin(b))], 1.1)
          for a, b in ((i * math.pi / 36, (i + 1) * math.pi / 36) for i in range(72))] + [([(11, 11), (21, 21)], 1.1)]


TEXT = [(16, 7.5), (16, 24.5)], 1
CROSS = [turn(([(16.5, 5.5), (16.5, 11.5)], 0.5), a, (16.5, 16.5)) for a in (0, 90, 180, 270)]
CROSS_DOT = [(16.5, 16.5)], 0.5
PEN = [(4.4, 27.6), (6.2, 21.6), (18.6, 9.2), (22.8, 13.4), (10.4, 25.8)], 1
PEN_BAND = [(16.4, 11.4), (20.6, 15.6)], 0.45
HEAD = [(5.2, 16), (9, 12.4), (9, 19.6)], 1             # points left
MOVE_HEAD = [(4, 16), (7.2, 13), (7.2, 19)], 1
MOVE = [turn(MOVE_HEAD, a) for a in (0, 90, 180, 270)] + [([(16, 16)], 1.5)]
DIVIDER = [(16, 12), (16, 20)], 1                        # the edge being dragged
UP = [(16, 4), (22.2, 17.4), (16, 14.6), (9.8, 17.4)], 1
NO = [(16, 16)], 8
NO_BAR = [(12.4, 12.4), (19.6, 19.6)], 1.1
PERSON = [([(16, 10.6)], 3.8), ([(11.2, 22.4), (12.6, 19.6), (19.4, 19.6), (20.8, 22.4)], 1.8)]


def pin():
    r = 6.4
    side = [(16 + r * math.cos(math.radians(a)), 11.4 + r * math.sin(math.radians(a))) for a in range(150, 391, 8)]
    return [(16, 26)] + side, 1


def island(cx, cy, half, r, phase):
    """A pill with a drop of light that runs end to end, stretching as it speeds up."""
    ease = lambda t: (1 - math.cos(2 * math.pi * t)) / 2
    head, tail = ease(phase), ease(phase - 0.09)
    drop = r * 0.42
    at = lambda t: cx - half + 2 * half * t
    # Thinner while it's long, so it seems to keep its volume.
    drop *= 1 - 0.3 * abs(head - tail) / 0.28
    return [([(cx - half, cy), (cx + half, cy)], r)], [([(at(tail), cy), (at(head), cy)], drop)], None


# For links: the back of a hand, middle finger up. The user likes it: leave it as it is.
# Light with a dark outline, like the macOS hand: at this size details only show on a
# light fill. Rounded rectangles as (left, top, right, bottom, radius); creases are the
# lines between the fingers.
HAND = [(9.3, 2, 12.7, 16, 1.7),      # middle finger
        (5, 9.8, 9.4, 17, 2.1),       # index, folded
        (12.6, 9.8, 16.8, 17, 2.1),   # ring, folded
        (16.2, 11.2, 19.8, 17, 1.8),  # little finger, folded
        (5, 13, 19.8, 20, 4),         # back of the hand
        (7.2, 17, 17.6, 23.5, 2)]     # wrist
CREASES = [(9.2, 11.4, 13.8), (12.8, 11.4, 13.8), (16.5, 12.4, 14.2)]
HAND_TIP = (11, 2)
HAND_EDGE = 0.7
HAND_LINE = (8, 8, 10, 255)
HAND_FILL = (246, 245, 248, 255)


def render_hand(size):
    big = size * SS
    k = big / GRID
    mask = Image.new('L', (big, big), 0)
    draw = ImageDraw.Draw(mask)
    for left, top, right, bottom, radius in HAND:
        draw.rounded_rectangle([left * k, top * k, right * k, bottom * k], radius * k, fill=255)
    edge = mask
    for _ in range(round(HAND_EDGE * k) // 3 + 1):
        edge = edge.filter(ImageFilter.MaxFilter(7))
    out = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    out.paste(HAND_LINE, mask=edge)
    out.paste(HAND_FILL, mask=mask)
    lines = ImageDraw.Draw(out)
    for x, top, bottom in CREASES:
        lines.rounded_rectangle([(x - 0.4) * k, top * k, (x + 0.4) * k, bottom * k], 0.4 * k, fill=HAND_LINE)
    return out.resize((size, size), Image.LANCZOS)


def dib(img):
    """One image in .cur form: header, BGRA rows bottom-up, then the AND mask."""
    w, h = img.size
    header = struct.pack('<IiiHHIIiiII', 40, w, h * 2, 1, 32, 0, 0, 0, 0, 0, 0)
    px = img.load()
    rows = bytearray()
    for y in range(h - 1, -1, -1):
        for x in range(w):
            r, g, b, a = px[x, y]
            rows += bytes((b, g, r, a))
    stride = ((w + 31) // 32) * 4
    return header + bytes(rows) + bytes(stride * h)


def cur(hot, draw):
    images = [(size, dib(draw(size))) for size in SIZES]
    data = struct.pack('<HHH', 0, 2, len(images))
    offset = 6 + 16 * len(images)
    for size, image in images:
        scale = size / GRID
        data += struct.pack('<BBBBHHII', size % 256, size % 256, 0, 0,
                            round(hot[0] * scale), round(hot[1] * scale), len(image), offset)
        offset += len(image)
    return data + b''.join(image for _, image in images)


def chunk(tag, body):
    return tag + struct.pack('<I', len(body)) + body + (b'\0' if len(body) % 2 else b'')


def ani(frames, jiffies):
    """frames are .cur files; `jiffies` is the time per frame, in 1/60 s, or a list of them."""
    rates = jiffies if isinstance(jiffies, list) else []
    jiffies = rates[0] if rates else jiffies
    head = struct.pack('<IIIIIIIII', 36, len(frames), len(frames), 0, 0, 0, 0, jiffies, 1)
    body = b'fram' + b''.join(chunk(b'icon', frame) for frame in frames)
    riff = b'ACON' + chunk(b'anih', head)
    if rates:
        riff += chunk(b'rate', struct.pack(f'<{len(rates)}I', *rates))
    riff += chunk(b'LIST', body)
    return b'RIFF' + struct.pack('<I', len(riff)) + riff


def still(hot, shapes, details=()):
    return cur(hot, lambda size: render(size, [(shapes, details, None)]))


def moving(hot, layers):
    """`layers` gives a frame's layers from its phase, 0 to 1."""
    return ani([cur(hot, lambda size: render(size, layers(i / FRAMES))) for i in range(FRAMES)], 2)


def main():
    middle = (16, 16)
    heads = lambda *angles: [turn(HEAD, a) for a in angles]
    resize = lambda a: still(middle, heads(a, a + 180) + [turn(DIVIDER, a)])
    arrow = ([ARROW], [], None)

    files = {
        'arrow.cur': still(ARROW_TIP, [ARROW]),
        'link.cur': cur(HAND_TIP, render_hand),
        'help.cur': cur(ARROW_TIP, lambda size: render(size, [arrow, ([([(21, 21)], 6)], [], ('?', 21, 21, 10))])),
        'text.cur': still(middle, [TEXT]),
        'cross.cur': still(middle, CROSS + [CROSS_DOT]),
        'pen.cur': still((3, 28), [PEN], [PEN_BAND]),
        'no.cur': still(middle, [NO], [NO_BAR]),
        'up.cur': still((16, 3), [UP]),
        'ew.cur': resize(0),
        'ns.cur': resize(90),
        'nwse.cur': resize(45),
        'nesw.cur': resize(-45),
        'move.cur': still(middle, MOVE),
        'pin.cur': still((16, 27), [pin()], [([(16, 11.4)], 2.6)]),
        'person.cur': still(middle, PERSON),
        'busy.ani': moving(middle, lambda t: [island(16, 16, 6.5, 5, t)]),
        'working.ani': moving(ARROW_TIP, lambda t: [arrow, island(20.5, 21.5, 4, 4, t)]),
    }
    lime = lambda hot, shapes, details=(): cur(hot, lambda size: render_lime(size, shapes, details))
    flowing = lambda *angles: ani([cur(middle, lambda size: render_flow(size, angles, step)) for step in FLOW], FLOW_TIMES)
    search = lambda shapes: ani([cur(middle, lambda size: render_lime(size, shapes(i / FRAMES)))
                                 for i in range(FRAMES)], 2)
    ring = {
        'link.ani': ani([cur(middle, lambda size: render_lock(size, *step)) for step in LOCK], LOCK_TIMES),
        'arrow.cur': cur(middle, lambda size: render_lime(size, [DOT])),
        'help.cur': cur(middle, render_dot_help),
        'text.cur': lime(middle, [TEXT]),
        'cross.cur': lime(middle, CROSS + [CROSS_DOT]),
        'pen.cur': lime((3, 28), [PEN], [PEN_BAND]),
        'no.cur': lime(middle, BARRED),
        'up.cur': lime((16, 3), [UP]),
        'ew.ani': flowing(0, 180),
        'ns.ani': flowing(90, 270),
        'nwse.ani': flowing(45, 225),
        'nesw.ani': flowing(-45, 135),
        'move.ani': flowing(0, 90, 180, 270),
        'pin.cur': lime((16, 27), [pin()], [([(16, 11.4)], 2.6)]),
        'person.cur': lime(middle, PERSON),
        # Loading in the background: the crosshair, still lime, turning.
        'working.ani': search(lambda t: [([(16, 16)], 1.9)] + searching(t, 5.3, 8, 1, 1.2)),
        # Busy: only the arms, bigger, since there's nothing to click with.
        'busy.ani': search(lambda t: searching(t, 5.5, 10.5, 1.5, -2)),
    }
    for folder, contents in (('island', files), ('islandring', ring)):
        (OUT / folder).mkdir(exist_ok=True)
        for old in (OUT / folder).glob('*.*'):
            if old.name not in contents:
                old.unlink()
        for name, data in contents.items():
            (OUT / folder / name).write_bytes(data)
        print(f'{len(contents)} cursors in {OUT / folder}')


if __name__ == '__main__':
    main()
