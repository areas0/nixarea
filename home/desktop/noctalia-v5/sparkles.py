#!/usr/bin/env python3
"""Cut glowing sparkles out of a wallpaper and make one breathing GIF per sparkle.

Used at build time by sparkles.nix. Each sparkle becomes a small GIF for
noctalia's `sticker` desktop widget, laid over the wallpaper. The loop never
goes idle: the sparkle's own pixels (cut from the wallpaper, so at level 0 they
are identical to it) dim and brighten smoothly, with a very slight swell, and an
optional stippled halo around it grows and fades with the same level. Two
harmonics of the loop period make the rhythm irregular, and each sparkle gets
its own period and phase so none beat in sync.

GIF transparency is on/off only, so a soft halo cannot be semi-transparent. It
is instead an opaque patch of the wallpaper with light screened in, quantised
with error diffusion so it reads as fine gradient grain.

usage: sparkles.py WALLPAPER OUTDIR SEEDS.json [--width 2560] [--height 1440]

SEEDS.json is a list of objects:
  name      file stem of the GIF
  x, y      a point on the sparkle, in output (screen) pixels
  kind      white | teal | orange | pink | violet | blue: which colour mask
            selects the sparkle
  r         only pixels within r of (x, y) count (default 400)
  reach     follow thin spikes out to their faded tips (default true; teal and
            orange only). Turn off to keep a sparkle to its bright core.
  period    loop length in ms (default 3600)
  phase     0..1 offset into the loop (default 0)
  dim       how far the colour darkens at the low point, 0..1 (default 0.3)
  whiten    how far it moves toward white at the high point, 0..1 (default 0.45)
  grow      extra scale at the high point (default 0.05)
  halo      halo radius in px, 0 for none (default 0)
  halo_gain strength of the halo's light at the high point, 0..1 (default 0.65)
  copy_blur blur (px) applied to the wallpaper copy under the halo (default 0.6);
            0 keeps fine texture, such as the eyes' glitter, at the cost of a
            crisper patch edge
  frame_ms  time per frame (default 80); larger means fewer frames, less memory

Writes OUTDIR/<name>.gif and OUTDIR/manifest.json mapping each name to the
GIF's centre (cx, cy) and size (w, h) in screen pixels; the top-left corner
(cx - w/2, cy - h/2) is always a whole pixel.
"""
import argparse
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

FRAME_MS = 80

def cover_crop(img, width, height):
    """Scale to cover and centre-crop: what noctalia's fill_mode = "crop" does."""
    s = max(width / img.width, height / img.height)
    sw, sh = round(img.width * s), round(img.height * s)
    scaled = img.resize((sw, sh), Image.LANCZOS)
    x0, y0 = (sw - width) // 2, (sh - height) // 2
    return scaled.crop((x0, y0, x0 + width, y0 + height))


def colour_masks(rgb):
    a = rgb.astype(np.float32) / 255
    mx, mn = a.max(2), a.min(2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(
        mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)
    ) * 60
    return {
        "white": (mx > 0.92) & (sat < 0.25),
        "teal": (sat > 0.35) & (mx > 0.65) & (hue > 140) & (hue < 190),
        "orange": (sat > 0.75) & (mx > 0.85) & (hue > 15) & (hue < 45),
        "pink": (sat > 0.40) & (mx > 0.88) & (hue > 285) & (hue < 345),
        "violet": (sat > 0.80) & (mx > 0.70) & (hue > 255) & (hue < 290),
        "blue": (sat > 0.60) & (mx > 0.50) & (hue > 190) & (hue < 215),
    }


def reach_masks(rgb):
    """Tolerant colour tests, used to follow a sparkle out to its faded tips.

    The strict masks stop where a thin spike fades and antialiases, so a long
    narrow arm would be cut short (and left outside the sprite's canvas).
    White has no tolerant version: its looser range leaks into pale skin.
    """
    a = rgb.astype(np.float32) / 255
    mx, mn = a.max(2), a.min(2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(
        mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)
    ) * 60
    return {
        "teal": (sat > 0.25) & (mx > 0.40) & (hue > 135) & (hue < 195),
        "orange": (sat > 0.50) & (mx > 0.35) & (hue > 12) & (hue < 50),
    }


def pick_component(mask, x, y, r, reach=None):
    yy, xx = np.ogrid[: mask.shape[0], : mask.shape[1]]
    mask = mask & ((xx - x) ** 2 + (yy - y) ** 2 <= r * r)
    mask = ndi.binary_opening(mask, iterations=1)
    lab, n = ndi.label(mask, structure=np.ones((3, 3)))
    if n == 0:
        return None
    if lab[y, x]:
        core = lab == lab[y, x]
    else:
        # Seed missed the sparkle by a few pixels: take the nearest component.
        _, (iy, ix) = ndi.distance_transform_edt(lab == 0, return_indices=True)
        core = lab == lab[iy[y, x], ix[y, x]]
    if reach is None:
        return core
    # Hysteresis: keep every tolerant-mask region that touches the core, so
    # thin spikes are followed out to their faded tips (still inside the disc).
    near = reach & ((xx - x) ** 2 + (yy - y) ** 2 <= r * r)
    lab2, _ = ndi.label(near, structure=np.ones((3, 3)))
    ids = np.unique(lab2[core & near])
    return core | np.isin(lab2, ids[ids > 0])


