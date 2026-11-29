"""
Yaoxi V22 Batch A Slicer & Seam Validator
Processes:
  1. yaoxi_terrain_tiles_32.png  -> 20 crisp 32x32 opaque ground & transition tiles
  2. yaoxi_cliff_tiles_32.png    -> 12 crisp hard-alpha 64x64 (2x2 tile) cliff, corner & stair modules
  3. yaoxi_water_waterfall_kit.png -> 4 seamless 32x32 jade water frames + shallow overlays + 2-phase aligned waterfall parts

Outputs production PNGs into: game/assets/sw/yaoxi_v22/{tiles,cliffs,water}/
Outputs visual seam & join QA sheet into: exp_V22_yaoxi/qa_batch_a_sheet.png
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(r"d:\开源游戏大赛\永昌古渡")
SRC = ROOT / "制作源/待入库/瑶溪V22_Images2.6"
OUT_BASE = ROOT / "game/assets/sw/yaoxi_v22"
EXP = ROOT / "实验_岩壁管线_20261126/exp_V22_yaoxi"
for sub in ("tiles", "cliffs", "water"):
    (OUT_BASE / sub).mkdir(parents=True, exist_ok=True)
EXP.mkdir(parents=True, exist_ok=True)


def crisp_resize_opaque(img: Image.Image, tw: int, th: int, n_colors: int = 24) -> Image.Image:
    """Downsample opaque pixel tile sharply and quantize slightly to remove interpolation blur."""
    # Area-box downsample preserves pixel clusters cleanly, then median-cut palette snaps soft halos
    small = img.convert("RGB").resize((tw, th), Image.Resampling.BOX)
    # Mild palette quantization keeps crisp pixel-art flatness without losing subtle grass/pebble shading
    q = small.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    return q


def crisp_resize_alpha(img: Image.Image, tw: int, th: int, alpha_thresh: int = 135, n_colors: int = 28) -> Image.Image:
    """Downsample transparent pixel sprite with hard 1-bit alpha (zero semi-transparent haze)."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    # Premultiply-safe color fill on transparent pixels (nearest solid neighbor color to prevent dark halo on BOX resize)
    a_mask = arr[:, :, 3] > 20
    rgb = arr[:, :, :3].copy()
    # Simple 4-direction bleed of solid colors into adjacent transparent pixels so BOX never mixes black/zero RGB
    for _ in range(4):
        empty = ~a_mask
        if not empty.any():
            break
        new_rgb = rgb.copy()
        new_mask = a_mask.copy()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            src_y = slice(max(0, -dy), arr.shape[0] - max(0, dy))
            src_x = slice(max(0, -dx), arr.shape[1] - max(0, dx))
            dst_y = slice(max(0, dy), arr.shape[0] - max(0, -dy))
            dst_x = slice(max(0, dx), arr.shape[1] - max(0, -dx))
            fill = empty[dst_y, dst_x] & a_mask[src_y, src_x]
            new_rgb[dst_y, dst_x][fill] = rgb[src_y, src_x][fill]
            new_mask[dst_y, dst_x] |= fill
        rgb, a_mask = new_rgb, new_mask

    small_rgb = Image.fromarray(rgb).resize((tw, th), Image.Resampling.BOX)
    small_a = rgba.split()[3].resize((tw, th), Image.Resampling.BOX)
    # Quantize RGB to crisp discrete pixel shades
    q_rgb = small_rgb.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out_arr = np.dstack([np.array(q_rgb), np.where(np.array(small_a) >= alpha_thresh, 255, 0).astype(np.uint8)])
    # Zero RGB on transparent pixels for clean compression
    out_arr[out_arr[:, :, 3] == 0] = [0, 0, 0, 0]
    return Image.fromarray(out_arr)


