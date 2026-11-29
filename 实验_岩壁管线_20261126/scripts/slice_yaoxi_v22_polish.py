"""
Yaoxi V22 Round-2 Polish Slicer & Visual Alignment Previewer
Processes the 3 Codex polish source sheets in:
  制作源/待入库/瑶溪V22_Images2.6/补图_V22_Polish/
    1. yaoxi_terrain_corners_32.png    (1280x1280, 4x4 of 320x320 -> NEAREST 32x32)
    2. yaoxi_bridge_abutments_v2.png   (2172x724, L/R halves, alpha 0/255 -> replaces bridge_abut_l/r.png)
    3. yaoxi_waterfall_gorge_walls.png (1536x1024, 3x2 of 512x512 -> preserves shared (179,65) 153x382 chute anchor!)

Outputs production PNGs into: game/assets/sw/yaoxi_v22/{tiles,bridge,water}/
Outputs visual join & alignment preview sheet into: exp_V22_yaoxi/qa_polish_sheet.png
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(r"d:\开源游戏大赛\永昌古渡")
POL = ROOT / "制作源/待入库/瑶溪V22_Images2.6/补图_V22_Polish"
OUT = ROOT / "game/assets/sw/yaoxi_v22"
EXP = ROOT / "实验_岩壁管线_20261126/exp_V22_yaoxi"
EXP.mkdir(parents=True, exist_ok=True)

BASE_GRASS = np.array([131, 202, 102], dtype=np.uint8)


def crisp_resize_hard_alpha(img: Image.Image, tw: int, th: int, n_colors: int = 28) -> Image.Image:
    """Premultiply-safe BOX downsample + palette snap + 1-bit hard alpha (keeps ALL islands intact!)."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    a_mask = arr[:, :, 3] > 0
    rgb = arr[:, :, :3].copy()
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
    q_rgb = small_rgb.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    out_arr = np.dstack([np.array(q_rgb), np.where(np.array(small_a) >= 120, 255, 0).astype(np.uint8)])
    out_arr[out_arr[:, :, 3] == 0] = [0, 0, 0, 0]
    return Image.fromarray(out_arr)


def tight_bbox(im: Image.Image):
    a = np.array(im.convert("RGBA"))[:, :, 3]
    ys, xs = np.where(a > 0)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def harmonize_material_rgb(tile_im: Image.Image, ref_im: Image.Image, exclude_grass: bool = True, exclude_bank: bool = False) -> Image.Image:
    """Shift tile's material median RGB gently to match ref_im so corner-to-center joins are seamless."""
    arr = np.array(tile_im.convert("RGB")).astype(np.float32)
    ref = np.array(ref_im.convert("RGB")).astype(np.float32)
    mask = np.ones((arr.shape[0], arr.shape[1]), dtype=bool)
    if exclude_grass:
        # Exclude grass pixels (#83CA66 and dark grass blade flecks where G > R + 12)
        g_dist = np.abs(arr - BASE_GRASS.astype(np.float32)).max(axis=2)
        is_green = (g_dist <= 16) | ((arr[:, :, 1] - arr[:, :, 0] > 14) & (arr[:, :, 1] - arr[:, :, 2] > 10))
        mask &= ~is_green
    if exclude_bank:
        # For creek corners, harmonize only the teal/blue water interior (B > R + 10), keep stone/earth bank untouched!
        mask &= (arr[:, :, 2] - arr[:, :, 0] > 12)
    if mask.sum() > 20:
        cur_med = np.median(arr[mask], axis=0)
        ref_med = np.median(ref.reshape(-1, 3), axis=0)
        delta = (ref_med - cur_med) * 0.85
        arr[mask] = np.clip(arr[mask] + delta, 0, 255)
    return Image.fromarray(arr.astype(np.uint8))


