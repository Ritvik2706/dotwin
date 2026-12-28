#!/usr/bin/env python3
"""Makes the terminal's background: the wallpaper where a full-size window lies, softly blurred.

    python3 blur.py [wallpaper] [out.png]

Of a video it takes the first frame. Run it again after changing the wallpaper. STRENGTH is the blur in screen pixels.
"""
import sys
from pathlib import Path

import cv2

STRENGTH = 5
SCREEN = (1920, 1080)
LEFT, TOP, RIGHT, BOTTOM = 8, 48, 1912, 1072  # a window that fills the workspace

here = Path(__file__).parent
source = sys.argv[1] if len(sys.argv) > 1 else str(here / "zenitsu.mp4")
out = sys.argv[2] if len(sys.argv) > 2 else str(here / "terminal-blur.png")
img = cv2.imread(source, cv2.IMREAD_COLOR)
if img is None:
    img = cv2.VideoCapture(source).read()[1]
if img is None:
    sys.exit(f"can't read {source}")
# Fill the screen like the wallpaper app does: scale, then cut off what sticks out.
h, w = img.shape[:2]
scale = max(SCREEN[0] / w, SCREEN[1] / h)
img = cv2.resize(img, (round(w * scale), round(h * scale)), interpolation=cv2.INTER_AREA)
x, y = (img.shape[1] - SCREEN[0]) // 2, (img.shape[0] - SCREEN[1]) // 2
img = img[y : y + SCREEN[1], x : x + SCREEN[0]]
cv2.imwrite(out, cv2.GaussianBlur(img, (0, 0), STRENGTH)[TOP:BOTTOM, LEFT:RIGHT])