def tight_bbox(im: Image.Image, thresh: int = 128):
    a = np.array(im.convert("RGBA"))[:, :, 3]
    ys, xs = np.where(a >= thresh)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def slice_terrain():
    im = Image.open(SRC / "yaoxi_terrain_tiles_32.png").convert("RGB")
    w, h = im.size
    cols, rows = 5, 4
    names = [
        ["grass_0", "grass_1", "grass_2", "grass_3", "grass_4"],
        ["grass_5", "dirt_n", "dirt_e", "dirt_s", "dirt_w"],
        ["gravel_n", "gravel_e", "gravel_s", "gravel_w", "dirt_full"],
        ["creek_n", "creek_e", "creek_s", "creek_w", "clay_full"],
    ]
    # Sample canonical base grass RGB from top-left tile so every grass cell shares exact flat base color
    c0 = im.crop((4, 4, int(w / cols) - 4, int(h / rows) - 4))
    c0_arr = np.array(c0)
    base_grass = np.median(c0_arr.reshape(-1, 3), axis=0).astype(np.uint8)
    print(f"Canonical Yaoxi V22 base grass RGB: {tuple(int(x) for x in base_grass)}")

    tiles = {}
    for r in range(rows):
        for c in range(cols):
            # Inset 2px from cell boundaries to avoid any 1px neighbor bleed
            x0 = int(round(c * w / cols)) + 2
            x1 = int(round((c + 1) * w / cols)) - 2
            y0 = int(round(r * h / rows)) + 2
            y1 = int(round((r + 1) * h / rows)) - 2
            crop = im.crop((x0, y0, x1, y1))
            t = crisp_resize_opaque(crop, 32, 32, n_colors=20)
            # Harmonize flat grass pixels close to base_grass so seams between tiles are 100% invisible
            arr = np.array(t)
            dist = np.abs(arr.astype(np.int32) - base_grass.astype(np.int32)).max(axis=2)
            arr[dist <= 6] = base_grass
            t = Image.fromarray(arr)
            nm = names[r][c]
            t.save(OUT_BASE / "tiles" / f"{nm}.png")
            tiles[nm] = t
    # Synthesize a pure-pebble 32x32 gravel_full.png with ZERO grass green stripes!
    # Sample pure stone bands: top 8px of gravel_n, bottom 8px of gravel_s, left 8px of gravel_w, right 8px of gravel_e
    gn = np.array(tiles["gravel_n"])[:8, :, :]
    gs = np.array(tiles["gravel_s"])[24:, :, :]
    gw = np.transpose(np.array(tiles["gravel_w"])[:, :8, :], (1, 0, 2))
    ge = np.transpose(np.array(tiles["gravel_e"])[:, 24:, :], (1, 0, 2))
    gfull = np.vstack([gn, gw, gs, ge])[:32, :32, :].copy()
    # Replace any residual greenish pixels (G significantly higher than R and B) with median cool gravel stone
    r_c, g_c, b_c = gfull[:, :, 0].astype(int), gfull[:, :, 1].astype(int), gfull[:, :, 2].astype(int)
    green_mask = (g_c - r_c > 12) & (g_c - b_c > 12)
    stone_pixels = gfull[~green_mask]
    if green_mask.any() and len(stone_pixels) > 0:
        med_stone = np.median(stone_pixels, axis=0).astype(np.uint8)
        gfull[green_mask] = med_stone
    # Subtle horizontal shift on alternate bands to break vertical alignment patterns
    gfull[8:16] = np.roll(gfull[8:16], 11, axis=1)
    gfull[16:24] = np.roll(gfull[16:24], 21, axis=1)
    gfull[24:32] = np.roll(gfull[24:32], 5, axis=1)
    gf_im = Image.fromarray(gfull)
    gf_im.save(OUT_BASE / "tiles" / "gravel_full.png")
    tiles["gravel_full"] = gf_im
    print(f"Saved {len(tiles)} ground tiles (32x32) to {OUT_BASE / 'tiles'}")
    return tiles


