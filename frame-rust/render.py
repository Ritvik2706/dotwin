#!/usr/bin/env python3
"""Turns a dark still wallpaper into a seamless looping video for frame-rust.

    python3 render.py <image> <out.mp4>

Needs numpy, OpenCV and ffmpeg. Everything moves on whole periods of the loop,
so the last frame runs into the first. Tuned for wallhaven-zpqr1w: the wing
sway's pivot and range (WING_*) are that picture's.
"""
import subprocess
import sys
from multiprocessing import Pool

import cv2
import numpy as np

K = 2   # 1 renders 1920x1080, 2 renders 4K; the lengths below are for 1
W, H, FPS, SECONDS = 1920 * K, 1080 * K, 30, 12
N = FPS * SECONDS
TAU = 2 * np.pi
WING_PIVOT = (1045.0 * K, 385.0 * K)
WING_FROM, WING_TO = 1035.0 * K, 1170.0 * K   # sway fades in across these x
WING_DEGREES = 1.1

cv2.setNumThreads(1)
img = cv2.imread(sys.argv[1], cv2.IMREAD_COLOR)
if img is None:
    sys.exit(f"can't read {sys.argv[1]}")
base = cv2.resize(img, (W, H), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
X, Y = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))
ramp = np.clip((X - WING_FROM) / (WING_TO - WING_FROM), 0, 1)
ramp = ramp * ramp * (3 - 2 * ramp)

rng = np.random.default_rng(7)
DUST = 70
dust = dict(x=rng.uniform(0, W, DUST), y=rng.uniform(0, H, DUST), rise=rng.uniform(40, 150, DUST) * K,
            sway=rng.uniform(4, 16, DUST) * K, phase=rng.uniform(0, 1, DUST),
            size=rng.uniform(0.7, 1.7, DUST) * K, light=rng.uniform(0.15, 0.6, DUST))


def frame(i):
    t = i / N
    # Wings: a small rotation about the shoulder; the whole figure floats a little.
    a = np.deg2rad(WING_DEGREES) * np.sin(TAU * t) * ramp
    dx, dy = X - WING_PIVOT[0], Y - WING_PIVOT[1]
    bob = 2.5 * K * np.sin(TAU * t + 0.8)
    art = cv2.remap(base, (X + a * dy).astype(np.float32), (Y - a * dx + bob).astype(np.float32),
                    cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    art = np.clip(art, 0, 1)

    # Chrome: soft bands of light travelling diagonally over the artwork.
    wave = 0.5 + 0.5 * np.sin(TAU * ((X * 0.8 + Y) / (620 * K) - 2 * t))
    out = art * (0.72 + 0.38 * wave ** 3)[..., None]

    # Glow, breathing twice per loop.
    small = cv2.resize(out, (W // (4 * K), H // (4 * K)), interpolation=cv2.INTER_AREA)
    halo = cv2.GaussianBlur(small, (0, 0), 4) * 0.35 + cv2.GaussianBlur(small, (0, 0), 16) * 0.45
    out = out + cv2.resize(halo, (W, H), interpolation=cv2.INTER_LINEAR) * (0.75 + 0.35 * np.sin(2 * TAU * t))

    # Dust: each speck lives for one loop, fading in and out at its own time.
    for x, y, rise, sway, ph, size, light in zip(*dust.values()):
        life = (t + ph) % 1
        px, py = x + sway * np.sin(TAU * life), y - rise * life
        reach = 7 * K
        side = 2 * reach + 1
        x0, y0 = int(px) - reach, int(py) - reach
        if x0 < 0 or y0 < 0 or x0 + side > W or y0 + side > H:
            continue
        gx, gy = np.arange(x0, x0 + side) - px, np.arange(y0, y0 + side) - py
        spot = np.exp(-(gx[None] ** 2 + gy[:, None] ** 2) / (2 * size ** 2))
        out[y0:y0 + side, x0:x0 + side] += (spot * light * np.sin(np.pi * life) ** 2)[..., None].astype(np.float32)

    # Half a level of noise hides banding in the glow; black stays black.
    noise = np.random.default_rng(i).uniform(-0.5, 0.5, (H, W, 1)).astype(np.float32)
    return np.clip(out * 255 + noise * (out > 0.002), 0, 255).round().astype(np.uint8).tobytes()


if __name__ == "__main__":
    enc = subprocess.Popen(
        ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{W}x{H}",
         "-r", str(FPS), "-i", "-", "-vf", "scale=out_color_matrix=bt709:out_range=tv",
         "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p",
         "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
         "-threads", "6", "-movflags", "+faststart", sys.argv[2]], stdin=subprocess.PIPE)
    with Pool(8 // K) as pool:
        for data in pool.imap(frame, range(N), chunksize=2):
            enc.stdin.write(data)
    enc.stdin.close()
    sys.exit(enc.wait())
