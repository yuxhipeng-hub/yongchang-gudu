# 《永昌古渡》专业像素资产自动处理入库脚本
# 功能：
#   1. 自动把 制作源/待入库/ 里的纯白底(#FFFFFF)或洋红底生图干净抠透明 + De-fringe 去杂边
#   2. 若存在 hero_sheet.png（4x4 序列帧表），自动切分成 16 帧 down_0..3 / up_0..3 / left_0..3 / right_0..3
#   3. 若存在 house_yongchang.png / tree_banyan.png，自动缩放对齐星露谷比例入库
#   4. 若存在 props_wenzhou_set1.png / workshops_wenzhou.png（2x2 四合一），自动切分为独立精灵入库

from PIL import Image
import os

ROOT = os.path.dirname(os.path.abspath(__file__))
INBOX = os.path.join(ROOT, "待入库")
GAME_ASSETS = os.path.abspath(os.path.join(ROOT, "..", "game", "assets"))
SONG_DIR = os.path.join(GAME_ASSETS, "song_wenzhou")
HERO_FRAMES = os.path.join(SONG_DIR, "hero_frames")
WENZHOU_DIR = os.path.join(GAME_ASSETS, "wenzhou")

os.makedirs(HERO_FRAMES, exist_ok=True)
os.makedirs(WENZHOU_DIR, exist_ok=True)

def flood_remove_white_bg(im, thresh=236):
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    vis = [[False] * w for _ in range(h)]
    stack = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    while stack:
        x, y = stack.pop()
        if x < 0 or x >= w or y < 0 or y >= h or vis[y][x]:
            continue
        r, g, b, a = px[x, y]
        if a == 0 or (r >= thresh and g >= thresh and b >= thresh):
            vis[y][x] = True
            px[x, y] = (0, 0, 0, 0)
            stack.extend([(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])
    # 柔和去白边（仅处理与透明相邻的浅灰白毛刺）
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and r > 215 and g > 215 and b > 215:
                for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                        px[x, y] = (0, 0, 0, 0)
                        break
    return im

def process_hero_sheet(path):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    cw, ch = w // 4, h // 4
    dirs = ["down", "up", "left", "right"]
    for row, d in enumerate(dirs):
        for col in range(4):
            cell = im.crop((col * cw, row * ch, (col + 1) * cw, (row + 1) * ch))
            cell = flood_remove_white_bg(cell)
            bbox = cell.getbbox()
            if bbox:
                cell = cell.crop(bbox)
            # 统一高度为 96px（配合 baseScale=0.46 完美对齐星露谷 1:1.8 比例）
            nh = 96
            nw = max(1, int(cell.width * nh / max(1, cell.height)))
            cell = cell.resize((nw, nh), Image.Resampling.NEAREST)
            cell.save(os.path.join(HERO_FRAMES, f"{d}_{col}.png"))
    print(f"[OK] hero_sheet 已切分 16 帧到 {HERO_FRAMES}")

def process_single(src_name, dst_path, target_w):
    p = os.path.join(INBOX, src_name)
    if not os.path.exists(p):
        return
    im = flood_remove_white_bg(Image.open(p))
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    nh = max(1, int(im.height * target_w / max(1, im.width)))
    im = im.resize((target_w, nh), Image.Resampling.NEAREST)
    im.save(dst_path)
    print(f"[OK] {src_name} -> {dst_path} ({target_w}x{nh})")

def process_quad(src_name, outputs):
    p = os.path.join(INBOX, src_name)
    if not os.path.exists(p):
        return
    im = Image.open(p).convert("RGBA")
    w, h = im.size
    hw, hh = w // 2, h // 2
    boxes = [(0, 0, hw, hh), (hw, 0, w, hh), (0, hh, hw, h), (hw, hh, w, h)]
    for box, (dst_name, tw) in zip(boxes, outputs):
        cell = flood_remove_white_bg(im.crop(box))
        bbox = cell.getbbox()
        if bbox:
            cell = cell.crop(bbox)
        nh = max(1, int(cell.height * tw / max(1, cell.width)))
        cell = cell.resize((tw, nh), Image.Resampling.NEAREST)
        dst = os.path.join(WENZHOU_DIR, dst_name)
        cell.save(dst)
        print(f"[OK] {src_name} 切片 -> {dst} ({tw}x{nh})")

if __name__ == "__main__":
    print("=== 扫描 制作源/待入库/ ===")
    hero_p = os.path.join(INBOX, "hero_sheet.png")
    if os.path.exists(hero_p):
        process_hero_sheet(hero_p)
    process_single("house_yongchang.png", os.path.join(WENZHOU_DIR, "house_matouqiang.png"), 240)
    process_single("tree_banyan.png", os.path.join(WENZHOU_DIR, "tree_banyan.png"), 120)
    process_quad("props_wenzhou_set1.png", [
        ("tree_ougan.png", 64),
        ("bamboo_cluster.png", 56),
        ("stone_well.png", 44),
        ("shipping_bin.png", 44),
    ])
    process_quad("workshops_wenzhou.png", [
        ("ws_ou_kiln.png", 52),
        ("ws_dye_vat.png", 52),
        ("ws_fishball_pot.png", 52),
        ("wave_wall_lantern.png", 52),
    ])
    print("=== 扫描完成！请重新运行 ./运行游戏.ps1 查看实机效果 ===")