def slice_cliffs():
    im = Image.open(SRC / "yaoxi_cliff_tiles_32.png").convert("RGBA")
    w, h = im.size
    cols, rows = 4, 3
    names = [
        ["cliff_straight", "cliff_left_end", "cliff_right_end", "cliff_foot"],
        ["cliff_conv_l", "cliff_conv_r", "cliff_conc_l", "cliff_conc_r"],
        ["stair_front", "stair_side_l", "stair_side_r", "stair_landing"],
    ]
    # Trim ragged left/right connecting edges so adjacent 64px cliff modules join with ZERO green gaps!
    edge_inset = {
        "cliff_straight": (10, 4),
        "cliff_left_end": (0, 6),
        "cliff_right_end": (8, 0),
        "cliff_foot": (6, 4),
        "cliff_conv_l": (0, 6),
        "cliff_conv_r": (6, 0),
        "cliff_conc_l": (6, 6),
        "cliff_conc_r": (6, 6),
        "stair_front": (6, 6),
        "stair_landing": (6, 6),
    }
    cliffs = {}
    for r in range(rows):
        for c in range(cols):
            x0 = int(round(c * w / cols))
            x1 = int(round((c + 1) * w / cols))
            y0 = int(round(r * h / rows))
            y1 = int(round((r + 1) * h / rows))
            cell = im.crop((x0, y0, x1, y1))
            bb = tight_bbox(cell, 128)
            if not bb:
                continue
            nm = names[r][c]
            in_l, in_r = edge_inset.get(nm, (0, 0))
            cropped = cell.crop((bb[0] + in_l, bb[1], bb[2] - in_r, bb[3]))
            if nm == "cliff_foot":
                out = crisp_resize_alpha(cropped, 64, 20, alpha_thresh=120, n_colors=22)
            else:
                # 64x64 = exact 2x2 tiles for 1 full tier drop (2 tiles high = 64px)
                out = crisp_resize_alpha(cropped, 64, 64, alpha_thresh=120, n_colors=26)
            # Guarantee full edge-to-edge solid rock fill on horizontal connectors so zero green sliver leaks through!
            if nm in ("cliff_straight", "stair_front", "cliff_foot"):
                arr = np.array(out)
                # Fill any transparent pixel at x=0..1 or x=62..63 on rock rows (y >= 10) from nearest solid neighbor
                start_y = 6 if nm == "cliff_foot" else 10
                for y in range(start_y, arr.shape[0]):
                    solid_xs = np.where(arr[y, :, 3] > 0)[0]
                    if len(solid_xs) > 0:
                        lx, rx = solid_xs[0], solid_xs[-1]
                        if lx > 0:
                            arr[y, :lx] = arr[y, lx]
                        if rx < arr.shape[1] - 1:
                            arr[y, rx + 1:] = arr[y, rx]
                out = Image.fromarray(arr)
            out.save(OUT_BASE / "cliffs" / f"{nm}.png")
            cliffs[nm] = out
    print(f"Saved {len(cliffs)} cliff/stair modules to {OUT_BASE / 'cliffs'}")
    return cliffs