def level(t, phase):
    """Irregular but exactly periodic: t in [0, 1) over one loop -> [-1, 1]."""
    a = 2 * math.pi * (t + phase)
    return 0.72 * math.sin(a) + 0.28 * math.sin(3 * a + 1.3)


def _palette_from(pixels):
    """255-colour median-cut palette (as a P image) for an (N, 3) pixel list."""
    if len(pixels) == 0:
        pixels = np.zeros((1, 3), np.uint8)
    pad = (-len(pixels)) % 256
    pixels = np.concatenate([pixels, np.repeat(pixels[:1], pad, axis=0)])
    mosaic = Image.fromarray(pixels.reshape(-1, 256, 3).astype(np.uint8))
    pal_img = mosaic.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = pal_img.getpalette()[: 255 * 3]
    pal = pal + [0] * (768 - len(pal))
    pal_img.putpalette(pal)
    return pal_img, pal


def to_gif_frames(rgbs, alphas, flats, per_frame):
    """RGB frames + opacity masks -> palette images, index 255 transparent.

    `flats` marks the pixels that are flat colour (the sparkle's own body): they
    are mapped to the nearest palette entry as they are, so they stay clean. The
    rest (the soft halo) is error-diffused, which turns the limited palette into
    fine gradient grain instead of visible banding.

    With `per_frame` every frame gets its own palette, which fits a smooth halo
    much more closely than one palette shared by the whole loop (the halo's
    boundary has to match the wallpaper beneath it). That is only safe when the
    frames differ in their palette *indices*: Pillow merges consecutive frames
    whose indices match, and a flat-coloured sparkle with no halo quantises to
    the same indices every frame (only the palette would differ), collapsing the
    whole loop into one frame. Without a halo, one shared palette is used so that
    brightness changes show up as changed indices.
    """
    shared = None
    if not per_frame:
        shared = _palette_from(np.concatenate([f[a] for f, a in zip(rgbs, alphas)]))

    out = []
    for rgb, alpha, flat in zip(rgbs, alphas, flats):
        pal_img, pal = shared if shared else _palette_from(rgb[alpha])
        img = Image.fromarray(rgb)
        plain = np.array(img.quantize(palette=pal_img, dither=Image.Dither.NONE))
        grain = np.array(img.quantize(palette=pal_img, dither=Image.Dither.FLOYDSTEINBERG))
        idx = np.where(flat, plain, grain).astype(np.uint8)
        idx[~alpha] = 255
        frame = Image.fromarray(idx, "P")
        frame.putpalette(pal)
        frame.info["transparency"] = 255
        out.append(frame)
    return out


