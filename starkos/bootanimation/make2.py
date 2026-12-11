#!/usr/bin/env python3
"""StarkOS boot animation v2: user's Stark Industries logo, white on black.
part0 (once): letters typed one by one, then the swoosh draws from the last letter
(diagonal tip, bottom right) up and back along the top line to the first letter.
part1 (loop until boot completes): finished logo, static.
"""
import os, shutil, zipfile
import numpy as np
from PIL import Image
from scipy import ndimage

D = os.path.dirname(os.path.abspath(__file__))
FPS, BOX_W, BOX_H, LOGO_W = 30, 1080, 360, 960
SLANT, YBASE = 0.32, 161
CUTS = [90, 145, 266, 366, 490, 552, 666, 769, 871, 950, 1028, 1123, 1164, 1240]  # sheared-x letter boundaries
TYPE_GAP = 3       # frames between letters
SPACE_GAP = 4      # extra pause at the space after STARK
FADE = 2           # frames a letter takes to appear
SWOOSH_F = 24      # frames to draw the swoosh
HOLD_F = 12        # frames holding the full logo at the end of part0

a = np.array(Image.open(os.path.join(D, "logo_src.png")).convert("RGBA")).astype(np.float32)
alpha = (a[..., 3] / 255.0) * (1.0 - a[..., :3].mean(-1) / 255.0)  # ink coverage (keeps antialiasing)
ink = alpha > 0.02
lab, _ = ndimage.label(ink)
sw_id = np.bincount(lab[ink]).argmax() if False else None
# swoosh = the component spanning the widest x range
objs = ndimage.find_objects(lab)
sw_id = 1 + int(np.argmax([s[1].stop - s[1].start for s in objs]))
H, W = alpha.shape
yy, xx = np.mgrid[0:H, 0:W]
swoosh = lab == sw_id
letters = ink & ~swoosh
letter_idx = np.searchsorted(CUTS, xx + (yy - YBASE) * SLANT)  # 0..14

# swoosh path: tip near last letter -> top-right corner -> along top line to the left end
sy, sx = np.nonzero(swoosh)
tip = (sx[sy.argmax()], sy.max())                  # lowest point = diagonal tip
corner = (sx.max(), sy[sx.argmax()])               # rightmost point
left = (sx.min(), sy[sx.argmin()])                 # left end of top line
P = np.array([tip, corner, left], np.float32)
seg_len = np.linalg.norm(P[1:] - P[:-1], axis=1)
total = seg_len.sum()


def arc_param(px, py):
    best_d, best_s = None, None
    acc = 0.0
    for i in range(2):
        a0, a1 = P[i], P[i + 1]
        v = a1 - a0
        t = np.clip(((px - a0[0]) * v[0] + (py - a0[1]) * v[1]) / (v @ v), 0, 1)
        d = (px - (a0[0] + t * v[0])) ** 2 + (py - (a0[1] + t * v[1])) ** 2
        s = acc + t * seg_len[i]
        if best_d is None:
            best_d, best_s = d, s
        else:
            m = d < best_d
            best_d = np.where(m, d, best_d); best_s = np.where(m, s, best_s)
        acc += seg_len[i]
    return best_s / total


sw_t = np.full(alpha.shape, 2.0, np.float32)
sw_t[swoosh] = arc_param(xx[swoosh].astype(np.float32), yy[swoosh].astype(np.float32))

# letter appearance frames
starts, f = [], 6  # small black lead-in
for i in range(15):
    starts.append(f)
    f += TYPE_GAP + (SPACE_GAP if i == 4 else 0)
type_end = starts[-1] + FADE
sw_start = type_end + 4
n0 = sw_start + SWOOSH_F + HOLD_F


def ease(t):
    t = np.clip(t, 0, 1)
    return 1 - (1 - t) ** 3  # ease-out


def frame(fi):
    lv = np.zeros(15, np.float32)
    for i, s in enumerate(starts):
        lv[i] = np.clip((fi - s + 1) / FADE, 0, 1)
    cov = alpha * np.where(letters, lv[letter_idx], 0)
    prog = ease((fi - sw_start) / SWOOSH_F)
    if prog > 0:
        edge = 0.01  # soft leading edge
        cov = cov + alpha * swoosh * np.clip((prog - sw_t) / edge + 1, 0, 1) * (prog > 0)
    g = (np.clip(cov, 0, 1) * 255).astype(np.uint8)
    img = Image.fromarray(g, "L")
    lh = int(round(H * LOGO_W / W))
    img = img.resize((LOGO_W, lh), Image.LANCZOS)
    box = Image.new("L", (BOX_W, BOX_H), 0)
    box.paste(img, ((BOX_W - LOGO_W) // 2, (BOX_H - lh) // 2))
    return box.convert("RGB")


def main():
    out = os.path.join(D, "build2")
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(os.path.join(out, "part0")); os.makedirs(os.path.join(out, "part1"))
    for i in range(n0):
        frame(i).save(os.path.join(out, "part0", f"{i:04d}.png"), optimize=True)
    frame(n0 + 100).save(os.path.join(out, "part1", "0000.png"), optimize=True)
    with open(os.path.join(out, "desc.txt"), "w") as fh:
        fh.write(f"{BOX_W} {BOX_H} {FPS}\nc 1 0 part0\np 0 0 part1\n")
    with zipfile.ZipFile(os.path.join(D, "bootanimation.zip"), "w", zipfile.ZIP_STORED) as z:
        z.write(os.path.join(out, "desc.txt"), "desc.txt")
        for part in ("part0", "part1"):
            for fn in sorted(os.listdir(os.path.join(out, part))):
                z.write(os.path.join(out, part, fn), f"{part}/{fn}")
    print("part0 frames", n0, f"({n0 / FPS:.1f}s)", "swoosh tip", tip, "corner", corner, "left", left)


if __name__ == "__main__":
    main()
