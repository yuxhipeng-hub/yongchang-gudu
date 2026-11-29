-- 星露谷比例自定义温州像素人物渲染器（支持捏脸换装、4方向行走与工具挥动）
local S = require("scenery")

local Avatar = {}

Avatar.PRESETS = {
  names = { "阿渡", "瓯生", "雁舟", "清溪", "楠风", "潮音", "白苇", "灵昆" },
  hairStyles = {
    { id = 1, label = "短碎发" },
    { id = 2, label = "束马尾" },
    { id = 3, label = "温州渔笠" },
    { id = 4, label = "双丸子" },
    { id = 5, label = "古风发髻" },
  },
  hairColors = {
    { label = "墨黑", rgb = 0x26262e },
    { label = "栗褐", rgb = 0x5c3c28 },
    { label = "茶金", rgb = 0x9c7240 },
    { label = "黛青", rgb = 0x2c4a5e },
    { label = "银霜", rgb = 0xbfc7cf },
    { label = "赭红", rgb = 0x87342c },
  },
  skinColors = {
    { label = "瓷白", rgb = 0xf7dfc8 },
    { label = "暖杏", rgb = 0xf0c9a2 },
    { label = "小麦", rgb = 0xd9a87c },
    { label = "渔铜", rgb = 0xb8845c },
  },
  shirtColors = {
    { label = "蓝夹缬靛", rgb = 0x2f5a91, trim = 0xdbe9f7 },
    { label = "瓯窑青瓷", rgb = 0x4f9185, trim = 0xd1f0e8 },
    { label = "楠溪竹青", rgb = 0x4f7d4b, trim = 0xd2ebbf },
    { label = "古港赭红", rgb = 0xa84339, trim = 0xf5d6a8 },
    { label = "粗布麻白", rgb = 0xd4c7b0, trim = 0x6e543e },
    { label = "玄墨长衫", rgb = 0x353c47, trim = 0xd9b06a },
  },
  pantsColors = {
    { label = "靛青裤", rgb = 0x2c3b4f },
    { label = "茶褐裤", rgb = 0x594230 },
    { label = "青灰裤", rgb = 0x4a545e },
    { label = "深墨裤", rgb = 0x252830 },
  },
  starterKits = {
    {
      id = "farmer", label = "瓯柑农家包",
      desc = "开局多带 瓯柑苗×6、永嘉茶苗×4、靛蓝草籽×4",
      items = { { "seed_ougan", 6 }, { "seed_tea", 4 }, { "seed_indigo", 4 } },
    },
    {
      id = "builder", label = "匠作营建包",
      desc = "开局多带 温州青石×14、原木×14、青石板×8、防浪石堤×2",
      items = { { "mat_stone", 14 }, { "mat_wood", 14 }, { "blk_stone_road", 8 }, { "blk_wave_wall", 2 } },
    },
    {
      id = "fisher", label = "洞头赶海包",
      desc = "开局多带 粗海盐×6、木栈桥×6、防风竹灯笼×2、铜钱+80",
      items = { { "sea_salt", 6 }, { "blk_wood_bridge", 6 }, { "blk_lantern", 2 } },
      bonusMoney = 80,
    },
  },
}

function Avatar.defaultAppearance()
  return {
    name = "阿渡",
    hairStyle = 1,
    hairColor = 1,
    skinColor = 2,
    shirtColor = 1,
    pantsColor = 1,
    starterKit = 1,
  }
end

local function darken(rgb, factor)
  local r = math.floor(math.floor(rgb / 0x10000) % 256 * factor)
  local g = math.floor(math.floor(rgb / 0x100) % 256 * factor)
  local b = math.floor((rgb % 256) * factor)
  return r * 0x10000 + g * 0x100 + b
end

