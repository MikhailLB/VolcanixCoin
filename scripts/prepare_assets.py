#!/usr/bin/env python3
"""Prepare all visual assets for Volcanix Coins into Assets.xcassets."""

import json
import os
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC_GAME = ROOT / "Volcanix_Coins_assets" / "Volcanix_Coins_gameplay_assets"
SRC_ADD = ROOT / "Volcanix_Coins_assets" / "Volcanix_Coins_additional_assets"
XCASSETS = ROOT / "VolcanixCoins" / "Resources" / "Assets.xcassets"


def ensure_dir(p: Path):
    p.mkdir(parents=True, exist_ok=True)


def write_json(path: Path, data: dict):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def save_imageset(name: str, img: Image.Image):
    iset = XCASSETS / f"{name}.imageset"
    ensure_dir(iset)
    filename = f"{name}.png"
    img.save(iset / filename, "PNG", optimize=True)
    write_json(
        iset / "Contents.json",
        {
            "images": [
                {
                    "filename": filename,
                    "idiom": "universal",
                    "scale": "1x",
                },
                {"idiom": "universal", "scale": "2x"},
                {"idiom": "universal", "scale": "3x"},
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def find_alpha_bands(img: Image.Image, axis: int, threshold: int = 12):
    """Find contiguous non-empty bands along X (axis=0) or Y (axis=1)."""
    rgba = img.convert("RGBA")
    alpha = rgba.getchannel("A")
    w, h = alpha.size
    data = alpha.tobytes()

    if axis == 0:
        has_ink = [False] * w
        for y in range(h):
            row_off = y * w
            for x in range(w):
                if data[row_off + x] > threshold:
                    has_ink[x] = True
    else:
        has_ink = [False] * h
        for y in range(h):
            row_off = y * w
            for x in range(w):
                if data[row_off + x] > threshold:
                    has_ink[y] = True
                    break

    bands = []
    start = None
    for idx, val in enumerate(has_ink):
        if val and start is None:
            start = idx
        elif not val and start is not None:
            if idx - start >= 8:
                bands.append((start, idx))
            start = None
    if start is not None and len(has_ink) - start >= 8:
        bands.append((start, len(has_ink)))
    return bands


def trim_alpha(img: Image.Image, pad: int = 2) -> Image.Image:
    rgba = img.convert("RGBA")
    bbox = rgba.getbbox()
    if not bbox:
        return rgba
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(rgba.width, bbox[2] + pad)
    y1 = min(rgba.height, bbox[3] + pad)
    return rgba.crop((x0, y0, x1, y1))


def main():
    ensure_dir(XCASSETS)
    write_json(XCASSETS / "Contents.json", {"info": {"author": "xcode", "version": 1}})

    # 1. AppIcon (1024x1024 RGB PNG, no alpha allowed by App Store)
    icon_src = Image.open(SRC_ADD / "Icon.webp").convert("RGB")
    icon_1024 = icon_src.resize((1024, 1024), Image.Resampling.LANCZOS)
    appicon_dir = XCASSETS / "AppIcon.appiconset"
    ensure_dir(appicon_dir)
    icon_1024.save(appicon_dir / "AppIcon-1024.png", "PNG", optimize=True)
    write_json(
        appicon_dir / "Contents.json",
        {
            "images": [
                {
                    "filename": "AppIcon-1024.png",
                    "idiom": "universal",
                    "platform": "ios",
                    "size": "1024x1024",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )

    # 2. Direct single-image assets (excluding Notifications screens per spec)
    direct_map = {
        "loading_vertical": SRC_ADD / "Vertical_Loading_Screen.webp",
        "loading_horizontal": SRC_ADD / "Horizontal_Loading_Screen.webp",
        "game_logo": SRC_ADD / "Game_name.webp",
        "game_icon": SRC_ADD / "Icon.webp",
        "bg_game": SRC_GAME / "game_background.webp",
        "bg_levels": SRC_GAME / "lvls_background.webp",
        "bg_game_over": SRC_GAME / "game_over_background.webp",
        "sym_crystal_red": SRC_GAME / "game_asset_1_crystall.webp",
        "sym_crystal_blue": SRC_GAME / "game_asset_2_crystall.webp",
        "sym_crystal_purple": SRC_GAME / "game_asset_3_crystall.webp",
        "sym_volcano": SRC_GAME / "game_asset_4_volcano.webp",
        "sym_stone": SRC_GAME / "game_asset_5_stone.webp",
        "sym_gold": SRC_GAME / "game_asset_6_gold.webp",
        "sym_compass": SRC_GAME / "game_asset_7_compas.webp",
        "sym_lantern": SRC_GAME / "game_asset_8.webp",
        "ui_btn_bet": SRC_GAME / "button_bet_coins.webp",
        "ui_btn_coins": SRC_GAME / "button_coins.webp",
        "ui_btn_goal": SRC_GAME / "button_goal.webp",
        "ui_btn_level": SRC_GAME / "button_level.webp",
        "ui_btn_play": SRC_GAME / "button_plus_minus-1.webp",
        "ui_btn_menu": SRC_GAME / "menu_button.webp",
        "ui_btn_next_lvl": SRC_GAME / "next_lvl_button.webp",
        "ui_btn_restart": SRC_GAME / "restart_button.webp",
        "banner_level_complete": SRC_GAME / "level_complete.webp",
        "banner_level_lost": SRC_GAME / "level_lost.webp",
    }

    for name, src in direct_map.items():
        img = Image.open(src)
        if img.mode == "RGBA" and not name.startswith("bg_") and not name.startswith("loading_"):
            img = trim_alpha(img, pad=4)
        save_imageset(name, img)

    # 3. Slice coins_assets.webp -> coin_single, coin_stack_med, coin_stack_large
    coins_img = Image.open(SRC_GAME / "coins_assets.webp").convert("RGBA")
    coin_bands = find_alpha_bands(coins_img, axis=0)
    print("coins_assets bands:", coin_bands)
    coin_names = ["coin_single", "coin_stack_med", "coin_stack_large"]
    if len(coin_bands) == 3:
        for nm, (x0, x1) in zip(coin_names, coin_bands):
            crop = trim_alpha(coins_img.crop((x0, 0, x1, coins_img.height)), pad=4)
            save_imageset(nm, crop)
    else:
        step = coins_img.width // 3
        for idx, nm in enumerate(coin_names):
            crop = trim_alpha(coins_img.crop((idx * step, 0, (idx + 1) * step, coins_img.height)), pad=4)
            save_imageset(nm, crop)

    # 4. Slice button_plus_minus.webp -> ui_btn_minus, ui_btn_plus
    pm_img = Image.open(SRC_GAME / "button_plus_minus.webp").convert("RGBA")
    pm_bands = find_alpha_bands(pm_img, axis=0)
    print("plus_minus bands:", pm_bands)
    if len(pm_bands) == 2:
        save_imageset("ui_btn_minus", trim_alpha(pm_img.crop((pm_bands[0][0], 0, pm_bands[0][1], pm_img.height)), pad=2))
        save_imageset("ui_btn_plus", trim_alpha(pm_img.crop((pm_bands[1][0], 0, pm_bands[1][1], pm_img.height)), pad=2))
    else:
        mid = pm_img.width // 2
        save_imageset("ui_btn_minus", trim_alpha(pm_img.crop((0, 0, mid, pm_img.height)), pad=2))
        save_imageset("ui_btn_plus", trim_alpha(pm_img.crop((mid, 0, pm_img.width, pm_img.height)), pad=2))

    # 5. Slice game_frame_asset.webp -> ui_frame_filled, ui_frame_open
    frame_img = Image.open(SRC_GAME / "game_frame_asset.webp").convert("RGBA")
    f_bands = find_alpha_bands(frame_img, axis=0)
    print("game_frame bands:", f_bands)
    if len(f_bands) == 2:
        save_imageset("ui_frame_filled", trim_alpha(frame_img.crop((f_bands[0][0], 0, f_bands[0][1], frame_img.height)), pad=4))
        save_imageset("ui_frame_open", trim_alpha(frame_img.crop((f_bands[1][0], 0, f_bands[1][1], frame_img.height)), pad=4))
    else:
        mid = frame_img.width // 2
        save_imageset("ui_frame_filled", trim_alpha(frame_img.crop((0, 0, mid, frame_img.height)), pad=4))
        save_imageset("ui_frame_open", trim_alpha(frame_img.crop((mid, 0, frame_img.width, frame_img.height)), pad=4))

    # 6. Slice 5x4 level sheets (lvls_buttons_open.webp & lvls_buttons_lock.webp) -> lvl_open_1..20, lvl_lock_1..20
    for prefix, fname in [("lvl_open", "lvls_buttons_open.webp"), ("lvl_lock", "lvls_buttons_lock.webp")]:
        sheet = Image.open(SRC_GAME / fname).convert("RGBA")
        xb = find_alpha_bands(sheet, axis=0, threshold=90)
        yb = find_alpha_bands(sheet, axis=1, threshold=90)
        print(f"{fname}: x={len(xb)} bands {xb}, y={len(yb)} bands {yb}")
        if len(xb) == 5 and len(yb) == 4:
            idx = 1
            for y0, y1 in yb:
                for x0, x1 in xb:
                    pad_x = 6
                    pad_y = 6
                    cx0 = max(0, x0 - pad_x)
                    cy0 = max(0, y0 - pad_y)
                    cx1 = min(sheet.width, x1 + pad_x)
                    cy1 = min(sheet.height, y1 + pad_y)
                    tile = trim_alpha(sheet.crop((cx0, cy0, cx1, cy1)), pad=2)
                    save_imageset(f"{prefix}_{idx}", tile)
                    idx += 1
        else:
            cw = sheet.width / 5.0
            ch = sheet.height / 4.0
            idx = 1
            for r in range(4):
                for c in range(5):
                    tile = trim_alpha(
                        sheet.crop((int(c * cw), int(r * ch), int((c + 1) * cw), int((r + 1) * ch))),
                        pad=2,
                    )
                    save_imageset(f"{prefix}_{idx}", tile)
                    idx += 1

    print("Assets prepared successfully in", XCASSETS)


if __name__ == "__main__":
    main()
