-- 清晰精致的 24x24 像素风物品/工具/温州特产图标绘制器
local S = require("scenery")
local Items = require("data.items")

local IconDraw = {}

function IconDraw.draw(node, itemId, cx, cy, size)
  local def = Items.get(itemId)
  if not def then return end
  local s = (size or 24) / 24
  local p = function(x, y, w, h, rgb, a)
    S.pixel(node, cx + (x - 12) * s, cy + (y - 12) * s, w * s, h * s, rgb, a)
  end

  if itemId == "tool_hoe" then
    p(5, 4, 3, 15, 0x8f623e)
    p(5, 16, 13, 3, 0xbec7cf)
    p(15, 11, 3, 6, 0x9aa6b0)
  elseif itemId == "tool_can" then
    p(6, 5, 11, 10, 0x4f84b5)
    p(8, 15, 7, 2, 0x7cb3e0)
    p(17, 9, 4, 3, 0x6ba2d1)
    p(3, 8, 3, 6, 0x3b6791)
  elseif itemId == "tool_rake" then
    p(5, 4, 3, 14, 0xa87a45)
    p(4, 17, 15, 2, 0x6d7b85)
    p(5, 19, 2, 3, 0x93a3ad)
    p(10, 19, 2, 3, 0x93a3ad)
    p(15, 19, 2, 3, 0x93a3ad)
  elseif itemId == "tool_axe" then
    p(6, 4, 3, 16, 0x8a5c39)
    p(9, 13, 9, 7, 0xd4dde3)
    p(15, 12, 3, 8, 0x9aa8b3)
  elseif itemId == "tool_hammer" then
    p(10, 4, 3, 13, 0x8a5c39)
    p(5, 15, 13, 6, 0x697682)
    p(6, 19, 11, 2, 0xb8c5cf)
  elseif def.kind == "seed" then
    p(6, 4, 12, 15, 0xd9be93)
    p(7, 5, 10, 13, 0xf2dfc0)
    p(9, 8, 6, 6, def.color)
    p(11, 12, 3, 3, def.accent)
  elseif itemId == "crop_ougan" then
    p(6, 5, 12, 11, 0xf29524)
    p(7, 6, 10, 9, 0xffb33b)
    p(9, 12, 3, 2, 0xffe08a)
    p(11, 16, 5, 3, 0x4d9942)
  elseif itemId == "crop_tea" then
    p(6, 6, 5, 9, 0x4d9646)
    p(11, 8, 6, 10, 0x73bf5e)
    p(13, 14, 3, 3, 0xc9f29b)
  elseif itemId == "crop_indigo" then
    p(7, 5, 4, 12, 0x2f5a91)
    p(11, 7, 6, 11, 0x457ec2)
    p(9, 4, 6, 3, 0x3b7054)
  elseif itemId == "sea_clam" then
    p(5, 7, 14, 9, 0x9e8c73)
    p(7, 9, 10, 6, 0xe0d1b8)
    p(9, 11, 6, 2, 0xb5a288)
  elseif itemId == "sea_mudskipper" then
    p(4, 9, 14, 6, 0x567887)
    p(16, 7, 4, 10, 0x43606e)
    p(7, 14, 3, 3, 0x98c2cc)
    p(6, 11, 2, 2, 0x1a222b)
  elseif itemId == "sea_laver" then
    p(5, 5, 14, 14, 0x382847)
    p(7, 7, 10, 10, 0x523b66)
    p(9, 10, 6, 4, 0x7b5c96)
  elseif itemId == "sea_salt" then
    p(5, 6, 14, 7, 0xc7dce3)
    p(8, 12, 8, 6, 0xf0f8fa)
  elseif itemId == "mat_wood" then
    p(4, 7, 16, 9, 0x7d5333)
    p(5, 9, 14, 5, 0xa8744a)
    p(16, 8, 4, 7, 0xd4a97d)
  elseif itemId == "mat_bamboo" then
    p(7, 3, 4, 18, 0x4e9444)
    p(13, 5, 4, 16, 0x6cb85c)
    p(7, 10, 4, 2, 0xb5e88e)
    p(13, 13, 4, 2, 0xb5e88e)
  elseif itemId == "mat_stone" then
    p(4, 6, 16, 11, 0x5c6873)
    p(6, 9, 12, 8, 0x8997a3)
    p(8, 14, 6, 2, 0xb8c5cf)
  elseif itemId == "mat_clay" then
    p(5, 6, 14, 10, 0x967c65)
    p(7, 9, 10, 7, 0xc4aa91)
  elseif itemId == "mat_herb" then
    p(10, 4, 3, 15, 0x4d8c46)
    p(6, 9, 4, 5, 0x6fb35b)
    p(13, 11, 5, 5, 0xf2d974)
  elseif itemId == "mat_cloth" then
    p(5, 6, 14, 12, 0xd4cab8)
    p(7, 8, 10, 8, 0xf5efe2)
  elseif itemId == "prod_celadon" then
    p(7, 5, 10, 12, 0x5da699)
    p(6, 14, 12, 4, 0x9be0d4)
    p(9, 8, 3, 6, 0xd9fcf5)
  elseif itemId == "prod_indigo_cloth" then
    p(4, 5, 16, 14, 0x264b80)
    p(7, 8, 4, 4, 0xeef6fc)
    p(13, 11, 4, 4, 0xeef6fc)
    p(8, 13, 3, 3, 0x8cb8e8)
  elseif itemId == "prod_fishball" then
    p(4, 5, 16, 7, 0x3b4859)
    p(6, 10, 5, 5, 0xf5ead2)
    p(12, 10, 5, 5, 0xf5ead2)
    p(9, 13, 5, 5, 0xfff5e0)
  elseif itemId == "blk_stone_road" then
    p(3, 4, 18, 16, 0x58636e)
    p(4, 11, 8, 8, 0x8b98a3)
    p(13, 11, 7, 8, 0x7c8994)
    p(4, 5, 10, 5, 0x7f8d99)
    p(15, 5, 5, 5, 0x9aa8b3)
  elseif itemId == "blk_wood_bridge" then
    p(3, 5, 18, 14, 0x6e472a)
    p(4, 6, 4, 12, 0xa8764c)
    p(10, 6, 4, 12, 0xb88458)
    p(16, 6, 4, 12, 0x9c6c43)
  elseif itemId == "blk_fence" then
    p(5, 4, 4, 16, 0x9c6d42)
    p(15, 4, 4, 16, 0x9c6d42)
    p(3, 8, 18, 3, 0xc99863)
    p(3, 14, 18, 3, 0xc99863)
  elseif itemId == "blk_wave_wall" then
    p(3, 4, 18, 15, 0x45535e)
    p(4, 12, 16, 6, 0x7a8d9c)
    p(6, 16, 12, 3, 0xb0c2cf)
  elseif itemId == "blk_lantern" then
    p(10, 3, 4, 7, 0x6e4a2e)
    p(6, 9, 12, 11, 0xd94e34)
    p(8, 11, 8, 7, 0xffc864)
    p(8, 20, 8, 2, 0x4a3121)
  elseif itemId == "ws_ou_kiln" then
    p(4, 4, 16, 14, 0x7d5342)
    p(6, 16, 12, 5, 0x9e6f5b)
    p(9, 5, 6, 6, 0xff9b42)
    p(10, 17, 4, 3, 0x6fb3a6)
  elseif itemId == "ws_dye_vat" then
    p(5, 4, 14, 13, 0x735238)
    p(6, 13, 12, 5, 0x2d5fa3)
    p(8, 15, 8, 2, 0x8cc2f5)
  elseif itemId == "ws_fishball_pot" then
    p(4, 4, 16, 11, 0x47414a)
    p(6, 13, 12, 5, 0xf2dfc0)
    p(8, 14, 3, 3, 0xfff8e8)
    p(13, 14, 3, 3, 0xfff8e8)
  else
    p(5, 5, 14, 14, def.color or 0xaaaaaa)
    p(8, 8, 8, 8, def.accent or 0xffffff)
  end
end

return IconDraw