def make_seamless_water_tile(tile_im: Image.Image) -> Image.Image:
    """Flatten vertical/horizontal exposure gradient and match border rows/cols so water tiles seamlessly with ZERO 32x32 grid lines."""
    arr = np.array(tile_im.convert("RGB")).astype(np.float32)  # (32, 32, 3)
    global_mean = arr.mean(axis=(0, 1))  # (3,)
    top_mean = arr[:4, :, :].mean(axis=(0, 1))
    bot_mean = arr[-4:, :, :].mean(axis=(0, 1))
    ramp_y = np.linspace(top_mean, bot_mean, 32)[:, None, :]  # (32, 1, 3)
    arr = arr - (ramp_y - global_mean[None, None, :]) * 0.85
    left_mean = arr[:, :4, :].mean(axis=(0, 1))
    right_mean = arr[:, -4:, :].mean(axis=(0, 1))
    ramp_x = np.linspace(left_mean, right_mean, 32)[None, :, :]  # (1, 32, 3)
    arr = arr - (ramp_x - global_mean[None, None, :]) * 0.70
    arr = np.clip(arr, 0, 255)
    # Match top/bottom 2px seam and left/right 2px seam cleanly
    for k in range(2):
        w_blend = 0.50 if k == 0 else 0.25
        avg_tb = 0.5 * (arr[k] + arr[31 - k])
        arr[k] = arr[k] * (1.0 - w_blend) + avg_tb * w_blend
        arr[31 - k] = arr[31 - k] * (1.0 - w_blend) + avg_tb * w_blend
        avg_lr = 0.5 * (arr[:, k] + arr[:, 31 - k])
        arr[:, k] = arr[:, k] * (1.0 - w_blend) + avg_lr * w_blend
        arr[:, 31 - k] = arr[:, 31 - k] * (1.0 - w_blend) + avg_lr * w_blend
    im_flat = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    return im_flat.quantize(colors=14, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")


def slice_water_and_waterfall():
    im = Image.open(SRC / "yaoxi_water_waterfall_kit.png").convert("RGBA")
    w, h = im.size
    cols, rows = 4, 4
    water = {}

    def get_cell(r, c):
        x0 = int(round(c * w / cols))
        x1 = int(round((c + 1) * w / cols))
        y0 = int(round(r * h / rows))
        y1 = int(round((r + 1) * h / rows))
        return im.crop((x0, y0, x1, y1))

    # Row 0: 4 animated seamless jade current tiles (32x32 opaque, zero grid seam!)
    for c in range(4):
        cell = get_cell(0, c)
        bb = tight_bbox(cell, 200)
        cropped = cell.crop((bb[0] + 5, bb[1] + 5, bb[2] - 5, bb[3] - 5))
        t = crisp_resize_opaque(cropped, 32, 32, n_colors=18)
        t = make_seamless_water_tile(t)
        nm = f"water_{c}"
        t.save(OUT_BASE / "water" / f"{nm}.png")
        water[nm] = t

    # Row 1: shallow pebble bottom, submerged grass, wet bank stone (32x32), plunge pool splash (124x74)
    row1_specs = [
        ("pebble_bottom", 32, 32, True),
        ("submerged_grass", 32, 32, True),
        ("wet_bank_stone", 32, 32, True),
        ("plunge_splash", 124, 74, False),
    ]
    for c, (nm, tw, th, opaque) in enumerate(row1_specs):
        cell = get_cell(1, c)
        bb = tight_bbox(cell, 128)
        if opaque:
            cropped = cell.crop((bb[0] + 4, bb[1] + 4, bb[2] - 4, bb[3] - 4))
            t = crisp_resize_opaque(cropped, tw, th, n_colors=22)
        else:
            cropped = cell.crop(bb)
            t = crisp_resize_alpha(cropped, tw, th, alpha_thresh=125, n_colors=20)
        t.save(OUT_BASE / "water" / f"{nm}.png")
        water[nm] = t

    # Rows 2 & 3: 2-phase waterfall curtains (crest, tier32, shelf, tier21)
    # Sized generously so rocky side cheeks connect directly into flanking Tier 3->2 and Tier 2->1 cliff walls!
    wf_specs = [
        ("wf_crest",  144, 96),
        ("wf_tier32", 148, 118),
        ("wf_shelf",  152, 108),
        ("wf_tier21", 168, 134),
    ]
    for c, (prefix, tw, th) in enumerate(wf_specs):
        cell0 = get_cell(2, c)
        cell1 = get_cell(3, c)
        bb0 = tight_bbox(cell0, 120)
        bb1 = tight_bbox(cell1, 120)
        # Union bbox in cell coordinates guarantees identical framing & alignment!
        ux0 = min(bb0[0], bb1[0])
        uy0 = min(bb0[1], bb1[1])
        ux1 = max(bb0[2], bb1[2])
        uy1 = max(bb0[3], bb1[3])
        for phase, cell in enumerate((cell0, cell1)):
            cropped = cell.crop((ux0, uy0, ux1, uy1))
            t = crisp_resize_alpha(cropped, tw, th, alpha_thresh=120, n_colors=26)
            nm = f"{prefix}_{phase}"
            t.save(OUT_BASE / "water" / f"{nm}.png")
            water[nm] = t

    print(f"Saved {len(water)} water & waterfall assets to {OUT_BASE / 'water'}")
    return water


def build_qa_sheet(tiles, cliffs, water):
    """Build a crisp 2x visual inspection sheet verifying seams, cliff joins, stairs & 3-tier waterfall."""
    W, H = 560, 420
    canvas = Image.new("RGBA", (W, H), (30, 48, 58, 255))

    # 1. Left-top (x=16, y=16): 6x5 tile meadow + dirt road + gravel road + creek seam test
    ox, oy = 16, 16
    for r in range(5):
        for c in range(6):
            g = tiles[f"grass_{(r * 3 + c) % 6}"]
            canvas.paste(g, (ox + c * 32, oy + r * 32))
    # Dirt strip N/full/S in col 1..2
    canvas.paste(tiles["dirt_n"], (ox + 1 * 32, oy + 1 * 32))
    canvas.paste(tiles["dirt_full"], (ox + 1 * 32, oy + 2 * 32))
    canvas.paste(tiles["dirt_s"], (ox + 1 * 32, oy + 3 * 32))
    # Creek strip with animated water in col 4..5
    canvas.paste(tiles["creek_w"], (ox + 3 * 32, oy + 1 * 32))
    canvas.paste(water["water_0"], (ox + 4 * 32, oy + 1 * 32))
    canvas.paste(water["pebble_bottom"], (ox + 4 * 32, oy + 2 * 32))
    canvas.paste(water["submerged_grass"], (ox + 4 * 32, oy + 3 * 32))
    canvas.paste(tiles["creek_e"], (ox + 5 * 32, oy + 2 * 32))

    # 2. Right-top (x=230, y=16): Cliff straight + corners + front stone stair join test!
    cx, cy = 230, 16
    for r in range(4):
        for c in range(5):
            canvas.paste(tiles["grass_0"], (cx + c * 64, cy + r * 32))
    canvas.paste(cliffs["cliff_left_end"], (cx + 0, cy + 16), cliffs["cliff_left_end"])
    canvas.paste(cliffs["cliff_straight"], (cx + 64, cy + 16), cliffs["cliff_straight"])
    canvas.paste(cliffs["stair_front"], (cx + 128, cy + 16), cliffs["stair_front"])
    canvas.paste(cliffs["cliff_straight"], (cx + 192, cy + 16), cliffs["cliff_straight"])
    canvas.paste(cliffs["cliff_right_end"], (cx + 256, cy + 16), cliffs["cliff_right_end"])

    # 3. Left-bottom (x=16, y=200): Side stairs & corners
    canvas.paste(cliffs["cliff_conv_l"], (16, 200), cliffs["cliff_conv_l"])
    canvas.paste(cliffs["stair_side_l"], (84, 200), cliffs["stair_side_l"])
    canvas.paste(cliffs["stair_side_r"], (152, 200), cliffs["stair_side_r"])
    canvas.paste(cliffs["stair_landing"], (220, 200), cliffs["stair_landing"])
    canvas.paste(cliffs["cliff_foot"], (16, 280), cliffs["cliff_foot"])

    # 4. Right-bottom (x=310, y=120): Stacked 3-tier waterfall assembly test (phase 0 & phase 1 side-by-side)
    for phase, bx in ((0, 310), (1, 434)):
        for r in range(9):
            for c in range(4):
                canvas.paste(water[f"water_{phase}"], (bx + c * 32, 120 + r * 32))
        w0 = water[f"wf_crest_{phase}"]
        w1 = water[f"wf_tier32_{phase}"]
        w2 = water[f"wf_shelf_{phase}"]
        w3 = water[f"wf_tier21_{phase}"]
        canvas.paste(w0, (bx + 8, 120), w0)
        canvas.paste(w1, (bx + 12, 178), w1)
        canvas.paste(w2, (bx + 4, 246), w2)
        canvas.paste(w3, (bx + 0, 300), w3)

    out2x = canvas.resize((W * 2, H * 2), Image.Resampling.NEAREST)
    out2x.save(EXP / "qa_batch_a_sheet.png")
    print(f"Saved Batch A QA sheet: {EXP / 'qa_batch_a_sheet.png'}")


if __name__ == "__main__":
    t = slice_terrain()
    cl = slice_cliffs()
    wt = slice_water_and_waterfall()
    build_qa_sheet(t, cl, wt)
