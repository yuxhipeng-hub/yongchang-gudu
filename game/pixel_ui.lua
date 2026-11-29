-- 宋韵温州 · 宣纸青瓷黛青国风像素 UI 绘图库（彻底脱离星露谷欧美木框，保持明亮锐利直角像素）
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local UI = {
  ink = 0x1d2b36,        -- 徽墨深靛青字（高对比）
  inkSoft = 0x4a606e,    -- 青灰副字
  white = 0xfaf7ee,      -- 宣纸亮白
  pale = 0xf4efe0,       -- 暖米宣纸
  soft = 0xd2e6e4,       -- 淡天青
  gold = 0xf5c85c,       -- 暖金
  goldDark = 0xa86814,   -- 铜钱深金
  mint = 0x2a7a68,       -- 瓯窑青瓷绿
  danger = 0xc93b2b,     -- 温州朱红印章红
}

-- 宋韵温州宣纸 + 黛青木框 + 瓯窑天青 + 朱红印章色板（纯直角硬像素边）
local STYLES = {
  -- 宣纸主窗体（黛青细木外框 + 暖白宣纸底）
  parchment = {
    border = 0x162630, outer = 0x2d4e5e, outerHi = 0x5c8fa1, outerLo = 0x1d3542,
    fill = 0xf7f3e6, fillHi = 0xfffdf5, fillLo = 0xe3dcc8,
  },
  -- 物品格（未选中：清雅青瓷浅格）
  slot = {
    border = 0x203a47, outer = 0x4d7d8a, outerHi = 0x355c69, outerLo = 0x89b8c2,
    fill = 0xe8f0ec, fillHi = 0xd5e3de, fillLo = 0xf7fcf9,
  },
  -- 选中格（温州朱红印章粗框高亮！）
  slot_active = {
    border = 0x591410, outer = 0xc93b2b, outerHi = 0xf27968, outerLo = 0x8a2016,
    fill = 0xfff8e6, fillHi = 0xffffff, fillLo = 0xf2dfb8,
  },
  -- 黛青常驻按钮
  wood = {
    border = 0x162630, outer = 0x2c5263, outerHi = 0x5d94ab, outerLo = 0x1c3745,
    fill = 0x3c6b80, fillHi = 0x558ba1, fillLo = 0x294c5c,
  },
  -- 悬停/高亮朱红暖金按钮
  amber = {
    border = 0x4a1a12, outer = 0xb8462c, outerHi = 0xf29472, outerLo = 0x7d2918,
    fill = 0xd95b3b, fillHi = 0xf28263, fillLo = 0xa33a22,
  },
  -- 瓯窑青瓷确认/购买主按钮
  emerald = {
    border = 0x132e29, outer = 0x286e60, outerHi = 0x6ac4b0, outerLo = 0x1a4d43,
    fill = 0x388f7d, fillHi = 0x54b5a0, fillLo = 0x266659,
  },
  badge = nil,
}
STYLES.badge = STYLES.parchment
STYLES.slate = STYLES.parchment
STYLES.muted = STYLES.slot
STYLES.bronze = STYLES.wood
STYLES.lantern = STYLES.amber

function UI.text(parent, value, size, x, y, color, anchor)
  local node = assert(Dora.Label("sarasa-mono-sc-regular", size))
  node.text, node.position, node.anchor = value, V(x, y), V(anchor or 0.5, 0.5)
  node.color3 = S.ink(color or UI.ink):toColor3()
  node.order = 2
  parent:addChild(node)
  return node
end

function UI.plate(node, x, y, w, h, styleName)
  local st = STYLES[styleName or "parchment"] or STYLES.parchment
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  w, h = math.floor(w + 0.5), math.floor(h + 0.5)

  S.pixel(node, x + 3, y - 3, w, h, 0x0e1a24, 90)
  S.pixel(node, x, y, w, h, st.border)
  S.pixel(node, x + 3, y + 3, w - 6, h - 6, st.outer)
  S.pixel(node, x + 3, y + h - 5, w - 6, 2, st.outerHi)
  S.pixel(node, x + 3, y + 3, 2, h - 6, st.outerHi)
  S.pixel(node, x + 3, y + 3, w - 6, 2, st.outerLo)
  S.pixel(node, x + w - 5, y + 3, 2, h - 6, st.outerLo)
  if w > 14 and h > 14 then
    S.pixel(node, x + 6, y + 6, w - 12, h - 12, st.fill)
    S.pixel(node, x + 6, y + h - 8, w - 12, 2, st.fillHi)
    S.pixel(node, x + 6, y + 6, w - 12, 2, st.fillLo)
  end
end

function UI.vbar(node, x, y, w, h, ratio, fillRgb, hiRgb)
  ratio = math.max(0, math.min(1, ratio or 0))
  S.pixel(node, x + 2, y - 2, w, h, 0x0e1a24, 90)
  S.pixel(node, x, y, w, h, 0x162630)
  S.pixel(node, x + 3, y + 3, w - 6, h - 6, 0x2d4e5e)
  S.pixel(node, x + 5, y + 5, w - 10, h - 10, 0x1b2d38)
  local fh = math.floor((h - 10) * ratio)
  if fh > 0 then
    S.pixel(node, x + 5, y + 5, w - 10, fh, fillRgb)
    S.pixel(node, x + 5, y + 5, 3, fh, hiRgb)
  end
end

function UI.drawSun(node, cx, cy)
  S.pixel(node, cx - 6, cy - 6, 12, 12, 0xe89b32)
  S.pixel(node, cx - 4, cy - 4, 8, 8, 0xffdf78)
  S.pixel(node, cx - 1, cy + 8, 3, 4, 0xe89b32)
  S.pixel(node, cx - 1, cy - 12, 3, 4, 0xe89b32)
  S.pixel(node, cx + 8, cy - 1, 4, 3, 0xe89b32)
  S.pixel(node, cx - 12, cy - 1, 4, 3, 0xe89b32)
end

function UI.drawStorm(node, cx, cy)
  S.pixel(node, cx - 10, cy - 2, 20, 9, 0x456070)
  S.pixel(node, cx - 6, cy + 5, 12, 6, 0x6b899c)
  S.pixel(node, cx - 1, cy - 10, 3, 7, 0xffd24c)
end

function UI.drawCoin(node, cx, cy)
  S.pixel(node, cx - 7, cy - 7, 14, 14, 0x8a5412)
  S.pixel(node, cx - 5, cy - 5, 10, 10, 0xf5c85c)
  S.pixel(node, cx - 2, cy - 2, 4, 4, 0x8a5412)
end

return UI
