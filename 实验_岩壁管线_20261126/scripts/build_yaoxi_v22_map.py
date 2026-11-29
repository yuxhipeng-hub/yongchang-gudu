"""
Build 《永昌古渡》 Yaoxi V22b (112x88, 5 Organic Zones, 3 True Elevation Tiers: z=0 / 18 / 36)
Upgraded from V22a visual QA:
  - ZERO vertical barcode cliff stacks! Uses genuine Stardew/Sea-of-Stars horizontal staggered cliff shelves
    with cliff_left_end / cliff_right_end / cliff_conv_l / cliff_conv_r / cliff_conc_l / cliff_conc_r!
  - ZERO boxy rectangles! Organic curved Catmull-Rom footpaths, rounded quarry yard & porcelain clay hillside!
  - Naturally tapered 3-tier waterfall gorge aligned 1:1 with Tier 3->2 and Tier 2->1 flanking cliff shelves!
  - Full automated BFS reachability verification across all 5 functional zones!
"""
from collections import deque
from pathlib import Path
import math
import numpy as np
from PIL import Image

ROOT = Path(r"d:\开源游戏大赛\永昌古渡")
ASSETS = ROOT / "game/assets/sw/yaoxi_v22"
EXP = ROOT / "实验_岩壁管线_20261126/exp_V22_yaoxi"
EXP.mkdir(parents=True, exist_ok=True)

W, H = 112, 88
T = 32


def load_tiles():
    tiles = {p.stem: Image.open(p).convert("RGBA") for p in (ASSETS / "tiles").glob("*.png")}
    cliffs = {p.stem: Image.open(p).convert("RGBA") for p in (ASSETS / "cliffs").glob("*.png")}
    water = {p.stem: Image.open(p).convert("RGBA") for p in (ASSETS / "water").glob("*.png")}
    return tiles, cliffs, water


def gxgy_to_px(gx: int, gy: int):
    return (gx - 1) * T, (H - gy) * T


def catmull_rom(pts, samples_per_seg=14):
    """Smooth natural curve through control points."""
    if len(pts) < 2:
        return pts
    ext = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for s in range(samples_per_seg):
            t = s / samples_per_seg
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    out.append(pts[-1])
    return out


