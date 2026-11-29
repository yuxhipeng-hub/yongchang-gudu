"""
Yaoxi V22 Batches B, C, D Precision Slicer & Overlay Alignment Validator
Uses true alpha-projection gutter segmentation (zero clipping!) + crisp hard-alpha downsampling
matched to 1:1 32px-tile Hi-Bit world scale, and produces a visual overlay QA sheet.

Outputs into: game/assets/sw/yaoxi_v22/{flora,bridge,landmarks}/
Outputs QA sheet into: exp_V22_yaoxi/qa_batch_bcd_sheet.png
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(r"d:\开源游戏大赛\永昌古渡")
SRC = ROOT / "制作源/待入库/瑶溪V22_Images2.6"
OUT_BASE = ROOT / "game/assets/sw/yaoxi_v22"
EXP = ROOT / "实验_岩壁管线_20261126/exp_V22_yaoxi"
for sub in ("flora", "bridge", "landmarks"):
    (OUT_BASE / sub).mkdir(parents=True, exist_ok=True)
EXP.mkdir(parents=True, exist_ok=True)


def crisp_resize_alpha(img: Image.Image, tw: int, th: int, alpha_thresh: int = 132, n_colors: int = 32) -> Image.Image:
    """Premultiply-safe color bleed + BOX downsample + crisp palette quantization + 1-bit hard alpha."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba)
    a_mask = arr[:, :, 3] > 24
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
    out_arr = np.dstack([np.array(q_rgb), np.where(np.array(small_a) >= alpha_thresh, 255, 0).astype(np.uint8)])
    # Remove detached stray neighbor specks / twigs (any small disconnected island far from main body)
    h, w = out_arr.shape[:2]
    vis = np.zeros((h, w), dtype=bool)
    solid = out_arr[:, :, 3] > 0
    comps = []
    for y in range(h):
        for x in range(w):
            if solid[y, x] and not vis[y, x]:
                stack = [(y, x)]
                comp = []
                vis[y, x] = True
                while stack:
                    cy, cx = stack.pop()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and solid[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                stack.append((ny, nx))
                comps.append(comp)
    if comps:
        comps.sort(key=len, reverse=True)
        # Dilate all major components (>= 80px) by 5px; any smaller island outside that halo is a stray neighbor twig/speck!
        major_mask = np.zeros((h, w), dtype=bool)
        for comp in comps:
            if len(comp) >= 80 or comp is comps[0]:
                for cy, cx in comp:
                    major_mask[cy, cx] = True
        halo = major_mask.copy()
        for _ in range(5):
            nh = halo.copy()
            nh[1:, :] |= halo[:-1, :]
            nh[:-1, :] |= halo[1:, :]
            nh[:, 1:] |= halo[:, :-1]
            nh[:, :-1] |= halo[:, 1:]
            halo = nh
        for comp in comps[1:]:
            if len(comp) < 8 or (len(comp) < 80 and not any(halo[cy, cx] for cy, cx in comp)):
                for cy, cx in comp:
                    out_arr[cy, cx] = [0, 0, 0, 0]
    out_arr[out_arr[:, :, 3] == 0] = [0, 0, 0, 0]
    return Image.fromarray(out_arr)


def find_spans(proj: np.ndarray, min_gap: int = 6, min_len: int = 12):
    """Find contiguous non-empty spans along a 1D boolean mask, merging tiny gaps."""
    # Close gaps smaller than min_gap
    filled = proj.copy()
    n = len(filled)
    i = 0
    while i < n:
        if not filled[i]:
            j = i
            while j < n and not filled[j]:
                j += 1
            if i > 0 and j < n and (j - i) < min_gap:
                filled[i:j] = True
            i = j
        else:
            i += 1
    spans = []
    i = 0
    while i < n:
        if filled[i]:
            j = i
            while j < n and filled[j]:
                j += 1
            if (j - i) >= min_len:
                spans.append((i, j))
            i = j
        else:
            i += 1
    return spans


def crop_tight(im: Image.Image, alpha_thresh: int = 96) -> Image.Image:
    a = np.array(im.convert("RGBA"))[:, :, 3]
    ys, xs = np.where(a >= alpha_thresh)
    if len(xs) == 0:
        return im
    return im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def split_row_items(im: Image.Image, expected_rows: int, alpha_thresh: int = 96, min_gap_y: int = 14, min_gap_x: int = 8):
    """Extract row-major list of cropped items using exact alpha gutters (never clips sprites!)."""
    arr = np.array(im.convert("RGBA"))
    mask = arr[:, :, 3] >= alpha_thresh
    row_spans = find_spans(mask.any(axis=1), min_gap=min_gap_y, min_len=24)
    rows_out = []
    for y0, y1 in row_spans:
        sub_mask = mask[y0:y1, :]
        col_spans = find_spans(sub_mask.any(axis=0), min_gap=min_gap_x, min_len=16)
        row_imgs = []
        for x0, x1 in col_spans:
            row_imgs.append(crop_tight(im.crop((x0, y0, x1, y1)), alpha_thresh))
        rows_out.append(row_imgs)
    return rows_out


def scale_by_factor(im: Image.Image, factor: float, n_colors: int = 32) -> Image.Image:
    tw = max(4, int(round(im.size[0] * factor)))
    th = max(4, int(round(im.size[1] * factor)))
    return crisp_resize_alpha(im, tw, th, alpha_thresh=130, n_colors=n_colors)


def pad_to_same_anchor(base: Image.Image, overlay: Image.Image, dx: int = 0, dy: int = 0):
    """Place base and overlay onto shared canvas (anchor 0.5, 0.0 bottom-center) so they align 1:1 in Dora."""
    # Compute combined bounds where base bottom-center is at (0, 0), overlay bottom-center is at (dx, dy) (y up -> screen -dy)
    bw, bh = base.size
    ow, oh = overlay.size
    bx0, by0 = -bw // 2, -bh
    bx1, by1 = bx0 + bw, 0
    ox0, oy0 = dx - ow // 2, -dy - oh
    ox1, oy1 = ox0 + ow, -dy
    # Make canvas symmetric around x=0 so anchor (0.5, 0.0) stays centered on base!
    half_w = max(abs(bx0), abs(bx1), abs(ox0), abs(ox1))
    cw = half_w * 2
    top_y = min(by0, oy0)
    bot_y = max(by1, oy1)
    ch = bot_y - top_y
    c_base = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    c_over = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    c_base.paste(base, (half_w + bx0, by0 - top_y), base)
    c_over.paste(overlay, (half_w + ox0, oy0 - top_y), overlay)
    return c_base, c_over


def split_pair_in_box(im: Image.Image, x0: int, y0: int, x1: int, y1: int):
    """Split a left/right (trunk/canopy) pair inside a cell using connected components or min-alpha vertical seam."""
    sub = im.crop((x0, y0, x1, y1))
    arr = np.array(sub.convert("RGBA"))
    a = arr[:, :, 3] >= 120
    # First check if there is a pure empty-column gutter in the middle 25%..65%
    col_cnt = a.sum(axis=0)
    w = sub.size[0]
    lo, hi = int(w * 0.25), int(w * 0.65)
    zeros = [x for x in range(lo, hi) if col_cnt[x] == 0]
    if zeros:
        cut = zeros[len(zeros) // 2]
    else:
        cut = lo + int(np.argmin(col_cnt[lo:hi]))
    left = crop_tight(sub.crop((0, 0, cut, sub.size[1])), 100)
    right = crop_tight(sub.crop((cut, 0, w, sub.size[1])), 100)
    return left, right


def keep_largest_component(im: Image.Image) -> Image.Image:
    """Keep only the primary connected silhouette (for single-body trunks so zero neighbor twigs survive)."""
    arr = np.array(im.convert("RGBA"))
    h, w = arr.shape[:2]
    solid = arr[:, :, 3] > 0
    vis = np.zeros((h, w), dtype=bool)
    comps = []
    for y in range(h):
        for x in range(w):
            if solid[y, x] and not vis[y, x]:
                stack = [(y, x)]
                comp = []
                vis[y, x] = True
                while stack:
                    cy, cx = stack.pop()
                    comp.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < h and 0 <= nx < w and solid[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                stack.append((ny, nx))
                comps.append(comp)
    if len(comps) > 1:
        comps.sort(key=len, reverse=True)
        # Keep main trunk plus any secondary bamboo stalk >= 25% of main body (for multi-culm bamboo_a/b/c)
        thresh = len(comps[0]) * 0.22
        for comp in comps[1:]:
            if len(comp) < thresh:
                for cy, cx in comp:
                    arr[cy, cx] = [0, 0, 0, 0]
    return Image.fromarray(arr)


def slice_batch_b_flora():
    im = Image.open(SRC / "yaoxi_flora_unified_sheet.png").convert("RGBA")
    w, h = im.size
    out = {}
    r0_names = ["bamboo_a", "bamboo_b", "bamboo_c", "pine_a", "pine_b"]
    r1_names = ["willow_a", "willow_b", "camphor", "peach", "tallow"]
    r2_names = ["fern_a", "fern_b", "calamus_a", "calamus_b", "camellia_a", "camellia_b", "wildflower_a", "wildflower_b"]

    tree_align = {
        "bamboo_a": (0, 8, 0.46),
        "bamboo_b": (10, 14, 0.46),
        "bamboo_c": (2, 10, 0.46),
        "pine_a":   (14, 31, 0.50),
        "pine_b":   (5, 34, 0.50),
        "willow_a": (7, 10, 0.48),
        "willow_b": (7, 14, 0.50),
        "camphor":  (2, 29, 0.50),
        "peach":    (2, 22, 0.48),
        "tallow":   (5, 24, 0.50),
    }

    # Exact 5 column x-ranges for row 0 and row 1 (derived from actual transparent gutters)
    r0_boxes = [(20, 300), (305, 625), (625, 922), (922, 1295), (1295, w)]
    r1_boxes = [(0, 230), (235, 608), (608, 950), (950, 1290), (1290, w)]
    for row_idx, (y0, y1, names, boxes) in enumerate([
        (0, 324, r0_names, r0_boxes),
        (324, 650, r1_names, r1_boxes),
    ]):
        for i, nm in enumerate(names):
            bx0, bx1 = boxes[i]
            tr_raw, ca_raw = split_pair_in_box(im, bx0, y0, bx1, y1)
            dx, dy, sc = tree_align[nm]
            tr = keep_largest_component(scale_by_factor(tr_raw, sc, n_colors=24))
            ca = keep_largest_component(scale_by_factor(ca_raw, sc, n_colors=28))
            tr_p, ca_p = pad_to_same_anchor(tr, ca, dx=dx, dy=dy)
            tr_p.save(OUT_BASE / "flora" / f"{nm}_trunk.png")
            ca_p.save(OUT_BASE / "flora" / f"{nm}_canopy.png")
            out[nm] = (tr_p, ca_p)

    # Row 2: 8 clean ground flora tufts (exact gutters verified!)
    r2_boxes = [(0, 310), (310, 616), (616, 960), (960, 1280)]
    for i, (bx0, bx1) in enumerate(r2_boxes):
        a_raw, b_raw = split_pair_in_box(im, bx0, 650, bx1, h)
        sp_a = scale_by_factor(a_raw, 0.24, n_colors=22)
        sp_b = scale_by_factor(b_raw, 0.24, n_colors=22)
        nm_a, nm_b = r2_names[i * 2], r2_names[i * 2 + 1]
        sp_a.save(OUT_BASE / "flora" / f"{nm_a}.png")
        sp_b.save(OUT_BASE / "flora" / f"{nm_b}.png")
        out[nm_a], out[nm_b] = sp_a, sp_b

    print(f"Saved Batch B flora (10 trunk/canopy pairs + 8 ground tufts) into {OUT_BASE / 'flora'}")
    return out


def slice_batch_c_bridge():
    im = Image.open(SRC / "yaoxi_bridge_kit.png").convert("RGBA")
    rows = split_row_items(im, 2, alpha_thresh=90, min_gap_y=20, min_gap_x=16)
    print("Bridge row item counts:", [len(r) for r in rows])
    # Scale 0.42 -> deck ~202x134 (6.3 tiles wide arch bridge!), abutments ~190x159
    sc = 0.42
    deck = scale_by_factor(rows[0][0], sc, n_colors=28)
    rail = scale_by_factor(rows[0][1], sc, n_colors=26)
    shadow = scale_by_factor(rows[0][2], sc, n_colors=20)
    abut_l = scale_by_factor(rows[1][0], sc, n_colors=28)
    abut_r = scale_by_factor(rows[1][1], sc, n_colors=28)
    shore = scale_by_factor(rows[1][2], 0.28, n_colors=24)

    # Align front_rail over the south face of deck (deck arch bottom-center; rail sits at the south front edge of deck!)
    deck_p, rail_p = pad_to_same_anchor(deck, rail, dx=0, dy=30)
    deck_p.save(OUT_BASE / "bridge" / "bridge_deck.png")
    rail_p.save(OUT_BASE / "bridge" / "bridge_front_rail.png")
    shadow.save(OUT_BASE / "bridge" / "bridge_shadow.png")
    abut_l.save(OUT_BASE / "bridge" / "bridge_abut_l.png")
    abut_r.save(OUT_BASE / "bridge" / "bridge_abut_r.png")
    shore.save(OUT_BASE / "bridge" / "bridge_shore_patch.png")
    print(f"Saved Batch C bridge kit into {OUT_BASE / 'bridge'}: deck={deck_p.size}, abut={abut_l.size}")
    return {"deck": deck_p, "rail": rail_p, "shadow": shadow, "abut_l": abut_l, "abut_r": abut_r, "shore": shore}


def slice_batch_d_landmarks():
    out = {}

    # 1. Dragon Kiln (2 side-by-side: base left, roof right)
    im = Image.open(SRC / "yaoxi_dragon_kiln_layers.png").convert("RGBA")
    rows = split_row_items(im, 1, alpha_thresh=90, min_gap_y=20, min_gap_x=20)
    print("Dragon Kiln items:", [len(r) for r in rows])
    sc_k = 0.42  # ~340x302 world px
    kb = scale_by_factor(rows[0][0], sc_k, n_colors=32)
    kr = scale_by_factor(rows[0][1], sc_k, n_colors=32)
    # Roof sits diagonally shifted slightly up-right over the open chambers & firebox awning
    kb_p, kr_p = pad_to_same_anchor(kb, kr, dx=1, dy=44)
    kb_p.save(OUT_BASE / "landmarks" / "dragon_kiln_base.png")
    kr_p.save(OUT_BASE / "landmarks" / "dragon_kiln_roof.png")
    out["dragon_kiln"] = (kb_p, kr_p)

    # 2. Quarry landmarks (3x2: col0 tunnel, col1 winch, col2 stonemason shed; top=base, bot=roof)
    im = Image.open(SRC / "yaoxi_quarry_landmarks_layers.png").convert("RGBA")
    rows = split_row_items(im, 2, alpha_thresh=90, min_gap_y=16, min_gap_x=10)
    print("Quarry landmark items:", [len(r) for r in rows])
    q_specs = [
        ("quarry_tunnel", 0.38, 0, 26),
        ("quarry_winch",  0.34, 0, 4),
        ("quarry_shed",   0.38, 0, 56),
    ]
    for c, (nm, sc, dx, dy) in enumerate(q_specs):
        b = scale_by_factor(rows[0][c], sc, n_colors=30)
        r = scale_by_factor(rows[1][c], sc, n_colors=30)
        bp, rp = pad_to_same_anchor(b, r, dx=dx, dy=dy)
        bp.save(OUT_BASE / "landmarks" / f"{nm}_base.png")
        rp.save(OUT_BASE / "landmarks" / f"{nm}_roof.png")
        out[nm] = (bp, rp)

    # 3. Pagoda & Pavilion (2x2: col0 pagoda, col1 pavilion; top=base, bot=roof)
    im = Image.open(SRC / "yaoxi_pagoda_pavilion_layers.png").convert("RGBA")
    rows = split_row_items(im, 2, alpha_thresh=90, min_gap_y=16, min_gap_x=20)
    print("Pagoda & Pavilion items:", [len(r) for r in rows])
    # Pagoda: base ~158x184, upper tower stacks right on the top ledge of plinth!
    pb = scale_by_factor(rows[0][0], 0.34, n_colors=28)
    pr = scale_by_factor(rows[1][0], 0.34, n_colors=28)
    pb_p, pr_p = pad_to_same_anchor(pb, pr, dx=0, dy=118)
    pb_p.save(OUT_BASE / "landmarks" / "pagoda_base.png")
    pr_p.save(OUT_BASE / "landmarks" / "pagoda_roof.png")
    out["pagoda"] = (pb_p, pr_p)

    # Hex Pavilion: base ~170x157, roof sits right on top of the 6 pillars!
    vb = scale_by_factor(rows[0][1], 0.34, n_colors=28)
    vr = scale_by_factor(rows[1][1], 0.36, n_colors=28)
    vb_p, vr_p = pad_to_same_anchor(vb, vr, dx=0, dy=88)
    vb_p.save(OUT_BASE / "landmarks" / "pavilion_base.png")
    vr_p.save(OUT_BASE / "landmarks" / "pavilion_roof.png")
    out["pavilion"] = (vb_p, vr_p)

    # 4. South Gate & Yaoxi Jade-Stone Cliff Carving (2x2: col0 gate, col1 stele cliff)
    im = Image.open(SRC / "yaoxi_gate_stele_layers.png").convert("RGBA")
    rows = split_row_items(im, 2, alpha_thresh=90, min_gap_y=16, min_gap_x=20)
    print("Gate & Stele items:", [len(r) for r in rows])
    gb = scale_by_factor(rows[0][0], 0.25, n_colors=28)
    gr = scale_by_factor(rows[1][0], 0.27, n_colors=28)
    gb_p, gr_p = pad_to_same_anchor(gb, gr, dx=0, dy=64)
    gb_p.save(OUT_BASE / "landmarks" / "south_gate_base.png")
    gr_p.save(OUT_BASE / "landmarks" / "south_gate_roof.png")
    out["south_gate"] = (gb_p, gr_p)

    # Yaoxi Jade-Stone Cliff Carving: base terraced cliff foot + upper inscribed "瑶溪玉石" cliff wall!
    sb = scale_by_factor(rows[0][1], 0.34, n_colors=28)
    sr = scale_by_factor(rows[1][1], 0.34, n_colors=28)
    sb_p, sr_p = pad_to_same_anchor(sb, sr, dx=0, dy=36)
    sb_p.save(OUT_BASE / "landmarks" / "yaoxi_cliff_stele_base.png")
    sr_p.save(OUT_BASE / "landmarks" / "yaoxi_cliff_stele_roof.png")
    out["yaoxi_stele"] = (sb_p, sr_p)

    print(f"Saved Batch D landmarks into {OUT_BASE / 'landmarks'}")
    return out


def build_bcd_qa_sheet(flora, bridge, landmarks):
    """Composite every pair overlaid onto a clean grass backdrop so we verify alignment to the exact pixel!"""
    W, H = 1280, 920
    canvas = Image.new("RGBA", (W, H), (131, 202, 102, 255))

    def stamp_pair(pair, cx, by):
        b, r = pair
        x = cx - b.size[0] // 2
        y = by - b.size[1]
        canvas.paste(b, (x, y), b)
        canvas.paste(r, (x, y), r)

    # Row 1: All 10 flora tree/bamboo pairs overlaid!
    tree_keys = ["bamboo_a", "bamboo_b", "bamboo_c", "pine_a", "pine_b", "willow_a", "willow_b", "camphor", "peach", "tallow"]
    for i, k in enumerate(tree_keys):
        stamp_pair(flora[k], 68 + i * 124, 155)

    # Row 2: Ground flora + Full Bridge Assembly!
    for i, k in enumerate(["fern_a", "fern_b", "calamus_a", "calamus_b", "camellia_a", "camellia_b", "wildflower_a", "wildflower_b"]):
        if k in flora:
            sp = flora[k]
            canvas.paste(sp, (30 + i * 52, 210), sp)

    # Bridge assembly on right of row 2
    bx, by = 820, 320
    canvas.paste(bridge["shadow"], (bx - bridge["shadow"].size[0] // 2, by - 58), bridge["shadow"])
    canvas.paste(bridge["abut_l"], (bx - 210, by - 120), bridge["abut_l"])
    canvas.paste(bridge["abut_r"], (bx + 25, by - 120), bridge["abut_r"])
    stamp_pair((bridge["deck"], bridge["rail"]), bx, by)

    # Row 3: Dragon Kiln + Quarry landmarks
    stamp_pair(landmarks["dragon_kiln"], 200, 620)
    stamp_pair(landmarks["quarry_tunnel"], 490, 560)
    stamp_pair(landmarks["quarry_winch"], 710, 560)
    stamp_pair(landmarks["quarry_shed"], 960, 560)

    # Row 4: Pagoda + Pavilion + South Gate + Yaoxi Jade-Stone Cliff Carving
    stamp_pair(landmarks["pagoda"], 140, 900)
    stamp_pair(landmarks["pavilion"], 390, 880)
    stamp_pair(landmarks["south_gate"], 680, 880)
    stamp_pair(landmarks["yaoxi_stele"], 1040, 880)

    canvas.save(EXP / "qa_batch_bcd_sheet.png")
    print(f"Saved Batch B/C/D Overlay QA Sheet: {EXP / 'qa_batch_bcd_sheet.png'}")


if __name__ == "__main__":
    fl = slice_batch_b_flora()
    br = slice_batch_c_bridge()
    lm = slice_batch_d_landmarks()
    build_bcd_qa_sheet(fl, br, lm)
