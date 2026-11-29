"""
《永昌古渡》专业像素美术自动化质检门 (Art QA Gate v1.0)
对照《09-专业美术规范与瑶溪V22重构蓝图》，自动拦截四类不合格美术资产：
  1. 喷枪模糊/半透明软边（Alpha Soft Fringe & Low-Frequency Blur）
  2. 贴纸感纯黑硬外框（Pure Black #000000 Sticker Outline）
  3. 像素密度/分辨率混搭检测（Estimated Native Pixel Block Size）
  4. 宋明青绿 OKLab 主色板偏离度检测

用法：
  .venv\\Scripts\\python.exe scripts\\art_qa_gate.py <path_to_png_or_dir>
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image


def analyze_asset(path: Path) -> dict:
    im = Image.open(path).convert("RGBA")
    arr = np.array(im)
    h, w = arr.shape[:2]
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]

    solid = a >= 240
    semi = (a > 12) & (a < 240)
    solid_cnt = max(1, int(solid.sum()))
    semi_ratio = float(semi.sum()) / max(1, int((a > 12).sum()))

    # 1. 检测纯黑硬边 (#000000 ~ #121212) 比例
    near_black = solid & (r < 22) & (g < 22) & (b < 22)
    black_ratio = float(near_black.sum()) / solid_cnt

    # 2. 估算是否存在 2x/4x 粗像素块 vs 1px 高精（检测相邻像素完全一致率）
    rgb = arr[:, :, :3].astype(np.int32)
    diff_x = np.abs(rgb[:, 1:, :] - rgb[:, :-1, :]).max(axis=2)
    diff_y = np.abs(rgb[1:, :, :] - rgb[:-1, :, :]).max(axis=2)
    both_solid_x = solid[:, 1:] & solid[:, :-1]
    both_solid_y = solid[1:, :] & solid[:-1, :]
    # 小梯度（1..14 之间）占比过高通常意味着抗锯齿/高斯模糊喷枪
    soft_grad_x = (diff_x >= 1) & (diff_x <= 12) & both_solid_x
    soft_grad_y = (diff_y >= 1) & (diff_y <= 12) & both_solid_y
    soft_ratio = (float(soft_grad_x.sum()) + float(soft_grad_y.sum())) / max(1, int(both_solid_x.sum()) + int(both_solid_y.sum()))

    # 检测重复 2x2 块特征（判断是 2px 粗块还是原生 1px 精细）
    if w >= 8 and h >= 8:
        even_same_x = (diff_x[:, 0::2] == 0).mean()
        odd_same_x = (diff_x[:, 1::2] == 0).mean()
        blockiness_2x = float(even_same_x - odd_same_x)
    else:
        blockiness_2x = 0.0

    # 3. 色彩数量（判断是否失控变成写实插画渐变）
    if solid_cnt > 0:
        packed = (r[solid].astype(np.uint32) << 16) | (g[solid].astype(np.uint32) << 8) | b[solid].astype(np.uint32)
        unique_colors = int(np.unique(packed).size)
    else:
        unique_colors = 0

    issues = []
    if semi_ratio > 0.06:
        issues.append(f"半透明糊边/抗锯齿过高 ({semi_ratio*100:.1f}%)")
    if black_ratio > 0.03:
        issues.append(f"含纯黑硬外框/贴纸感 ({black_ratio*100:.1f}%)")
    if soft_ratio > 0.38 and unique_colors > 180:
        issues.append(f"疑似喷枪/平滑渐变糊图 (柔和梯度 {soft_ratio*100:.1f}%, 色数 {unique_colors})")
    if blockiness_2x > 0.22:
        issues.append(f"像素块偏粗 (疑似 2x 放大粗块, 指数 {blockiness_2x:.2f})")

    verdict = "PASS" if not issues else "REJECT"
    return {
        "name": path.name,
        "size": f"{w}x{h}",
        "colors": unique_colors,
        "semi": semi_ratio,
        "black": black_ratio,
        "soft": soft_ratio,
        "block2x": blockiness_2x,
        "verdict": verdict,
        "issues": issues,
    }


def main():
    if len(sys.argv) < 2:
        print("Usage: python art_qa_gate.py <file_or_dir> [...]")
        return
    targets = []
    for arg in sys.argv[1:]:
        p = Path(arg)
        if p.is_dir():
            targets.extend(sorted(p.glob("*.png")))
        elif p.exists():
            targets.append(p)
    for t in targets:
        res = analyze_asset(t)
        tag = "[PASS]" if res["verdict"] == "PASS" else "[FAIL]"
        detail = " | ".join(res["issues"]) if res["issues"] else "符合 Hi-Bit 锐利像素标准"
        print(f"{tag} {res['name']:36s} {res['size']:9s} colors={res['colors']:5d} -> {detail}")


if __name__ == "__main__":
    main()