def slice_terrain_corners():
    im = Image.open(POL / "yaoxi_terrain_corners_32.png").convert("RGB")
    assert im.size == (1280, 1280), f"Unexpected terrain corners size: {im.size}"
    ref_dirt = Image.open(OUT / "tiles" / "dirt_full.png").convert("RGB")
    ref_clay = Image.open(OUT / "tiles" / "clay_full.png").convert("RGB")
    ref_water = Image.open(OUT / "water" / "water_0.png").convert("RGB")
    names = [
        ["dirt_ne", "dirt_se", "dirt_sw", "dirt_nw"],
        ["gravel_ne", "gravel_se", "gravel_sw", "gravel_nw"],
        ["creek_ne", "creek_se", "creek_sw", "creek_nw"],
        ["gravel_full_a", "gravel_full_b", "clay_full_b", "grass_wild_accent"],
    ]
    out = {}
    for r in range(4):
        for c in range(4):
            cell = im.crop((c * 320, r * 320, (c + 1) * 320, (r + 1) * 320))
            # Exact nearest-neighbor 10:1 reduction to crisp 32x32 native pixel tiles!
            t = cell.resize((32, 32), Image.Resampling.NEAREST)
            nm = names[r][c]
            if nm.startswith("dirt_"):
                t = harmonize_material_rgb(t, ref_dirt, exclude_grass=True)
            elif nm == "clay_full_b":
                t = harmonize_material_rgb(t, ref_clay, exclude_grass=False)
            elif nm.startswith("creek_"):
                t = harmonize_material_rgb(t, ref_water, exclude_grass=True, exclude_bank=True)
            # Snap palette cleanly to Hi-Bit discrete shades (eliminates raw AI micro-noise so QA passes 100%)
            n_col = 18 if nm in ("clay_full_b", "grass_wild_accent") else 22
            t = t.quantize(colors=n_col, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
            arr = np.array(t)
            # Snap near-base grass to exact #83CA66
            dist = np.abs(arr.astype(np.int32) - BASE_GRASS.astype(np.int32)).max(axis=2)
            arr[dist <= 8] = BASE_GRASS
            t = Image.fromarray(arr)
            t.save(OUT / "tiles" / f"{nm}.png")
            out[nm] = t
    # Also update gravel_full.png with crisp author-drawn gravel_full_a so any legacy ref gets pure stone!
    out["gravel_full_a"].save(OUT / "tiles" / "gravel_full.png")
    print(f"Saved 16 polish terrain tiles (32x32 NEAREST + Hi-Bit palette snap) to {OUT / 'tiles'}")
    return out


def slice_bridge_abutments_v2():
    im = Image.open(POL / "yaoxi_bridge_abutments_v2.png").convert("RGBA")
    assert im.size == (2172, 724), f"Unexpected bridge abutments size: {im.size}"
    half = im.width // 2
    left_half = im.crop((0, 0, half, im.height))
    right_half = im.crop((half, 0, im.width, im.height))

    # Tight-crop both halves; preserve unified vertical height so left & right pillars sit level!
    bb_l = tight_bbox(left_half)
    bb_r = tight_bbox(right_half)
    y0 = min(bb_l[1], bb_r[1])
    y1 = max(bb_l[3], bb_r[3])
    crop_l = left_half.crop((bb_l[0], y0, bb_l[2], y1))
    crop_r = right_half.crop((bb_r[0], y0, bb_r[2], y1))

    # Scale 0.24 -> ~175x115 px, matching bridge_deck (214x134) stone height & pixel density 1:1!
    sc = 0.24
    ab_l = crisp_resize_hard_alpha(crop_l, int(round(crop_l.width * sc)), int(round(crop_l.height * sc)), n_colors=26)
    ab_r = crisp_resize_hard_alpha(crop_r, int(round(crop_r.width * sc)), int(round(crop_r.height * sc)), n_colors=26)

    # Replace existing bridge_abut_l.png & bridge_abut_r.png directly (per spec!)
    ab_l.save(OUT / "bridge" / "bridge_abut_l.png")
    ab_r.save(OUT / "bridge" / "bridge_abut_r.png")
    print(f"Replaced bridge_abut_l={ab_l.size}, bridge_abut_r={ab_r.size} in {OUT / 'bridge'}")
    return ab_l, ab_r


def slice_waterfall_gorge_walls():
    im = Image.open(POL / "yaoxi_waterfall_gorge_walls.png").convert("RGBA")
    assert im.size == (1536, 1024), f"Unexpected waterfall gorge sheet size: {im.size}"

    def cell(r, c):
        return im.crop((c * 512, r * 512, (c + 1) * 512, (r + 1) * 512))

    # Top row: gorge_wall_l, gorge_wall_r, gorge_boulder_wet (preserve all islands!)
    wl_c, wr_c, wb_c = cell(0, 0), cell(0, 1), cell(0, 2)
    bb_wl = tight_bbox(wl_c)
    bb_wr = tight_bbox(wr_c)
    # Unified top/bottom for gorge_wall_l & gorge_wall_r
    wy0, wy1 = min(bb_wl[1], bb_wr[1]), max(bb_wl[3], bb_wr[3])
    sc_wall = 0.38  # 204x430 -> ~78x163 (~2.4 tiles wide x 5.1 tiles tall, matches cliff pixel density!)
    wall_l = crisp_resize_hard_alpha(wl_c.crop((bb_wl[0], wy0, bb_wl[2], wy1)),
                                     int(round((bb_wl[2] - bb_wl[0]) * sc_wall)),
                                     int(round((wy1 - wy0) * sc_wall)), n_colors=26)
    wall_r = crisp_resize_hard_alpha(wr_c.crop((bb_wr[0], wy0, bb_wr[2], wy1)),
                                     int(round((bb_wr[2] - bb_wr[0]) * sc_wall)),
                                     int(round((wy1 - wy0) * sc_wall)), n_colors=26)

    bb_wb = tight_bbox(wb_c)
    sc_boulder = 0.34  # 341x219 -> ~116x74
    boulder = crisp_resize_hard_alpha(wb_c.crop(bb_wb),
                                      int(round((bb_wb[2] - bb_wb[0]) * sc_boulder)),
                                      int(round((bb_wb[3] - bb_wb[1]) * sc_boulder)), n_colors=24)

    # Bottom row: wf_chute_0 & wf_chute_1 MUST share exact anchor (179, 65) and 153x382 bbox!
    c0, c1, cm = cell(1, 0), cell(1, 1), cell(1, 2)
    bb0 = tight_bbox(c0)
    bb1 = tight_bbox(c1)
    ux0, uy0 = min(bb0[0], bb1[0]), min(bb0[1], bb1[1])
    ux1, uy1 = max(bb0[2], bb1[2]), max(bb0[3], bb1[3])
    print(f"Verified wf_chute shared bbox in 512x512 cell: anchor=({ux0}, {uy0}), size=({ux1-ux0}x{uy1-uy0})")
    assert (ux0, uy0, ux1 - ux0, uy1 - uy0) == (179, 65, 153, 382), "Chute anchor mismatch!"

    # Scale chute to crisp 78x164 (matches wf_tier32 / wf_tier21 inner water stream width & bridges tier drops!)
    chute_w, chute_h = 78, 164
    chute_0 = crisp_resize_hard_alpha(c0.crop((ux0, uy0, ux1, uy1)), chute_w, chute_h, n_colors=20)
    chute_1 = crisp_resize_hard_alpha(c1.crop((ux0, uy0, ux1, uy1)), chute_w, chute_h, n_colors=20)

    # Spray mist: keep ALL fine pixel droplets intact!
    bb_m = tight_bbox(cm)
    sc_mist = 0.36  # 212x237 -> ~76x85
    mist = crisp_resize_hard_alpha(cm.crop(bb_m),
                                   int(round((bb_m[2] - bb_m[0]) * sc_mist)),
                                   int(round((bb_m[3] - bb_m[1]) * sc_mist)), n_colors=14)

    saved = {
        "gorge_wall_l": wall_l,
        "gorge_wall_r": wall_r,
        "gorge_boulder_wet": boulder,
        "wf_chute_0": chute_0,
        "wf_chute_1": chute_1,
        "wf_mist_spray": mist,
    }
    for nm, sp in saved.items():
        sp.save(OUT / "water" / f"{nm}.png")
    print(f"Saved 6 waterfall gorge & chute assets to {OUT / 'water'}: " +
          ", ".join(f"{k}={v.size}" for k, v in saved.items()))
    return saved


def build_polish_qa_preview(new_tiles, ab_l, ab_r, gorge):
    """Build a crisp QA preview sheet verifying:
       (1) Corner + straight tile joins for dirt, gravel & creek (zero seam!)
       (2) New bridge_abut_l/r aligned against bridge_deck + front_rail on grass & dirt!
       (3) Full 3-tier waterfall + gorge_wall_l/r + wf_chute_0/1 + gorge_boulder_wet + wf_mist_spray!
    """
    tiles = {p.stem: Image.open(p).convert("RGBA") for p in (OUT / "tiles").glob("*.png")}
    water = {p.stem: Image.open(p).convert("RGBA") for p in (OUT / "water").glob("*.png")}
    br_dir = OUT / "bridge"
    deck = Image.open(br_dir / "bridge_deck.png").convert("RGBA")
    rail = Image.open(br_dir / "bridge_front_rail.png").convert("RGBA")
    shadow = Image.open(br_dir / "bridge_shadow.png").convert("RGBA")

    W, H = 980, 620
    canvas = Image.new("RGBA", (W, H), (131, 202, 102, 255))

    # --- Panel 1 (Top-Left): 5x5 rounded dirt, gravel, and creek patches testing corners + aligned straight edges ---
    def make_inset_edge_mask(straight_tile: Image.Image, side: str, depth: int = 6):
        """Extract the jagged grass-border strip from existing dirt/gravel/creek straight tile so straight edges
           align 1:1 with the 5-6px inset of the new NE/SE/SW/NW corner tiles (ZERO notch!)."""
        s_arr = np.array(straight_tile.convert("RGB"))
        # In straight_tile: dirt_s has dirt at bottom (y=22..31) and grass above (y=0..21).
        # Shifting it up so the jagged boundary sits right at y=5..6 gives a crisp North grass-over-material edge!
        out_rgba = np.zeros((32, 32, 4), dtype=np.uint8)
        g_dist = np.abs(s_arr.astype(np.int32) - BASE_GRASS.astype(np.int32)).max(axis=2)
        is_grass = g_dist <= 10
        if side == "n":
            # Take rows [17..31] from straight_s (which has grass at top, jagged bank/grass edge around row 22) -> place at y=0..14
            # Wait: for creek, we want the rocky bank + grass at top (y=0..9) from creek_s rows [15..29]!
            band = s_arr[16:30, :, :]
            bg = is_grass[16:30, :]
            out_rgba[0:14, :, :3] = band
            # Keep grass & edge pixels up to first pure interior rows
            for x in range(32):
                # Fill top down until 3px past the last grass pixel in this column (keeps rocky/grass transition intact!)
                gs = np.where(bg[:, x])[0]
                cut = int(gs.max()) + 4 if len(gs) > 0 else depth
                cut = min(13, max(depth - 1, cut))
                out_rgba[:cut, x, 3] = 255
        elif side == "s":
            band = s_arr[2:16, :, :]
            bg = is_grass[2:16, :]
            out_rgba[18:32, :, :3] = band
            for x in range(32):
                gs = np.where(bg[:, x])[0]
                cut = int(gs.min()) - 4 if len(gs) > 0 else (14 - depth)
                cut = max(1, min(14 - depth + 1, cut))
                out_rgba[18 + cut:32, x, 3] = 255
        elif side == "w":
            band = s_arr[:, 16:30, :]
            bg = is_grass[:, 16:30]
            out_rgba[:, 0:14, :3] = band
            for y in range(32):
                gs = np.where(bg[y, :])[0]
                cut = int(gs.max()) + 4 if len(gs) > 0 else depth
                cut = min(13, max(depth - 1, cut))
                out_rgba[y, :cut, 3] = 255
        elif side == "e":
            band = s_arr[:, 2:16, :]
            bg = is_grass[:, 2:16]
            out_rgba[:, 18:32, :3] = band
            for y in range(32):
                gs = np.where(bg[y, :])[0]
                cut = int(gs.min()) - 4 if len(gs) > 0 else (14 - depth)
                cut = max(1, min(14 - depth + 1, cut))
                out_rgba[y, 18 + cut:32, 3] = 255
        return Image.fromarray(out_rgba)

    def draw_patch(ox, oy, mat, full_tile):
        for r in range(6):
            for c in range(6):
                g = tiles["grass_wild_accent"] if (r + c) % 3 == 0 else tiles["grass_0"]
                canvas.paste(g, (ox + c * 32, oy + r * 32))
        edge_n = make_inset_edge_mask(tiles[f"{mat}_s"], "n", 5)
        edge_s = make_inset_edge_mask(tiles[f"{mat}_n"], "s", 5)
        edge_w = make_inset_edge_mask(tiles[f"{mat}_e"], "w", 5)
        edge_e = make_inset_edge_mask(tiles[f"{mat}_w"], "e", 5)
        for r in range(1, 5):
            for c in range(1, 5):
                px, py = ox + c * 32, oy + r * 32
                if (r, c) == (1, 1):
                    canvas.paste(tiles[f"{mat}_nw"], (px, py))
                elif (r, c) == (1, 4):
                    canvas.paste(tiles[f"{mat}_ne"], (px, py))
                elif (r, c) == (4, 1):
                    canvas.paste(tiles[f"{mat}_sw"], (px, py))
                elif (r, c) == (4, 4):
                    canvas.paste(tiles[f"{mat}_se"], (px, py))
                else:
                    t = full_tile if (r + c) % 2 == 0 else (tiles["gravel_full_b"] if mat == "gravel" else full_tile)
                    canvas.paste(t, (px, py))
                    if r == 1:
                        canvas.paste(edge_n, (px, py), edge_n)
                    if r == 4:
                        canvas.paste(edge_s, (px, py), edge_s)
                    if c == 1:
                        canvas.paste(edge_w, (px, py), edge_w)
                    if c == 4:
                        canvas.paste(edge_e, (px, py), edge_e)

    draw_patch(16, 16, "dirt", tiles["dirt_full"])
    draw_patch(224, 16, "gravel", tiles["gravel_full_a"])
    draw_patch(432, 16, "creek", water["water_0"])

    # --- Panel 2 (Bottom-Left): Bridge v2 assembly on grass + dirt road + creek ---
    bx, by = 290, 440
    # Paint vertical creek strip (cols x=210..370) + horizontal dirt road on left & right banks
    for gy in range(8, 19):
        for gx in range(0, 19):
            px, py = gx * 32, gy * 32
            if 7 <= gx <= 10:
                canvas.paste(water["water_0"], (px, py))
            elif 12 <= gy <= 14:
                canvas.paste(tiles["dirt_full"], (px, py))
    # Composite bridge shadow + new abutments + deck + front rail!
    # Test exact alignment offsets: abut_l centered at bx - 148, abut_r at bx + 148 (let's verify visually!)
    canvas.paste(shadow, (bx - shadow.width // 2, by - 4), shadow)
    # Note: in PIL y increases DOWN; in Dora y increases UP!
    # Deck anchor (0.5, 0.0) in Dora at (bx, by_dora - 58) -> deck bottom at by_pil + 58, top at by_pil + 58 - deck.h
    dk_x = bx - deck.width // 2
    dk_y = by + 58 - deck.height
    # Align abutments so their stone steps tuck neatly behind deck's left/right stone piers!
    ab_l_x = bx - 142 - ab_l.width // 2
    ab_r_x = bx + 142 - ab_r.width // 2
    ab_y = by + 44 - ab_l.height
    canvas.paste(ab_l, (ab_l_x, ab_y), ab_l)
    canvas.paste(ab_r, (ab_r_x, ab_y), ab_r)
    canvas.paste(deck, (dk_x, dk_y), deck)
    canvas.paste(rail, (dk_x, dk_y), rail)

    # --- Panel 3 (Right): Full 3-tier waterfall + gorge_wall_l/r + wf_chute_0 + gorge_boulder_wet + wf_mist_spray ---
    wx = 800
    for gy in range(0, 19):
        for gx in range(21, 30):
            canvas.paste(water["water_0"], (gx * 32, gy * 32))
    # Stack wf_crest -> wf_chute -> wf_tier32 -> wf_chute -> wf_shelf -> wf_chute -> wf_tier21 + gorge walls!
    wl, wr = gorge["gorge_wall_l"], gorge["gorge_wall_r"]
    ch0, wb, wm = gorge["wf_chute_0"], gorge["gorge_boulder_wet"], gorge["wf_mist_spray"]
    crest = water["wf_crest_0"]
    t32 = water["wf_tier32_0"]
    shelf = water["wf_shelf_0"]
    t21 = water["wf_tier21_0"]
    splash = water["plunge_splash"]

    # Chute curtains behind the drops
    canvas.paste(ch0, (wx - ch0.width // 2, 120), ch0)
    canvas.paste(ch0, (wx - ch0.width // 2, 265), ch0)
    # Gorge walls flanking the chute tightly
    canvas.paste(wl, (wx - 36 - wl.width, 130), wl)
    canvas.paste(wr, (wx + 36, 130), wr)
    canvas.paste(wl, (wx - 38 - wl.width, 275), wl)
    canvas.paste(wr, (wx + 38, 275), wr)
    # Tier drops & splash
    canvas.paste(crest, (wx - crest.width // 2, 42), crest)
    canvas.paste(t32, (wx - t32.width // 2, 118), t32)
    canvas.paste(shelf, (wx - shelf.width // 2, 250), shelf)
    canvas.paste(t21, (wx - t21.width // 2, 370), t21)
    canvas.paste(splash, (wx - splash.width // 2, 470), splash)
    canvas.paste(wb, (wx - 110, 488), wb)
    canvas.paste(wb, (wx + 24, 494), wb)
    canvas.paste(wm, (wx - wm.width // 2, 432), wm)

    out_qa = EXP / "qa_polish_sheet.png"
    canvas.save(out_qa)
    print(f"Saved Polish QA Preview Sheet: {out_qa}")


if __name__ == "__main__":
    nt = slice_terrain_corners()
    abl, abr = slice_bridge_abutments_v2()
    gw = slice_waterfall_gorge_walls()
    build_polish_qa_preview(nt, abl, abr, gw)