def make_sparkle(screen, masks, reaches, seed, width, height):
    x, y = int(seed["x"]), int(seed["y"])
    reach = reaches.get(seed["kind"]) if seed.get("reach", True) else None
    comp = pick_component(masks[seed["kind"]], x, y, seed.get("r", 400), reach)
    if comp is None:
        sys.exit(f"sparkles: no {seed['kind']} pixels near ({x}, {y}) for '{seed['name']}'")
    ys, xs = np.where(comp)
    bx0, bx1, by0, by1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    bw, bh = bx1 - bx0, by1 - by0

    grow = float(seed.get("grow", 0.05))
    halo = float(seed.get("halo", 0.0))
    halo_gain = float(seed.get("halo_gain", 0.65))
    dim = float(seed.get("dim", 0.30))
    whiten = float(seed.get("whiten", 0.45))
    period = float(seed.get("period", 3600))
    phase = float(seed.get("phase", 0.0))

    # Canvas: the sparkle at its largest scale plus room for the halo.
    smax = 1 + 2 * grow + 0.02
    margin = math.ceil(2.5 * halo) + 3
    cw = math.ceil(bw * smax) + 2 * margin
    ch = math.ceil(bh * smax) + 2 * margin
    cw += cw % 2
    ch += ch % 2
    cx, cy = (bx0 + bx1) / 2, (by0 + by1) / 2
    ox, oy = round(cx - cw / 2), round(cy - ch / 2)

    def grab(arr, fill):
        out = np.full((ch, cw) + arr.shape[2:], fill, dtype=arr.dtype)
        sx0, sy0 = max(ox, 0), max(oy, 0)
        sx1, sy1 = min(ox + cw, width), min(oy + ch, height)
        out[sy0 - oy : sy1 - oy, sx0 - ox : sx1 - ox] = arr[sy0:sy1, sx0:sx1]
        return out

    under = grab(screen, 0).astype(np.float32)
    m = grab(comp, False)

    # Spread the sparkle's own colours outward so scaling never drags in the
    # dark surroundings as a fringe.
    dist_out, (iy, ix) = ndi.distance_transform_edt(~m, return_indices=True)
    star_rgb = grab(screen, 0)[iy, ix]
    star_img = Image.fromarray(star_rgb)
    mask_img = Image.fromarray((m * 255).astype(np.uint8))
    # Soft coverage for antialiasing the sparkle's silhouette: the wallpaper's
    # own edge is antialiased, and a hard on/off edge would show as stair-steps.
    soft_img = Image.fromarray((ndi.gaussian_filter(m.astype(np.float32), 0.7) * 255).astype(np.uint8))
    glow_rgb = star_rgb[m].astype(np.float32).mean(0) if m.any() else np.full(3, 255.0)
    glow_rgb = glow_rgb + (255 - glow_rgb) * 0.25

    # The halo is a patch of the wallpaper itself with light screened in toward
    # the sparkle's colour. Opaque and smooth, because GIF's on/off transparency
    # can only fake a soft edge with isolated dots, which looks pixelated.
    # The copy is blurred a touch: noctalia samples the wallpaper through mipmaps
    # (a little softer than a sharp resample), and a crisper patch would show.
    # Its footprint is fixed across the loop (only the light changes), and it
    # ends where the light has faded below what the eye can see.
    if halo > 0:
        falloff = np.exp(-((dist_out / halo) ** 2)) * (dist_out > 0)
        footprint = (dist_out > 0) & (dist_out <= 2.2 * halo)
        copy_blur = float(seed.get("copy_blur", 0.6))
        under_soft = ndi.gaussian_filter(under, sigma=(copy_blur, copy_blur, 0)) if copy_blur > 0 else under

    def scaled(img, s, resample):
        big = img.resize((round(cw * s), round(ch * s)), resample)
        l, t = (big.width - cw) // 2, (big.height - ch) // 2
        return big.crop((l, t, l + cw, t + ch))

    # The part of the canvas that is on the screen (a sticker hanging off an
    # output edge would be positioned unpredictably). Scaling still happens
    # about the sparkle's own centre, so edge sparkles are simply clipped.
    vx0, vy0 = max(ox, 0), max(oy, 0)
    vx1, vy1 = min(ox + cw, width), min(oy + ch, height)
    vw, vh = vx1 - vx0, vy1 - vy0
    sl = (slice(vy0 - oy, vy1 - oy), slice(vx0 - ox, vx1 - ox))

    frame_ms = int(seed.get("frame_ms", FRAME_MS))
    n = max(8, round(period / frame_ms))
    rgbs, alphas, flats = [], [], []
    for i in range(n):
        lv = level(i / n, phase)
        s = 1 + grow * (1 + lv)  # 1.0 at the low point, 1 + 2*grow at the high
        c = np.asarray(scaled(star_img, s, Image.LANCZOS)).astype(np.float32)
        if lv >= 0:
            c = c + (255 - c) * (whiten * lv)
        else:
            c = c * (1 + dim * lv)
        al = np.asarray(scaled(mask_img, s, Image.BILINEAR)) >= 128

        out_rgb = c.clip(0, 255)
        out_a = al.copy()
        flat = al
        if halo > 0:
            # Never fully dark: the glow idles at 20% and peaks with the level.
            amount = halo_gain * (0.2 + 0.8 * (0.5 + 0.5 * lv)) * falloff
            lit = under_soft + (255 - under_soft) * (glow_rgb / 255) * amount[..., None]
            # The silhouette is blended into the opaque patch with soft coverage,
            # so its edge is antialiased instead of a hard transparency cut.
            cov = np.asarray(scaled(soft_img, s, Image.BILINEAR)).astype(np.float32)[..., None] / 255
            out_rgb = (lit * (1 - cov) + out_rgb * cov).clip(0, 255)
            out_a = footprint | (cov[..., 0] > 0.01)
            flat = cov[..., 0] >= 0.98
        rgbs.append(out_rgb.astype(np.uint8)[sl])
        alphas.append(out_a[sl])
        flats.append(flat[sl])
    frames = to_gif_frames(rgbs, alphas, flats, per_frame=halo > 0)
    durations = [frame_ms] * len(frames)
    return frames, durations, {"cx": vx0 + vw / 2, "cy": vy0 + vh / 2, "w": vw, "h": vh}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("wallpaper")
    ap.add_argument("outdir")
    ap.add_argument("seeds")
    ap.add_argument("--width", type=int, default=2560)
    ap.add_argument("--height", type=int, default=1440)
    args = ap.parse_args()

    screen = np.asarray(cover_crop(Image.open(args.wallpaper).convert("RGB"),
                                   args.width, args.height))
    masks = colour_masks(screen)
    reaches = reach_masks(screen)
    os.makedirs(args.outdir, exist_ok=True)
    manifest = {}
    for seed in json.load(open(args.seeds)):
        frames, durations, info = make_sparkle(screen, masks, reaches, seed, args.width, args.height)
        frames[0].save(
            os.path.join(args.outdir, seed["name"] + ".gif"),
            save_all=True, append_images=frames[1:], duration=durations,
            loop=0, disposal=2, optimize=False,
        )
        info["frames"] = len(frames)
        manifest[seed["name"]] = info
    with open(os.path.join(args.outdir, "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