def build_yaoxi_v22():
    tiles, cliffs, water = load_tiles()

    grid = [["g" for _ in range(W + 1)] for _ in range(H + 1)]
    surf = [["grass" for _ in range(W + 1)] for _ in range(H + 1)]
    tier = [[1 for _ in range(W + 1)] for _ in range(H + 1)]

    def set_rect(gx1, gy1, gx2, gy2, g_code=None, s_code=None, t_val=None):
        for gy in range(max(1, gy1), min(H, gy2) + 1):
            for gx in range(max(1, gx1), min(W, gx2) + 1):
                if g_code is not None:
                    grid[gy][gx] = g_code
                if s_code is not None:
                    surf[gy][gx] = s_code
                if t_val is not None:
                    tier[gy][gx] = t_val

    def paint_blob(cx, cy, rx, ry, g_code, s_code, seed=0.0):
        for gy in range(max(1, int(cy - ry - 3)), min(H, int(cy + ry + 4))):
            for gx in range(max(1, int(cx - rx - 3)), min(W, int(cx + rx + 4))):
                nx = (gx - cx) / rx
                ny = (gy - cy) / ry
                wob = 0.14 * math.sin(gx * 0.35 + seed) + 0.12 * math.cos(gy * 0.42 - seed)
                if nx * nx + ny * ny <= 1.0 + wob:
                    if grid[gy][gx] not in ("c", "w"):
                        grid[gy][gx] = g_code
                        surf[gy][gx] = s_code

    def paint_curve(pts, half_w, g_code, s_code):
        smooth = catmull_rom(pts, 16)
        for cx, cy in smooth:
            for gy in range(max(1, int(cy - half_w - 1)), min(H, int(cy + half_w + 2))):
                for gx in range(max(1, int(cx - half_w - 1)), min(W, int(cx + half_w + 2))):
                    if math.hypot(gx - cx, gy - cy) <= half_w:
                        if grid[gy][gx] not in ("c", "w"):
                            grid[gy][gx] = g_code
                            surf[gy][gx] = s_code

    # =========================================================================
    # 1. DEFINE NATURAL STAGGERED ELEVATION TIERS (Tier 1=0, Tier 2=18, Tier 3=36)
    # =========================================================================
    # Outer perimeter mountain border (top/left/right natural edge)
    set_rect(1, 84, W, 88, "c", "cliff", 3)
    set_rect(1, 1, 3, H, "c", "cliff", 2)
    set_rect(W - 2, 1, W, H, "c", "cliff", 2)

    # Tier 3: Northern Waterfall Gorge & NE Pagoda Summit (gx=70..108, gy=58..83)
    set_rect(4, 76, 54, 83, "g", "grass", 3)
    set_rect(61, 76, 108, 83, "g", "grass", 3)
    set_rect(70, 58, 108, 83, "g", "grass", 3)

    # Tier 2: NW Quarry Bench (gx=6..46, gy=52..74)
    set_rect(6, 52, 46, 74, "g", "grass", 2)
    # Tier 2: East Dragon Kiln Terrace (gx=70..108, gy=22..55)
    set_rect(70, 22, 108, 55, "g", "grass", 2)
    # Tier 2: SW Scenic Bamboo Overlook Shelf (gx=6..26, gy=30..42)
    set_rect(6, 30, 26, 42, "g", "grass", 2)

    # =========================================================================
    # 2. CARVE TAPERED 3-TIER WATERFALL GORGE, EMERALD POOL & MEANDERING CREEK
    # =========================================================================
    # Upper Tier 3 creek (narrow 4-5 tiles wide entering waterfall crest)
    for gy in range(79, 89):
        cx = 57.5 - (gy - 79) * 0.25
        for gx in range(int(cx - 2.3), int(cx + 3.2)):
            grid[gy][gx] = "w"
            surf[gy][gx] = "water"
            tier[gy][gx] = 3

    # Tier 3->2 & Tier 2->1 waterfall gorge (tight 3.5-tile inner chute hidden cleanly behind gorge_wall_l/r!)
    for gy in range(60, 80):
        hw = 1.65 if gy <= 74 else 2.1
        for gx in range(int(57.5 - hw), int(57.5 + hw + 1)):
            grid[gy][gx] = "w"
            surf[gy][gx] = "water"
            tier[gy][gx] = 1
    # Keep gy=58..59 mouth opening cleanly into the Emerald Plunge Pool
    for gy in range(58, 60):
        for gx in range(55, 61):
            grid[gy][gx] = "w"
            surf[gy][gx] = "water"
            tier[gy][gx] = 1

    # Organic Emerald Plunge Pool (around gx=57.5, gy=53.5)
    for gy in range(47, 60):
        for gx in range(47, 69):
            dx = (gx - 57.5) / 8.8
            dy = (gy - 53.5) / 5.2
            wob = 0.10 * math.sin(gx * 0.55) + 0.09 * math.cos(gy * 0.65)
            if dx * dx + dy * dy <= 1.0 + wob:
                grid[gy][gx] = "w"
                surf[gy][gx] = "water"
                tier[gy][gx] = 1

    # Graceful S-curving downstream creek: straight N-S through both bridges (gy=44.5 & gy=25.0), then sweeps SE below gy=19!
    river_ctrl = [
        (58.0, 48.0), (59.5, 44.5), (58.0, 38.0), (58.5, 31.5),
        (60.0, 25.0), (60.5, 20.5), (65.5, 14.5), (74.0, 8.0), (84.0, 1.0),
    ]
    smooth_river = catmull_rom(river_ctrl, 18)
    for idx, (cx, cy) in enumerate(smooth_river):
        u = idx / max(1, len(smooth_river) - 1)
        # Slightly narrow at bridges (gy~44.5 & gy~25.0), gracefully wider toward SE exit
        hw = 2.25 + 1.5 * (u ** 1.5)
        if abs(cy - 44.5) < 2.6 or abs(cy - 25.0) < 2.6:
            hw = 2.15
        for gy in range(max(1, int(cy - hw - 1)), min(H, int(cy + hw + 2))):
            for gx in range(max(1, int(cx - hw - 1)), min(W, int(cx + hw + 2))):
                if math.hypot(gx - cx, gy - cy) <= hw:
                    grid[gy][gx] = "w"
                    surf[gy][gx] = "water"
                    tier[gy][gx] = 1

    # =========================================================================
    # 3. STAGGERED HORIZONTAL 2.5D CLIFF SHELVES + WALKABLE STONE STAIRS (ZERO BARCODE STACKS!)
    # =========================================================================
    cliff_stamps = []  # (mod_name, gx_left, gy_bot)
    stair_zones = []

    def add_cliff_shelf(gx_start, gx_end, gy_bot, stair_ranges=None, t_low=1, t_high=2, left_cap="cliff_left_end", right_cap="cliff_right_end"):
        stair_ranges = stair_ranges or []
        stair_cols = set()
        for sx1, sx2 in stair_ranges:
            for x in range(sx1, sx2 + 1):
                stair_cols.add(x)
            stair_zones.append({
                "gx1": sx1, "gy1": gy_bot, "gx2": sx2, "gy2": gy_bot + 1,
                "dir": "north_up", "zLow": (t_low - 1) * 18, "zHigh": (t_high - 1) * 18,
            })
        gx = gx_start
        while gx <= gx_end:
            if gx in stair_cols:
                cliff_stamps.append(("stair_front", gx, gy_bot))
                set_rect(gx, gy_bot, gx + 1, gy_bot + 1, "r", "stair")
                gx += 2
            else:
                if gx == gx_start:
                    mod = left_cap
                elif gx + 1 >= gx_end:
                    mod = right_cap
                else:
                    mod = "cliff_straight"
                cliff_stamps.append((mod, gx, gy_bot))
                set_rect(gx, gy_bot, gx + 1, gy_bot + 1, "c", "cliff")
                gx += 2

    # A. Northern Rim Majestic Cliff Wall (hugs right up to upper waterfall gorge!)
    add_cliff_shelf(4, 54, 82, None, 2, 3, "cliff_straight", "cliff_right_end")
    add_cliff_shelf(60, 108, 82, None, 2, 3, "cliff_left_end", "cliff_straight")

    # B. NW Quarry Tier 2->3 Back Cliff Wall (hugs tightly into Tier 3->2 & Tier 2->1 waterfall stone cheeks!)
    add_cliff_shelf(4, 46, 74, None, 2, 3, "cliff_straight", "cliff_conv_r")
    add_cliff_shelf(48, 55, 72, None, 2, 3, "cliff_conc_l", "cliff_right_end")  # West flank of Tier 3->2 waterfall drop!
    add_cliff_shelf(51, 54, 66, None, 1, 2, "cliff_left_end", "cliff_right_end")  # Mid-gorge rock cheek beside wf_shelf!
    add_cliff_shelf(47, 54, 60, None, 1, 2, "cliff_left_end", "cliff_right_end")  # West flank of Tier 2->1 waterfall drop!

    # C. East Flank of Waterfall Drop (hugs tightly into waterfall stone cheeks at gy=72, 66, 60!)
    add_cliff_shelf(60, 69, 72, None, 2, 3, "cliff_left_end", "cliff_conc_r")
    add_cliff_shelf(61, 64, 66, None, 1, 2, "cliff_left_end", "cliff_right_end")
    add_cliff_shelf(61, 69, 60, None, 1, 2, "cliff_left_end", "cliff_right_end")

    # D. NW Quarry Front Retaining Cliff (Tier 1->2, gy=50..51, wide stone stairs at gx=22..25!)
    add_cliff_shelf(6, 43, 50, [(22, 25)], 1, 2, "cliff_left_end", "cliff_conv_r")
    add_cliff_shelf(44, 47, 52, None, 1, 2, "cliff_conc_l", "cliff_right_end")

    # E. SW Bamboo Scenic Terrace (Tier 1->2, gy=28..29, front stairs at gx=16..19!)
    add_cliff_shelf(6, 25, 28, [(16, 19)], 1, 2, "cliff_left_end", "cliff_right_end")
    add_cliff_shelf(6, 21, 42, None, 1, 2, "cliff_left_end", "cliff_right_end")

    # F. East Ou Dragon Kiln Terrace Retaining Cliff (Tier 1->2, gy=20..21, wide front stairs at gx=78..81!)
    add_cliff_shelf(72, 108, 20, [(78, 81)], 1, 2, "cliff_left_end", "cliff_straight")
    # Clean terraced climb from Upstream Bridge to East Upper Terrace (wide front stairs at gx=72..75, gy=46!)
    add_cliff_shelf(68, 77, 46, [(72, 75)], 1, 2, "cliff_left_end", "cliff_right_end")

    # G. NE Thousand-Buddha Pagoda & Waterfall Lookout Summit (Tier 2->3, staggered cliff shelves gy=58 & gy=56!)
    add_cliff_shelf(70, 77, 58, None, 2, 3, "cliff_left_end", "cliff_conv_r")
    add_cliff_shelf(78, 108, 56, [(82, 85)], 2, 3, "cliff_conc_l", "cliff_straight")

    # =========================================================================
    # 4. PAINT ORGANIC CURVED TRAILS, ROUNDED QUARRY YARD & TERRACOTTA KILN YARD
    # =========================================================================
    # Zone 1: South Gate wide entrance road & organic welcome clearing
    paint_curve([(56, 1), (56, 10), (56, 18)], 2.0, "r", "dirt")
    paint_blob(54.5, 18.5, 4.8, 2.6, "r", "dirt", seed=1.1)

    # Zone 2: Graceful winding bamboo trail (South Plaza -> SW Bamboo Terrace Stairs -> Quarry Stairs)
    paint_curve([(52, 18.5), (43, 20.5), (32, 23.0), (22, 23.5), (17.5, 27.5)], 1.6, "r", "dirt")
    paint_curve([(32, 23.5), (30.5, 32.5), (27.5, 42.0), (23.5, 49.5)], 1.6, "r", "dirt")
    paint_curve([(17.5, 30.5), (18.5, 35.5), (24.5, 36.5), (29.5, 35.0)], 1.4, "r", "dirt")

    # Waterfall Overlook & Upstream Bridge Trail (West side of creek, sweeps horizontally into bridge deck!)
    paint_curve([(44, 20.5), (47.5, 30.0), (49.5, 40.0), (52.5, 44.5), (56.5, 44.5)], 1.5, "r", "dirt")
    paint_curve([(51.0, 44.5), (47.0, 49.0), (46.0, 52.0)], 1.45, "r", "dirt")  # To "瑶溪玉石" Cliff Carving

    # Downstream Bridge & East Bank Trail (enters bridge horizontally at gy=25.0, keeping grass clean under abutments!)
    paint_curve([(53.5, 19.5), (53.5, 25.0), (56.5, 25.0)], 1.45, "r", "dirt")
    paint_curve([(64.0, 25.0), (68.0, 25.0), (70.5, 18.5), (79.5, 17.5), (79.5, 19.8)], 1.5, "r", "dirt")
    paint_curve([(66.5, 25.0), (67.5, 34.0), (66.5, 44.5), (73.5, 44.5), (73.5, 45.8)], 1.5, "r", "dirt")

    # Zone 3: Organic NW Quarry Gravel Yard (multi-lobed natural clearing, ZERO boxy rectangle!)
    paint_blob(24.0, 62.5, 15.5, 8.2, "r", "gravel", seed=2.4)
    paint_blob(15.5, 61.0, 7.5, 6.2, "r", "gravel", seed=0.8)
    paint_blob(33.5, 63.0, 8.0, 6.5, "r", "gravel", seed=3.7)
    paint_curve([(23.5, 52.2), (23.5, 57.0)], 1.9, "r", "gravel")
    paint_curve([(22.0, 68.0), (22.0, 72.5)], 1.9, "r", "gravel")

    # Zone 5: Organic East Porcelain Clay Terrace (seamless warm clay apron from stairs to Dragon Kiln!)
    paint_blob(89.5, 34.5, 11.5, 8.5, "r", "clay", seed=4.2)
    paint_blob(82.5, 29.0, 6.8, 5.2, "r", "clay", seed=1.9)
    paint_curve([(79.5, 22.2), (80.5, 27.5)], 1.8, "r", "clay")
    paint_curve([(73.5, 48.2), (79.5, 49.5), (83.5, 52.0), (83.5, 55.8)], 1.6, "r", "dirt")

    # Zone 4: NE Summit Organic Bluestone Plaza linking Stair Landing -> Thousand-Buddha Pagoda & Hex Pavilion
    paint_curve([(83.5, 58.2), (83.5, 64.5), (81.0, 68.5)], 1.6, "r", "gravel")
    paint_curve([(83.5, 64.5), (90.0, 65.5), (96.0, 67.5)], 1.6, "r", "gravel")
    paint_blob(81.0, 69.5, 4.5, 3.2, "r", "gravel", seed=5.1)
    paint_blob(96.0, 68.5, 4.8, 3.4, "r", "gravel", seed=6.3)

    bridges = [
        {"id": "bridge_south", "gx": 60.0, "gy": 25.0},
        {"id": "bridge_north", "gx": 59.5, "gy": 44.5},
    ]

    # =========================================================================
    # 5. RENDER CRISP 3584x2816 HI-BIT GROUND PNG WITH ROUNDED CORNERS & PURE GRAVEL/CLAY VARIANTS
    # =========================================================================
    canvas = Image.new("RGBA", (W * T, H * T), (131, 202, 102, 255))
    base_grass_rgb = np.array([131, 202, 102], dtype=np.int32)

    # 5.1 Base meadow grass (sprinkle grass_wild_accent for subtle organic depth)
    for gy in range(1, H + 1):
        for gx in range(1, W + 1):
            px, py = gxgy_to_px(gx, gy)
            if ((gx * 17 + gy * 31) % 11) == 0 and "grass_wild_accent" in tiles:
                canvas.paste(tiles["grass_wild_accent"], (px, py))
            else:
                v_idx = (gx * 7 + gy * 13 + ((gx // 3) * (gy // 2))) % 6
                canvas.paste(tiles[f"grass_{v_idx}"], (px, py))

    # Build aligned inset straight edge overlays so straight edges match the exact 5-6px inset of NE/SE/SW/NW corners!
    def make_inset_edge_mask(straight_tile: Image.Image, side: str, depth: int = 5):
        s_arr = np.array(straight_tile.convert("RGB"))
        out_rgba = np.zeros((32, 32, 4), dtype=np.uint8)
        is_grass = np.abs(s_arr.astype(np.int32) - base_grass_rgb).max(axis=2) <= 10
        if side == "n":
            band, bg = s_arr[16:30, :, :], is_grass[16:30, :]
            out_rgba[0:14, :, :3] = band
            for x in range(32):
                gs = np.where(bg[:, x])[0]
                cut = min(13, max(depth - 1, int(gs.max()) + 4 if len(gs) > 0 else depth))
                out_rgba[:cut, x, 3] = 255
        elif side == "s":
            band, bg = s_arr[2:16, :, :], is_grass[2:16, :]
            out_rgba[18:32, :, :3] = band
            for x in range(32):
                gs = np.where(bg[:, x])[0]
                cut = max(1, min(14 - depth + 1, int(gs.min()) - 4 if len(gs) > 0 else (14 - depth)))
                out_rgba[18 + cut:32, x, 3] = 255
        elif side == "w":
            band, bg = s_arr[:, 16:30, :], is_grass[:, 16:30]
            out_rgba[:, 0:14, :3] = band
            for y in range(32):
                gs = np.where(bg[y, :])[0]
                cut = min(13, max(depth - 1, int(gs.max()) + 4 if len(gs) > 0 else depth))
                out_rgba[y, :cut, 3] = 255
        elif side == "e":
            band, bg = s_arr[:, 2:16, :], is_grass[:, 2:16]
            out_rgba[:, 18:32, :3] = band
            for y in range(32):
                gs = np.where(bg[y, :])[0]
                cut = max(1, min(14 - depth + 1, int(gs.min()) - 4 if len(gs) > 0 else (14 - depth)))
                out_rgba[y, 18 + cut:32, 3] = 255
        return Image.fromarray(out_rgba)

    inset_edges = {}
    for mat in ("dirt", "gravel", "creek"):
        inset_edges[mat] = {
            "n": make_inset_edge_mask(tiles[f"{mat}_s"], "n", 5),
            "s": make_inset_edge_mask(tiles[f"{mat}_n"], "s", 5),
            "w": make_inset_edge_mask(tiles[f"{mat}_e"], "w", 5),
            "e": make_inset_edge_mask(tiles[f"{mat}_w"], "e", 5),
        }

    def same_mat_group(s1, s2):
        if s1 == s2:
            return True
        if s1 in ("dirt", "clay", "stair") and s2 in ("dirt", "clay", "stair"):
            return True
        if s1 in ("gravel", "stair") and s2 in ("gravel", "stair"):
            return True
        return False

    corner_counts = {"dirt": 0, "gravel": 0, "creek": 0}

    # 5.2 Paint dirt, gravel, clay, and creek water with outer-corner rounding & aligned straight edges!
    for gy in range(1, H + 1):
        for gx in range(1, W + 1):
            s = surf[gy][gx]
            if s not in ("dirt", "gravel", "clay", "water"):
                continue
            px, py = gxgy_to_px(gx, gy)
            n_s = surf[gy + 1][gx] if gy < H else s
            e_s = surf[gy][gx + 1] if gx < W else s
            s_s = surf[gy - 1][gx] if gy > 1 else s
            w_s = surf[gy][gx - 1] if gx > 1 else s

            n_same, e_same = same_mat_group(s, n_s), same_mat_group(s, e_s)
            s_same, w_same = same_mat_group(s, s_s), same_mat_group(s, w_s)
            n_g, e_g, s_g, w_g = (n_s == "grass"), (e_s == "grass"), (s_s == "grass"), (w_s == "grass")

            mat_key = "creek" if s == "water" else ("dirt" if s == "clay" else s)

            # Check clean 2-side outer corners (material on 2 adjacent sides, grass on opposite 2 sides!)
            # Note: keep clay outer corners harmonized with dirt_ne/se/sw/nw? Only apply dirt corners to dirt (clay keeps clean clay interior + inset edge)
            corner_key = None
            if s in ("dirt", "gravel", "water"):
                if n_g and e_g and s_same and w_same:
                    corner_key = f"{mat_key}_ne"
                elif s_g and e_g and n_same and w_same:
                    corner_key = f"{mat_key}_se"
                elif s_g and w_g and n_same and e_same:
                    corner_key = f"{mat_key}_sw"
                elif n_g and w_g and s_same and e_same:
                    corner_key = f"{mat_key}_nw"

            if corner_key and corner_key in tiles:
                canvas.paste(tiles[corner_key], (px, py))
                corner_counts[mat_key] += 1
                continue

            # Interior or straight-edge tile
            if s == "dirt":
                canvas.paste(tiles["dirt_full"], (px, py))
            elif s == "gravel":
                # Mix pure author-drawn gravel_full_a with flagstone variant gravel_full_b!
                use_b = ((gx * 11 + gy * 19 + (gx // 2) * 5) % 7) in (0, 3)
                canvas.paste(tiles["gravel_full_b" if use_b and "gravel_full_b" in tiles else "gravel_full_a"], (px, py))
            elif s == "clay":
                use_b = ((gx * 13 + gy * 7) % 5) == 0
                canvas.paste(tiles["clay_full_b" if use_b and "clay_full_b" in tiles else "clay_full"], (px, py))
            elif s == "water":
                w_idx = (gx + gy) % 4
                near_land = (not n_same) or (not e_same) or (not s_same) or (not w_same)
                if near_land and gy < 57 and ((gx * 5 + gy * 3) % 4 == 0):
                    canvas.paste(water["pebble_bottom"], (px, py))
                elif near_land and gy < 55 and ((gx * 7 + gy * 11) % 7 == 0):
                    canvas.paste(water["submerged_grass"], (px, py))
                else:
                    canvas.paste(water[f"water_{w_idx}"], (px, py))

            # Apply aligned inset straight edges on sides bordering grass (0px notch against NE/SE/SW/NW corners!)
            ed = inset_edges[mat_key]
            if n_g:
                canvas.paste(ed["n"], (px, py), ed["n"])
            if s_g:
                canvas.paste(ed["s"], (px, py), ed["s"])
            if w_g:
                canvas.paste(ed["w"], (px, py), ed["w"])
            if e_g:
                canvas.paste(ed["e"], (px, py), ed["e"])

    print(f"Applied rounded outer corners: dirt={corner_counts['dirt']}, gravel={corner_counts['gravel']}, creek={corner_counts['creek']}")

    # Stamp staggered 2.5D cliff shelves & stone staircases cleanly North->South
    cliff_stamps.sort(key=lambda item: (-item[2], item[1]))
    for mod_name, gx, gy_bot in cliff_stamps:
        sp = cliffs[mod_name]
        px, py = gxgy_to_px(gx, gy_bot + 1)
        canvas.paste(sp, (px, py), sp)

    out_ground = ASSETS / "yaoxi_v22_ground.png"
    canvas.save(out_ground)
    canvas.resize((W * T // 3, H * T // 3), Image.Resampling.NEAREST).save(EXP / "preview_v22_ground.png")
    print(f"Saved organic {out_ground} ({canvas.size})")

    # =========================================================================
    # 6. BFS REACHABILITY VERIFICATION ACROSS ALL 5 FUNCTIONAL ZONES!
    # =========================================================================
    bridge_walk_tiles = set()
    for br in bridges:
        bx, by = int(round(br["gx"])), int(round(br["gy"]))
        for gy in range(by - 1, by + 2):
            for gx in range(bx - 5, bx + 6):
                bridge_walk_tiles.add((gx, gy))

    def walkable(gx, gy):
        if gx < 1 or gx > W or gy < 1 or gy > H:
            return False
        if (gx, gy) in bridge_walk_tiles:
            return True
        return grid[gy][gx] not in ("w", "c")

    start = (56, 10)
    visited = {start}
    q = deque([start])
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if (nx, ny) not in visited and walkable(nx, ny):
                visited.add((nx, ny))
                q.append((nx, ny))

    checkpoints = [
        ("① 南口山门驿坪", (56, 16)),
        ("② 西南竹林坡地(Tier1)", (31, 35)),
        ("② 西南竹林台地(Tier2)", (18, 35)),
        ("③ 西北青石古采场(Tier2)", (24, 62)),
        ("③ 古矿洞口(Tier2)", (22, 71)),
        ("④ 翡翠碧潭玉石摩崖岸台", (46, 51)),
        ("④ 东岸石桥通达点", (67, 25)),
        ("⑤ 东岸明代瓯窑龙窑台地(Tier2)", (84, 30)),
        ("④ 东北千佛石塔绝顶(Tier3)", (84, 65)),
        ("④ 东北六角观瀑亭(Tier3)", (96, 68)),
    ]
    all_ok = True
    for label, pt in checkpoints:
        ok = pt in visited
        print(f"  BFS [{'OK' if ok else 'BLOCKED'}] {label:28s} at {pt}")
        if not ok:
            all_ok = False
    assert all_ok, "BFS reachability check failed!"
    print(f"BFS PASSED 100%! Reachable tiles: {len(visited)} / {W*H}")

    # =========================================================================
    # 7. EMIT AUTHORITATIVE game/data/yaoxi_v22_layout.lua
    # =========================================================================
    terrain_lines = ["".join(grid[gy][1:W + 1]) for gy in range(H, 0, -1)]

    # Building exclusion boxes (gx1, gy1, gx2, gy2) so zero trees or flora ever overlap landmarks or bridges!
    excl_boxes = [
        (51, 9, 61, 16),     # south_gate
        (17, 70, 27, 78),    # quarry_tunnel
        (28, 60, 36, 67),    # quarry_winch
        (10, 58, 19, 65),    # quarry_shed
        (41, 52, 50, 61),    # yaoxi_cliff_stele
        (77, 68, 85, 81),    # pagoda
        (91, 67, 101, 76),   # pavilion
        (85, 29, 99, 41),    # dragon_kiln
        (53, 22, 67, 28),    # bridge_south + abutments
        (52, 42, 67, 48),    # bridge_north + abutments
    ]

    def is_safe_tree_spot(gx, gy, allow_road=False):
        ix, iy = int(round(gx)), int(round(gy))
        if ix < 5 or ix > W - 4 or iy < 6 or iy > H - 6:
            return False
        for bx1, by1, bx2, by2 in excl_boxes:
            if bx1 <= gx <= bx2 and by1 <= gy <= by2:
                return False
        # Must not sit in or immediately adjacent (1 tile) to water or cliffs!
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nx, ny = ix + dx, iy + dy
                if 1 <= nx <= W and 1 <= ny <= H:
                    if surf[ny][nx] in ("water", "cliff", "stair"):
                        return False
        if not allow_road and surf[iy][ix] in ("dirt", "gravel", "clay"):
            return False
        return True

    def is_safe_flora_spot(gx, gy):
        ix, iy = int(round(gx)), int(round(gy))
        if ix < 5 or ix > W - 4 or iy < 5 or iy > H - 5:
            return False
        for bx1, by1, bx2, by2 in excl_boxes:
            if bx1 <= gx <= bx2 and by1 <= gy <= by2:
                return False
        if surf[iy][ix] in ("water", "cliff", "stair"):
            return False
        return True

    raw_trees = [
        # Zone 1: South Gate welcoming bamboo & native trees (dry banks only!)
        ("bamboo_c", 47.0, 11.2), ("bamboo_a", 49.5, 13.8), ("bamboo_b", 44.5, 14.2),
        ("bamboo_c", 46.5, 7.8),  ("bamboo_a", 50.2, 8.5),  ("pine_b", 42.5, 8.8),
        ("bamboo_c", 64.5, 8.2),  ("bamboo_b", 67.2, 10.2), ("bamboo_a", 61.5, 7.5),
        ("camphor",  48.2, 17.8), ("camphor",  66.5, 21.0), ("tallow", 46.0, 22.0),

        # Zone 2: SW Wind-Listening Bamboo Forest (lush organic groves framing curved trails!)
        ("bamboo_c", 8.5, 10.5),  ("bamboo_a", 12.2, 9.8),  ("bamboo_b", 16.0, 11.5),
        ("bamboo_c", 10.5, 15.2), ("bamboo_b", 14.8, 16.5), ("bamboo_a", 19.5, 14.5),
        ("bamboo_c", 24.0, 11.2), ("bamboo_b", 28.5, 13.5), ("bamboo_a", 33.2, 11.8),
        ("bamboo_c", 37.8, 14.2), ("bamboo_a", 41.2, 12.5), ("bamboo_b", 21.5, 19.2),
        ("bamboo_c", 9.5, 22.5),  ("bamboo_a", 13.5, 23.2), ("bamboo_b", 26.5, 18.2),
        ("bamboo_c", 36.2, 18.8), ("bamboo_b", 39.8, 17.2),
        ("bamboo_c", 9.5, 33.5),  ("bamboo_a", 13.2, 35.8), ("bamboo_b", 10.2, 38.8),
        ("bamboo_c", 14.8, 39.2), ("bamboo_b", 22.8, 39.5), ("bamboo_a", 25.5, 38.2),
        ("tallow",   12.8, 31.8), ("camphor",  22.5, 32.2), ("peach",  15.2, 32.5),
        ("bamboo_c", 35.8, 28.5), ("bamboo_b", 39.8, 31.2), ("bamboo_a", 35.5, 35.2),
        ("bamboo_c", 39.2, 38.5), ("bamboo_b", 34.2, 42.2), ("bamboo_a", 37.8, 45.2),
        ("camphor",  39.5, 24.5), ("tallow",   31.5, 45.5), ("peach",  42.5, 35.5),
        ("pine_a",   9.8, 46.2),  ("pine_b",   15.8, 46.8), ("pine_a", 20.5, 46.2),

        # Central Emerald Creek & Waterfall Pool Riverside Willows & Mountain Peach (strictly dry bank!)
        ("willow_b", 52.8, 37.2), ("willow_a", 53.2, 29.8),
        ("willow_b", 63.8, 33.5), ("willow_a", 64.2, 39.2),
        ("willow_b", 73.5, 14.2), ("willow_a", 51.5, 15.8),
        ("peach",    51.0, 48.2), ("peach",    67.8, 49.5),
        ("tallow",   49.5, 31.5), ("tallow",   79.8, 11.8),
        ("willow_b", 88.5, 10.5), ("bamboo_c", 94.5, 11.5), ("bamboo_b", 99.5, 13.8),
        ("bamboo_a", 103.5, 11.2), ("pine_a",  92.5, 15.5), ("camphor", 101.5, 16.5),

        # Zone 3: NW Quarry Perimeter Pines & Tallow (Tier 2 & Tier 3 north rim!)
        ("pine_a",   8.2, 68.5),  ("pine_b",   39.8, 70.5),
        ("pine_a",   42.5, 56.5), ("tallow",   8.8, 56.2),
        ("pine_b",   12.0, 78.5), ("pine_a",   28.5, 78.8), ("pine_b", 38.5, 78.5),
        ("pine_a",   47.5, 78.2), ("tallow",   43.5, 65.5), ("bamboo_b", 35.5, 54.5),

        # Zone 5: East Ou Dragon Kiln Terrace Framing Groves (Tier 2)
        ("bamboo_c", 103.5, 27.5), ("bamboo_a", 104.8, 33.5), ("bamboo_b", 103.2, 41.0),
        ("bamboo_c", 104.2, 46.5), ("bamboo_a", 97.5, 46.5),  ("bamboo_b", 92.5, 51.5),
        ("camphor",  76.2, 34.5),  ("peach",    88.8, 49.0),  ("tallow",   101.8, 50.5),
        ("bamboo_c", 74.8, 39.2),  ("bamboo_a", 98.5, 24.5),  ("pine_b",   104.5, 24.2),
        ("camphor",  86.5, 24.5),

        # Zone 4: NE Thousand-Buddha Pagoda & Waterfall Lookout Summit (Tier 3!)
        ("pine_a",   73.8, 72.5),  ("pine_b",   88.8, 77.2),
        ("pine_a",   103.5, 74.5), ("pine_b",   67.5, 77.5), ("pine_a", 96.5, 78.5),
        ("camphor",  102.5, 62.5), ("tallow",   75.2, 63.0), ("peach",  90.5, 61.5),
        ("pine_b",   104.8, 67.5), ("bamboo_c", 72.5, 66.5), ("camphor", 68.5, 64.5),
    ]
    v22_trees = [t for t in raw_trees if is_safe_tree_spot(t[1], t[2])]
    dropped_trees = len(raw_trees) - len(v22_trees)
    print(f"V22 Trees validated: {len(v22_trees)} kept, {dropped_trees} filtered (water/cliff/road/building safe!)")

    raw_ground_flora = [
        ("camellia_b", 51.2, 16.5), ("wildflower_b", 60.8, 16.2), ("fern_a", 49.0, 10.5), ("wildflower_a", 60.5, 11.2),
        ("fern_b", 48.5, 22.5), ("calamus_b", 55.2, 23.2), ("calamus_a", 54.8, 27.8),
        ("calamus_b", 64.5, 22.2), ("calamus_a", 64.8, 28.2),
        ("calamus_b", 54.5, 41.8), ("calamus_a", 63.5, 42.2),
        ("calamus_b", 52.5, 47.0), ("calamus_b", 64.8, 47.2),
        ("fern_b", 44.5, 48.5), ("wildflower_b", 48.2, 49.5), ("camellia_a", 51.8, 41.2),
        ("camellia_b", 45.2, 38.5), ("wildflower_a", 41.5, 29.5), ("fern_a", 44.2, 26.5),
        ("fern_a", 34.2, 27.2), ("wildflower_b", 26.5, 26.5), ("camellia_b", 29.2, 19.5),
        ("fern_b", 15.5, 34.2), ("camellia_a", 22.5, 38.2), ("wildflower_a", 18.8, 25.5),
        ("fern_a", 14.5, 19.8), ("wildflower_b", 35.5, 16.8), ("fern_b", 24.2, 45.8),
        ("fern_b", 11.8, 63.5), ("wildflower_a", 37.5, 61.5), ("fern_a", 16.5, 69.5), ("camellia_b", 34.5, 70.5),
        ("camellia_b", 77.8, 26.5), ("wildflower_b", 87.5, 25.8), ("fern_a", 83.2, 42.8),
        ("fern_b", 98.5, 29.5), ("fern_a", 81.5, 49.5), ("camellia_a", 95.5, 44.5), ("wildflower_a", 75.5, 28.5),
        ("camellia_b", 78.8, 64.5), ("wildflower_b", 88.5, 63.8), ("fern_a", 85.2, 72.5),
        ("wildflower_a", 99.5, 65.2), ("fern_b", 93.2, 74.5), ("camellia_a", 73.5, 69.5),
        ("fern_b", 86.5, 15.5), ("wildflower_b", 95.5, 16.2), ("camellia_b", 74.2, 17.8),
    ]
    v22_ground_flora = [f for f in raw_ground_flora if is_safe_flora_spot(f[1], f[2])]

    elevation_zones = [
        {"gx1": 6,  "gy1": 52, "gx2": 46,  "gy2": 74, "z": 18},
        {"gx1": 6,  "gy1": 30, "gx2": 26,  "gy2": 42, "z": 18},
        {"gx1": 71, "gy1": 22, "gx2": 108, "gy2": 56, "z": 18},
        {"gx1": 70, "gy1": 58, "gx2": 108, "gy2": 83, "z": 36},
    ]

    lua_path = ROOT / "game/data/yaoxi_v22_layout.lua"
    lines = [
        "-- 《永昌古渡》瑶溪 V22 (112x88 五区三级高程) 权威场景布局数据（由 build_yaoxi_v22_map.py 自动生成）",
        'local base = "assets/sw/yaoxi_v22/"',
        "return {",
        f"  w = {W}, h = {H}, tile = {T},",
        '  ground = base .. "yaoxi_v22_ground.png",',
        "  spawn = { 56, 10 },",
        "  portals = {",
        '    { gx = 56, gy = 5, r = 2.0, to = "home", spawn = { 22, 61 }, label = "沿瑶溪古道下山 · 返回永昌古渡" },',
        "  },",
        "  terrain = {",
    ]
    for row_s in terrain_lines:
        lines.append(f'    "{row_s}",')
    lines.append("  },")
    lines.append("  elevationZones = {")
    for ez in elevation_zones:
        lines.append(f"    {{ gx1 = {ez['gx1']}, gy1 = {ez['gy1']}, gx2 = {ez['gx2']}, gy2 = {ez['gy2']}, z = {ez['z']} }},")
    lines.append("  },")
    lines.append("  stairZones = {")
    for sz in stair_zones:
        lines.append(f'    {{ gx1 = {sz["gx1"]}, gy1 = {sz["gy1"]}, gx2 = {sz["gx2"]}, gy2 = {sz["gy2"]}, dir = "{sz["dir"]}", zLow = {sz["zLow"]}, zHigh = {sz["zHigh"]} }},')
    lines.append("  },")
    lines.append("  bridgeKits = {")
    for br in bridges:
        lines.append(f'    {{ id = "{br["id"]}", gx = {br["gx"]}, gy = {br["gy"]} }},')
    lines.append("  },")
    lines.extend([
        "  waterfalls = {",
        '    -- 连瀑急流水帘中段（与两侧湿岩壁共同构成三叠大峡谷飞瀑）',
        '    { frames = { base .. "water/wf_chute_0.png", base .. "water/wf_chute_1.png" }, gx = 57.5, gy = 69.2, order = 3 },',
        '    { frames = { base .. "water/wf_chute_0.png", base .. "water/wf_chute_1.png" }, gx = 57.5, gy = 63.2, order = 3 },',
        '    -- 峡谷两侧纵向湿润崖壁（紧贴水帘左右，接住三级跌水岩颊）',
        '    { frames = { base .. "water/gorge_wall_l.png" }, gx = 55.2, gy = 69.5, order = 4 },',
        '    { frames = { base .. "water/gorge_wall_r.png" }, gx = 59.8, gy = 69.5, order = 4 },',
        '    { frames = { base .. "water/gorge_wall_l.png" }, gx = 55.1, gy = 63.4, order = 4 },',
        '    { frames = { base .. "water/gorge_wall_r.png" }, gx = 59.9, gy = 63.4, order = 4 },',
        '    -- 三级跌水主瀑唇口与分流岩台（2 相位同锚点循环）',
        '    { frames = { base .. "water/wf_crest_0.png",  base .. "water/wf_crest_1.png" },  gx = 57.5, gy = 76.2, order = 5 },',
        '    { frames = { base .. "water/wf_tier32_0.png", base .. "water/wf_tier32_1.png" }, gx = 57.5, gy = 71.8, order = 5 },',
        '    { frames = { base .. "water/wf_shelf_0.png",  base .. "water/wf_shelf_1.png" },  gx = 57.5, gy = 65.8, order = 6 },',
        '    { frames = { base .. "water/wf_tier21_0.png", base .. "water/wf_tier21_1.png" }, gx = 57.5, gy = 59.5, order = 6 },',
        '    -- 瀑底浪花、半浸水湿岩簇与像素飞溅水沫',
        '    { frames = { base .. "water/plunge_splash.png" }, gx = 57.5, gy = 56.6, order = 7, pulse = true },',
        '    { frames = { base .. "water/gorge_boulder_wet.png" }, gx = 54.8, gy = 56.2, order = 7 },',
        '    { frames = { base .. "water/gorge_boulder_wet.png" }, gx = 60.2, gy = 56.0, order = 7 },',
        '    { frames = { base .. "water/wf_mist_spray.png" }, gx = 57.5, gy = 58.2, order = 8, pulse = true },',
        '    { frames = { base .. "water/wf_mist_spray.png" }, gx = 57.5, gy = 65.2, order = 8, pulse = true },',
        "  },",
        "  structures = {",
        '    { base = base .. "landmarks/south_gate_base.png", roof = base .. "landmarks/south_gate_roof.png",',
        "      gx = 56.0, gy = 12.2, sill = 10, fadeBox = { -96, 24, 96, 140, 0.42 }, pillars = { -64, 64 },",
        "      glows = { { -56, 72, 26, 28 }, { 56, 72, 26, 28 } } },",
        '    { base = base .. "landmarks/quarry_tunnel_base.png", roof = base .. "landmarks/quarry_tunnel_roof.png",',
        "      gx = 22.0, gy = 73.2, sill = 12, fadeBox = { -94, 24, 94, 158, 0.44 }, bounds = { { -88, 12, 88, 56 } },",
        "      glows = { { 0, 52, 28, 26 } } },",
        '    { base = base .. "landmarks/quarry_winch_base.png", roof = base .. "landmarks/quarry_winch_roof.png",',
        "      gx = 32.0, gy = 63.0, sill = 10, fadeBox = { -68, 24, 68, 118, 0.40 }, bounds = { { -56, 8, 56, 40 } } },",
        '    { base = base .. "landmarks/quarry_shed_base.png", roof = base .. "landmarks/quarry_shed_roof.png",',
        "      gx = 14.2, gy = 60.5, sill = 10, fadeBox = { -88, 28, 88, 134, 0.40 }, bounds = { { -82, 10, 82, 48 } } },",
        '    { base = base .. "landmarks/yaoxi_cliff_stele_base.png", roof = base .. "landmarks/yaoxi_cliff_stele_roof.png",',
        "      gx = 45.8, gy = 55.2, sill = 14, fadeBox = { -128, 36, 128, 148, 0.46 }, bounds = { { -118, 12, 118, 58 } } },",
        '    { base = base .. "landmarks/pagoda_base.png", roof = base .. "landmarks/pagoda_roof.png",',
        "      gx = 81.0, gy = 71.5, sill = 14, fadeBox = { -70, 44, 70, 330, 0.38 }, bounds = { { -62, 12, 62, 54 } },",
        "      glows = { { 0, 88, 34, 34 } } },",
        '    { base = base .. "landmarks/pavilion_base.png", roof = base .. "landmarks/pavilion_roof.png",',
        "      gx = 96.0, gy = 70.5, sill = 14, fadeBox = { -84, 36, 84, 206, 0.38 }, bounds = { { -70, 12, 70, 56 } },",
        "      glows = { { 0, 96, 38, 38 } } },",
        '    { base = base .. "landmarks/dragon_kiln_base.png", roof = base .. "landmarks/dragon_kiln_roof.png",',
        "      gx = 92.5, gy = 31.5, sill = 18, fadeBox = { -146, 56, 146, 310, 0.42 }, bounds = { { -120, 18, 120, 156 } },",
        "      glows = { { -92, 62, 54, 62 } } },",
        "  },",
        "  v22Trees = {",
    ])
    for kind, gx, gy in v22_trees:
        lines.append(f'    {{ "{kind}", {gx}, {gy} }},')
    lines.append("  },")
    lines.append("  v22GroundFlora = {")
    for kind, gx, gy in v22_ground_flora:
        lines.append(f'    {{ "{kind}", {gx}, {gy} }},')
    lines.append("  },")
    lines.extend([
        "  shorePatches = {",
        "    { 54.5, 48.0 }, { 64.5, 48.5 }, { 56.2, 33.5 }, { 64.2, 20.5 }, { 69.5, 13.5 },",
        "  },",
        "  npcs = {",
        "    {",
        '      id = "lin_kiln", name = "林窑师", role = "瑶溪瓯窑龙窑匠人", gx = 84, gy = 28,',
        '      emote = "sparkle", patrolSpan = 26,',
        "      app = { hairStyle = 5, hairColor = 5, skinColor = 3, shirtColor = 2, pantsColor = 1 },",
        '      say = "这座东岸阶梯古龙窑依山而建，专烧温州缥瓷青釉！往北再登一段石阶，便是千佛石塔和观瀑凉亭。",',
        "    },",
        "    {",
        '      id = "zhu_woodman", name = "阿竹", role = "瑶溪山樵", gx = 54, gy = 18,',
        '      emote = "music", patrolSpan = 28,',
        "      app = { hairStyle = 1, hairColor = 1, skinColor = 3, shirtColor = 3, pantsColor = 2 },",
        '      say = "西边听风竹林可采毛竹，拾级上西北高台是青石古采场；过两座石拱桥，东岸就是瓯窑龙窑与千佛塔绝顶！",',
        "    },",
        "    {",
        '      id = "shi_mason", name = "石匠老周", role = "青石采场石匠", gx = 24, gy = 61,',
        '      emote = "happy", patrolSpan = 24,',
        "      app = { hairStyle = 3, hairColor = 1, skinColor = 4, shirtColor = 1, pantsColor = 3 },",
        '      say = "北边岩壁里开着老青石矿洞，边上木绞盘正吊运修海塘的大青石呢！",',
        "    },",
        "  },",
        "  atmosphere = {",
        "    beams = { { 57.5, 68, 128, 380, 0.3 }, { 56, 15, 86, 260, 1.4 }, { 88, 70, 108, 320, 2.1 }, { 24, 62, 96, 280, 3.0 }, { 88, 34, 96, 280, 4.1 } },",
        "    mists = { { 57.5, 56.5, 136, 54, 22 }, { 57.5, 68.0, 96, 42, 10 }, { 86, 68, 105, 42, 8 } },",
        "    glints = { { 55, 53 }, { 60, 52 }, { 58, 46 }, { 58, 38 }, { 59, 31 }, { 62, 23 }, { 66, 17 }, { 73, 10 }, { 81, 5 } },",
        "    lamps = { { 56, 14, 34 }, { 81, 74, 40 }, { 96, 73, 42 }, { 89, 33, 52 }, { 22, 74, 34 }, { 14, 61, 30 } },",
        "  },",
        "}",
    ])
    lua_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote organic Yaoxi V22 layout: {lua_path} ({len(lines)} lines)")


if __name__ == "__main__":
    build_yaoxi_v22()
