#!/usr/bin/env python3
"""Chroma-key generated art into transparent PNG imagesets.

Sources live in art_src/generated/*.jpg (copied from the image generator output).
Keyed symbols are cropped to content, padded to a square and resized.
"""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "art_src" / "generated"
XCASSETS = ROOT / "VolcanixCoins" / "Resources" / "Assets.xcassets"

# name -> (source file, key colour, output size)
KEYED = {
    "vc_coin_gold": ("gen_coin_gold.jpg", "green", 384),
    "vc_coin_red": ("gen_coin_red.jpg", "green", 384),
    "vc_coin_mini": ("gen_coin_mini.jpg", "magenta", 384),
    "vc_coin_minor": ("gen_coin_minor.jpg", "green", 384),
    "vc_coin_major": ("gen_coin_major.jpg", "green", 384),
    "vc_orb_mystery": ("gen_orb_mystery.jpg", "green", 384),
    "vc_orb_mystery_jp": ("gen_orb_mystery_jp.jpg", "green", 384),
    "vc_collect": ("gen_collect_vortex.jpg", "green", 384),
    "vc_volcano": ("gen_volcano.jpg", "green", 512),
}

# name -> (source file, max long side)
OPAQUE = {
    "vc_bg_purple_v": ("gen_bg_purple_v.jpg", 1536),
    "vc_bg_purple_h": ("gen_bg_purple_h.jpg", 1536),
    "vc_bg_red_v": ("gen_bg_red_v.jpg", 1536),
    "vc_bg_red_h": ("gen_bg_red_h.jpg", 1536),
}


def save_imageset(name: str, img: Image.Image):
    iset = XCASSETS / f"{name}.imageset"
    iset.mkdir(parents=True, exist_ok=True)
    filename = f"{name}.png"
    img.save(iset / filename, "PNG", optimize=True)
    (iset / "Contents.json").write_text(
        json.dumps(
            {
                "images": [{"filename": filename, "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
    )


def key_out(img: Image.Image, key: str) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if key == "green":
        spill = g - np.maximum(r, b)
    else:
        spill = np.minimum(r, b) - g
    # Background reference = median dominance along the image border.
    border = np.concatenate([spill[0], spill[-1], spill[:, 0], spill[:, -1]])
    bg = float(np.median(border))
    lo, hi = 0.12 * bg, 0.62 * bg
    alpha = 1.0 - np.clip((spill - lo) / max(hi - lo, 1.0), 0.0, 1.0)

    # Despill: pull the key channel(s) back to neutral on semi-keyed pixels.
    if key == "green":
        g = np.where(spill > 0, np.maximum(r, b), g)
    else:
        s = np.maximum(spill, 0)
        r, b = r - s, b - s
    out = np.dstack([r, g, b, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def crop_square(img: Image.Image, size: int) -> Image.Image:
    alpha = np.asarray(img.getchannel("A"))
    ys, xs = np.where(alpha > 24)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    cropped = img.crop((x0, y0, x1, y1))
    side = int(max(cropped.width, cropped.height) * 1.04)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(cropped, ((side - cropped.width) // 2, (side - cropped.height) // 2))
    return canvas.resize((size, size), Image.LANCZOS)


def main():
    gen_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    SRC.mkdir(parents=True, exist_ok=True)
    if gen_dir:
        for f in gen_dir.glob("gen_*.jpg"):
            shutil.copy2(f, SRC / f.name)

    for name, (src, key, size) in KEYED.items():
        img = Image.open(SRC / src)
        save_imageset(name, crop_square(key_out(img, key), size))
        print("keyed", name)

    for name, (src, long_side) in OPAQUE.items():
        img = Image.open(SRC / src).convert("RGB")
        scale = long_side / max(img.size)
        if scale < 1:
            img = img.resize((int(img.width * scale), int(img.height * scale)), Image.LANCZOS)
        save_imageset(name, img)
        print("bg", name)


if __name__ == "__main__":
    main()
