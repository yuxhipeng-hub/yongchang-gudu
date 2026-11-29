-- 《永昌古渡》祖宅合院完整功能区 + 精准空气墙配置
-- 空间布局 (tx=29..57, ty=1..13 -> gx=30..58, gy=52..64)：
--   1. 中轴后移五开间祖宅正屋 (gx=39..49, gy=60..61；门洞 gx=44, gy=60 畅通；屋后 gy=62 可绕行)
--   2. 西厢手作工坊区 (作坊 gx=31..36, gy=60..61 + 蓝夹缬染缸 32,57 + 温州瓯窑炉 35,57 + 青石古井 37,55)
--   3. 东厢仓储功能区 (双开间侧仓 gx=52..56, gy=60..61；门洞 gx=54, gy=60 畅通 + 院内仓箱 51,59)
--   4. 东南百年古榕树区 (仅树干/树池核心 gx=52..54, gy=55..56 碰撞，树后 gy=57..58 两格宽畅通并触发树冠透视！)
--   5. 院口功能设施 (左告示牌 41,54 / 右出货樟木箱 46,54)

local function buildBlocked()
  local b = {}
  local function block(gx, gy)
    b[gy * 100 + gx] = true
  end
  local function blockRect(gx1, gy1, gx2, gy2)
    for gy = gy1, gy2 do
      for gx = gx1, gx2 do
        block(gx, gy)
      end
    end
  end

  -- 1. 外围高地悬崖与北/西/东/南四面围墙碰撞（严格对齐 V8 围墙与 V4 贯通北部高地岩壁）
  blockRect(26, 56, 26, 65) -- 西北外伸高地西侧悬崖边缘
  blockRect(27, 55, 28, 57) -- 西南内凹崖壁与崖脚
  blockRect(27, 63, 28, 65) -- 西北最北缘
  blockRect(29, 50, 29, 57) -- 西南段主崖壁
  blockRect(29, 63, 29, 65) -- 西北墙外角
  blockRect(30, 50, 30, 65) -- 西围墙 (tx=29) + 西南转角崖壁
  blockRect(58, 50, 59, 65) -- 东围墙 (tx=57) + 东侧贯通悬崖
  blockRect(30, 63, 58, 65) -- 北围墙 (ty=1..2 -> gy=63..64) 与最北竹林边界
  blockRect(31, 50, 42, 52) -- 南围墙左段 + 南崖壁 (留出正中石阶 gx=43..45 畅通！)
  blockRect(46, 50, 57, 52) -- 南围墙右段 + 南崖壁

  -- 2. 五开间祖宅正屋（已向北后移 1.5 格：仅实体墙基 gx=39..49, gy=60..61 碰撞；门洞 (44,60) 留空进屋；屋后 gy=62 可绕行！）
  blockRect(39, 60, 49, 61)
  b[60 * 100 + 44] = nil -- 正屋大门门槛可走入触发进屋

  -- 3. 西厢三开间手作工坊（与主屋齐平后收：仅实体柱墙 gx=31..36, gy=60..61 碰撞；与主屋留 gx=37..38 两格通道；屋后 gy=62 可绕行！）
  blockRect(31, 60, 36, 61)

  -- 4. 东厢双开间侧仓（与西厢对称：仅实体墙基 gx=52..56, gy=60..61 碰撞；门洞 (54,60) 留空进仓；与主屋留 gx=50..51 两格通道！）
  blockRect(52, 60, 56, 61)
  b[60 * 100 + 54] = nil -- 侧仓双开门门槛可走入触发进仓

  -- 5. 东南百年古榕树（严格收紧空气墙：仅树池与粗树干 gx=52..54, gy=54..55 阻挡；树后 gy=56..58 三格宽畅通并触发树冠半透明透视！）
  blockRect(52, 54, 54, 55)

  return b
end

return {
  enabled = true,
  r6LeftCourtyard = true,
  r5SoloHouse = true,
  hideCourtyardNpcs = true,
  spawn = { 44, 54 },
  houseDoor = { gx = 44, gy = 60, entryGx = 44, entryGy = 59 },
  barnDoor  = { gx = 54, gy = 60, entryGx = 54, entryGy = 59 },
  clearZone = { gx1 = 19, gy1 = 50, gx2 = 59, gy2 = 65 },
  -- 上层高地院面高程（贯通至最北边界 gy=65，高差 z=12）
  elevationZones = {
    { gx1 = 30, gy1 = 53, gx2 = 57, gy2 = 65, z = 12 },
    { gx1 = 26, gy1 = 58, gx2 = 29, gy2 = 65, z = 12 },
  },
  -- 主石阶连续坡度 (tx=42..44, ty=13..15 -> gx=43..45, gy=50..52)
  stairZones = {
    { gx1 = 43, gy1 = 50, gx2 = 45, gy2 = 52, dir = "north_up", zLow = 0, zHigh = 12 },
  },
  -- 祖宅合院完整功能设施（全部支持按 E 交互：烧瓷/蓝染/打水/存仓/出货/查告示）
  courtyardProps = {
    { id = "dye_vat",      gx = 32, gy = 57, fixed = true }, -- 西厢蓝夹缬染缸
    { id = "ou_kiln",      gx = 35, gy = 57, fixed = true }, -- 西厢温州瓯窑炉
    { id = "well",         gx = 37, gy = 55, fixed = true }, -- 西院青石古水井
    { id = "storage_box",  gx = 50, gy = 60, fixed = true }, -- 东厢侧仓旁樟木储物箱（完整露于屋侧）
    { id = "shipping_bin", gx = 46, gy = 54, fixed = true }, -- 院口右侧出货樟木箱
    { id = "notice_board", gx = 41, gy = 54, fixed = true }, -- 院口左侧告示牌
  },
  houseInterior = { w = 12, h = 12, spawnGx = 6, spawnGy = 3, exitGx = 6, exitGy = 2, exitGx2 = 7, bedGx = 4, bedGy = 8 },
  barnInterior  = { w = 12, h = 12, spawnGx = 6, spawnGy = 3, exitGx = 6, exitGy = 2, exitGx2 = 7 },
  blocked = buildBlocked(),
}