-- 在 DrawNode 上按脚底 (0, 0) 绘制星露谷比例人物（总高约 42px，适合 36px 网格）
function Avatar.draw(node, ox, oy, app, dir, walkPhase, swingProgress, scale, heldTool)
  local s = scale or 1
  local px = function(x, y, w, h, rgb, alpha)
    S.pixel(node, ox + x * s, oy + y * s, w * s, h * s, rgb, alpha)
  end

  local skin = (Avatar.PRESETS.skinColors[app.skinColor] or Avatar.PRESETS.skinColors[2]).rgb
  local skinShade = darken(skin, 0.86)
  local hair = (Avatar.PRESETS.hairColors[app.hairColor] or Avatar.PRESETS.hairColors[1]).rgb
  local hairShade = darken(hair, 0.76)
  local shirtDef = Avatar.PRESETS.shirtColors[app.shirtColor] or Avatar.PRESETS.shirtColors[1]
  local shirt, trim = shirtDef.rgb, shirtDef.trim
  local shirtShade = darken(shirt, 0.78)
  local pants = (Avatar.PRESETS.pantsColors[app.pantsColor] or Avatar.PRESETS.pantsColors[1]).rgb
  local outline = 0x1c1a24
  local shoe = 0x3b2a22

  local stride = math.sin((walkPhase or 0) * 10)
  local bob = math.abs(stride) * 1.4
  local swing = swingProgress and swingProgress > 0 and math.sin(swingProgress * math.pi) or 0
  dir = dir or "down"

  -- 脚底椭圆投影
  px(-8, -2, 16, 4, 0x0c1620, 105)
  px(-6, -3, 12, 6, 0x0c1620, 70)

  -- 双腿与布鞋
  local leftLegY = math.max(0, stride * 2.5)
  local rightLegY = math.max(0, -stride * 2.5)
  if dir == "left" or dir == "right" then
    local f = dir == "right" and 1 or -1
    local sx1 = math.floor(stride * 3)
    local sx2 = -sx1
    px(-3 + sx2, 2, 5, 8, darken(pants, 0.82))
    px(-3 + sx2, 0, 6, 3, shoe)
    px(-2 + sx1, 2, 5, 8, pants)
    px(-2 + sx1 + (f > 0 and 0 or -1), 0, 6, 3, shoe)
  else
    px(-5, 2 + leftLegY, 4, 8, pants)
    px(-5, leftLegY, 4, 3, shoe)
    px(1, 2 + rightLegY, 4, 8, pants)
    px(1, rightLegY, 4, 3, shoe)
  end

  local by = math.floor(10 + bob)

  -- 躯干（温州交领短褂 / 蓝夹缬纹饰）
  px(-7, by - 1, 14, 14, outline)
  px(-6, by, 12, 12, shirt)
  px(-6, by, 12, 2, shirtShade) -- 下摆阴影
  px(-6, by + 3, 12, 2, trim, 180) -- 腰带/温州花边
  if dir == "down" then
    -- 交领斜襟细节
    px(-2, by + 8, 4, 4, trim)
    px(-1, by + 6, 2, 5, shirtShade)
  elseif dir == "up" then
    px(-4, by + 9, 8, 2, trim, 160)
  end

  -- 手臂
  local armSwing = math.floor(stride * 2.2)
  if dir == "down" or dir == "up" then
    px(-9, by + 2 - armSwing, 3, 9, shirtShade)
    px(-9, by + 1 - armSwing, 3, 2, skin)
    px(6, by + 2 + armSwing + math.floor(swing * 5), 3, 9, shirtShade)
    px(6, by + 1 + armSwing + math.floor(swing * 5), 3, 2, skin)
  else
    local f = dir == "right" and 1 or -1
    px(f * 2 - 2, by + 2 + math.floor(swing * 4), 4, 9, shirtShade)
    px(f * 2 - 2, by + 1 + math.floor(swing * 4), 4, 2, skin)
  end

  -- 头部（饱满星露谷比例，高 13px，宽 14px）
  local hy = by + 12
  px(-8, hy, 16, 14, outline)
  px(-7, hy + 1, 14, 12, skin)
  px(-7, hy + 1, 14, 2, skinShade)

  -- 五官
  if dir == "down" then
    px(-4, hy + 5, 2, 3, 0x1d1a26)
    px(2, hy + 5, 2, 3, 0x1d1a26)
    px(-4, hy + 7, 1, 1, 0xffffff, 210)
    px(2, hy + 7, 1, 1, 0xffffff, 210)
    px(-6, hy + 4, 2, 1, 0xe88a82, 140) -- 腮红
    px(4, hy + 4, 2, 1, 0xe88a82, 140)
  elseif dir == "left" then
    px(-5, hy + 5, 2, 3, 0x1d1a26)
    px(-5, hy + 7, 1, 1, 0xffffff, 210)
    px(-6, hy + 4, 2, 1, 0xe88a82, 130)
  elseif dir == "right" then
    px(3, hy + 5, 2, 3, 0x1d1a26)
    px(4, hy + 7, 1, 1, 0xffffff, 210)
    px(4, hy + 4, 2, 1, 0xe88a82, 130)
  end

  -- 发型 / 温州渔笠（5款自定义）
  local style = app.hairStyle or 1
  if style == 3 then
    -- 温州渔家竹编斗笠（超高辨识度）
    px(-7, hy + 9, 14, 4, hair)
    px(-12, hy + 11, 24, 3, 0x8f6b3e)
    px(-10, hy + 13, 20, 3, 0xc79c5c)
    px(-7, hy + 16, 14, 2, 0xdeb878)
    px(-3, hy + 18, 6, 2, 0xc79c5c)
    px(-11, hy + 11, 22, 1, 0x5c3f21) -- 帽檐阴影
  else
    -- 基础头顶发量
    px(-8, hy + 9, 16, 6, hair)
    px(-7, hy + 14, 14, 2, hair)
    px(-6, hy + 12, 5, 2, darken(hair, 1.18), 90)
    if dir == "up" then
      px(-7, hy + 2, 14, 10, hair)
      px(-7, hy + 2, 14, 2, hairShade)
    elseif dir == "down" then
      -- 刘海
      px(-7, hy + 7, 3, 4, hair)
      px(4, hy + 7, 3, 4, hair)
      px(-2, hy + 9, 4, 2, hair)
    else
      local backX = dir == "right" and -8 or 2
      px(backX, hy + 3, 6, 9, hair)
    end

    if style == 2 then
      -- 束马尾
      if dir == "up" then
        px(-3, hy - 3, 6, 8, hairShade)
        px(-2, hy + 4, 4, 2, 0xd9573b) -- 红发带
      elseif dir == "left" then
        px(6, hy + 4, 5, 8, hairShade)
        px(5, hy + 9, 2, 3, 0xd9573b)
      elseif dir == "right" then
        px(-11, hy + 4, 5, 8, hairShade)
        px(-7, hy + 9, 2, 3, 0xd9573b)
      else
        px(6, hy + 3, 3, 7, hairShade)
      end
    elseif style == 4 then
      -- 双丸子头
      px(-11, hy + 11, 5, 5, hair)
      px(6, hy + 11, 5, 5, hair)
      px(-10, hy + 11, 3, 1, 0xe3b87e)
      px(7, hy + 11, 3, 1, 0xe3b87e)
    elseif style == 5 then
      -- 浙南书生发髻
      px(-4, hy + 15, 8, 4, hair)
      px(-6, hy + 16, 12, 1, 0xe3b87e) -- 木簪
    end
  end

  -- 挥动工具可视化反馈
  if heldTool and swing > 0.05 then
    local tx = dir == "left" and -12 or (dir == "right" and 10 or 7)
    local ty = by + 6 + math.floor(swing * 8)
    px(tx, ty - 4, 2, 11, 0x8f623e)
    px(tx - 2, ty + 5, 6, 3, heldTool == "can" and 0x62a4d4 or 0xd4dde3)
  end
end

return Avatar
