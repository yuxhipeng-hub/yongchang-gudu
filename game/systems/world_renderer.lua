-- 温州特色网格世界渲染器（青瓦白墙马头墙祖宅 + 温州大榕树/瓯柑树/楠溪毛竹/白苇 + 工坊与绿红建造虚影）
local S = require("scenery")
local Items = require("data.items")
local SwData = require("data.sw_world_data")
local Exterior = require("data.exterior_scenery")
local World = require("systems.grid_world")
local Avatar = require("systems.avatar")

local Renderer = {}

-- 绘制底层方块网格地表（已由 sprite_layer 绘制真像素 PNG 的草地/水/耕地/石路，此处仅补绘沙地/山崖/白苇/作物/舴艋舟）
function Renderer.drawGround(node, z, now, coastProtection)
  local T = World.TILE
  for gy = 1, z.h do
    for gx = 1, z.w do
      local c = z.grid[gy][gx]
      local x, y = (gx - 1) * T, (gy - 1) * T

      if coastProtection and c.protectedLowland then
        local protected = coastProtection[c.protectedLowland]
        S.pixel(node, x, y, T, T, protected and 0x3cb5a5 or 0xd27952, 44)
      end

      -- 东南待修海堤专用修堤格清晰提示框（未修补时显示琥珀色虚框）
      if z.id == "beach" and c.seawallSlot and not c.obj then
        S.pixel(node, x + 2, y + 2, T - 4, T - 4, 0xf28b3c, 55)
        S.pixel(node, x + 2, y + 2, T - 4, 2, 0xffb35c, 190)
        S.pixel(node, x + 2, y + T - 4, T - 4, 2, 0xffb35c, 190)
        S.pixel(node, x + 2, y + 2, 2, T - 4, 0xffb35c, 190)
        S.pixel(node, x + T - 4, y + 2, 2, T - 4, 0xffb35c, 190)
      end

      -- 岸边白苇（home 区已换用样板图原装芦苇 PNG）
      if c.reed and z.id ~= "home" then
        local sway = math.floor(math.sin(now * 2.8 + gx) * 3)
        for k = 0, 2 do
          local rx = x + 6 + k * 9
          S.pixel(node, rx, y + 4, 2, 16, 0x5e7d52)
          S.pixel(node, rx - 1 + sway, y + 18, 4, 8, 0xf0eadc)
          S.pixel(node, rx + sway, y + 24, 2, 4, 0xffffff)
        end
      end

      -- 绘制农田作物（home 区已由 SpriteLayer 使用 PyDew 4 阶段真像素 PNG 渲染！）
      if c.crop and z.id ~= "home" then
        local def = Items.CROPS[c.crop.id]
        if def then
          local ratio = math.min(1, c.crop.age / def.days)
          if ratio < 0.4 then
            S.pixel(node, x + 14, y + 12, 3, 7, 0x6ec259)
            S.pixel(node, x + 18, y + 14, 4, 5, 0x8ce072)
          elseif ratio < 1 then
            S.pixel(node, x + 9, y + 10, 18, 14, def.leafColor)
            S.pixel(node, x + 12, y + 16, 12, 10, 0x68b559)
          else
            -- 成熟结果态（温州瓯柑金黄饱满、早茶嫩芽发亮、靛蓝草开蓝花）
            S.pixel(node, x + 6, y + 8, 24, 18, def.leafColor)
            S.pixel(node, x + 9, y + 14, 18, 14, def.leafColor)
            S.pixel(node, x + 9, y + 15, 6, 6, def.fruitColor)
            S.pixel(node, x + 20, y + 18, 6, 6, def.fruitColor)
            S.pixel(node, x + 15, y + 10, 5, 5, def.fruitColor)
            -- 成熟闪光小提示
            if math.sin(now * 5 + gx) > 0.2 then
              S.pixel(node, x + 16, y + 29, 4, 4, 0xfff5a8)
            end
          end
        end
      end
    end
  end

  -- 遮棚侧院作坊顶棚与预留工位清晰占位（r4 扩院已换独立三开间作坊建筑，跳过旧灰盒框与预留蓝框！）
  local Dora = require("Dora")
  local hasR4 = Dora.Content:exist("assets/sw/buildings_r4/r4_workshop_roof.png")
  if z.id == "home" and SwData.craftShedRect and not hasR4 and not Dora.Content:exist("assets/sw/buildings/workshop_shed_roof.png") then
    local r = SwData.craftShedRect
    local sx, sy = (r.gx1 - 1) * T, (r.gy1 - 1) * T
    local sw, sh = (r.gx2 - r.gx1 + 1) * T, (r.gy2 - r.gy1 + 1) * T
    -- 柔和遮棚阴影底 + 青黛檐框 + 四角木柱
    S.pixel(node, sx, sy, sw, sh, 0x263845, 36)
    S.pixel(node, sx, sy + sh - 4, sw, 4, 0x3b4f60, 210)
    S.pixel(node, sx, sy, sw, 3, 0x5c432c, 195)
    S.pixel(node, sx, sy, 3, sh, 0x5c432c, 195)
    S.pixel(node, sx + sw - 3, sy, 3, sh, 0x5c432c, 195)
    for _, px in ipairs({ sx + 2, sx + math.floor(sw * 0.5) - 3, sx + sw - 8 }) do
      S.pixel(node, px, sy + 2, 6, 8, 0x6b4628, 225)
      S.pixel(node, px, sy + sh - 10, 6, 8, 0x6b4628, 225)
    end
  end
  if z.id == "home" and SwData.craftSlots and not hasR4 then
    for _, sl in ipairs(SwData.craftSlots) do
      local c = z.grid[sl.gy] and z.grid[sl.gy][sl.gx]
      if c and not c.obj then
        local x, y = (sl.gx - 1) * T, (sl.gy - 1) * T
        S.pixel(node, x + 3, y + 3, T - 6, T - 6, 0x52b8d4, 52)
        S.pixel(node, x + 3, y + 3, T - 6, 2, 0x9ce8f5, 200)
        S.pixel(node, x + 3, y + T - 5, T - 6, 2, 0x9ce8f5, 200)
        S.pixel(node, x + 3, y + 3, 2, T - 6, 0x9ce8f5, 200)
        S.pixel(node, x + T - 5, y + 3, 2, T - 6, 0x9ce8f5, 200)
      end
    end
  end

  -- home 区已改用样板图原装木头码头与乌篷舴艋舟 PNG，此处不再画旧矩形船
  if false then
    local bx, by = 18.5 * T, 2.3 * T + math.sin(now * 2.2) * 3
    S.pixel(node, bx - 44, by - 8, 88, 16, 0x5c3c24)
    S.pixel(node, bx - 38, by - 4, 76, 10, 0x8c5e3a)
    -- 标志性乌黑竹编船篷
    S.pixel(node, bx - 18, by + 2, 36, 16, 0x222933)
    S.pixel(node, bx - 14, by + 16, 28, 5, 0x374252)
    -- 船头红灯笼
    S.pixel(node, bx + 32, by + 4, 8, 10, 0xd94e34)
    S.pixel(node, bx + 34, by + 6, 4, 6, 0xffd36e)
  end
end

-- 绘制温州特色青瓦白墙马头墙祖宅（占 gx=18..24, gy=25..29）
function Renderer.drawWenzhouHouse(node, z, now)
  if z.id ~= "home" or not z.house then return end
  local T = World.TILE
  local h = z.house
  local x = (h.gx - 1) * T
  local y = (h.gy - 1) * T
  local w = h.w * T
  local wallH = 112

  -- 屋基投影与青石台阶
  S.pixel(node, x - 6, y - 6, w + 12, 18, 0x101c24, 95)
  S.pixel(node, x, y, w, 14, 0x6b7882)
  S.pixel(node, x + 3 * T - 6, y - 8, T + 12, 12, 0x8a99a6)

  -- 浙南白粉墙体（温州民居核心特征）
  S.pixel(node, x + 6, y + 12, w - 12, wallH, 0xebe6db)
  S.pixel(node, x + 6, y + 12, w - 12, 14, 0xc9c2b4) -- 墙脚青灰防潮裙
  S.pixel(node, x + 6, y + 12, 6, wallH, 0xd6cfc0)

  -- 左右阶梯式马头墙山墙（高辨识度浙南温州古民居！）
  local drawMatou = function(mx)
    S.pixel(node, mx, y + 12, 14, wallH + 22, 0xf2ede2)
    S.pixel(node, mx - 2, y + wallH + 34, 18, 7, 0x2b3642) -- 最高翘檐青瓦
    S.pixel(node, mx - 8, y + 12, 10, wallH + 8, 0xe8e2d5)
    S.pixel(node, mx - 10, y + wallH + 20, 14, 6, 0x2b3642)
  end
  drawMatou(x + 2)
  S.pixel(node, x + w - 16, y + 12, 14, wallH + 22, 0xf2ede2)
  S.pixel(node, x + w - 18, y + wallH + 34, 18, 7, 0x2b3642)
  S.pixel(node, x + w - 4, y + 12, 10, wallH + 8, 0xe8e2d5)
  S.pixel(node, x + w - 6, y + wallH + 20, 14, 6, 0x2b3642)

  -- 青黛小瓦人字坡屋顶
  local roofY = y + wallH - 18
  S.pixel(node, x - 4, roofY, w + 8, 62, 0x273340)
  S.pixel(node, x + 4, roofY + 12, w - 8, 48, 0x334354)
  -- 纵排瓦垄质感
  for i = 0, math.floor(w / 14) - 1 do
    S.pixel(node, x + 8 + i * 14, roofY + 4, 3, 54, 0x1e2833)
    S.pixel(node, x + 11 + i * 14, roofY + 6, 2, 50, 0x45586b, 140)
  end
  -- 屋脊
  S.pixel(node, x + 6, roofY + 56, w - 12, 8, 0x1c2530)
  S.pixel(node, x + 10, roofY + 62, w - 20, 3, 0x778999)

  -- 深褐木门（可进出睡觉存档）+ 金边牌匾
  local doorX = x + 3 * T - 2
  S.pixel(node, doorX - 4, y + 12, 40, 56, 0x4a2e1d)
  S.pixel(node, doorX, y + 12, 32, 52, 0x6b432b)
  S.pixel(node, doorX + 15, y + 12, 2, 52, 0x3d2415)
  S.pixel(node, doorX + 11, y + 36, 3, 3, 0xe3b87e) -- 铜门环
  S.pixel(node, doorX + 18, y + 36, 3, 3, 0xe3b87e)
  -- 匾额“白苇居”
  S.pixel(node, doorX - 10, y + 72, 52, 16, 0x2c221e)
  S.pixel(node, doorX - 8, y + 74, 48, 12, 0x523728)
  S.pixel(node, doorX - 4, y + 78, 40, 4, 0xe3b87e)

  -- 左右温州传统雕花木格窗（透出室内暖灯）
  for _, wx in ipairs({ x + 32, x + w - 76 }) do
    S.pixel(node, wx - 2, y + 36, 46, 34, 0x4a2e1d)
    S.pixel(node, wx + 2, y + 40, 38, 26, 0xf2c572)
    S.pixel(node, wx + 19, y + 40, 3, 26, 0x5c3823)
    S.pixel(node, wx + 2, y + 51, 38, 3, 0x5c3823)
  end

  -- 门前一对温州暖红防风竹灯笼（微微呼吸发光）
  local pulse = math.floor(30 * math.sin(now * 3))
  for _, lx in ipairs({ doorX - 24, doorX + 44 }) do
    S.pixel(node, lx - 10, y + 46, 32, 32, 0xffbe55, 45 + math.max(0, pulse))
    S.pixel(node, lx, y + 54, 12, 16, 0xd94832)
    S.pixel(node, lx + 3, y + 57, 6, 10, 0xffd978)
    S.pixel(node, lx + 2, y + 70, 8, 2, 0x3b2619)
  end
end

-- 绘制单个网格物件（按 Y 排序后依次调用，实现真实 2.5D 遮挡！）
function Renderer.drawObject(node, obj, gx, gy, now, playerX, playerY)
  local T = World.TILE
  local cx, cy = World.tileCenter(gx, gy)
  local x, y = (gx - 1) * T, (gy - 1) * T
  local id = obj.id

  if id == "harbor_market_stall" then
    S.pixel(node, cx - 15, cy - 7, 30, 9, 0x263744, 90)
    S.pixel(node, cx - 13, cy - 4, 3, 29, 0x523d35)
    S.pixel(node, cx + 10, cy - 4, 3, 29, 0x523d35)
    S.pixel(node, cx - 14, cy, 28, 7, 0x775438)
    S.pixel(node, cx - 14, cy + 6, 28, 3, 0xbd9059)
    for i = 0, 3 do
      S.pixel(node, cx - 16 + i * 8, cy + 20, 8, 7, i % 2 == 0 and 0xab7953 or 0xd0b088)
    end
    S.pixel(node, cx - 16, cy + 19, 32, 2, 0x755847)
    for i = 0, 2 do
      S.pixel(node, cx - 9 + i * 7, cy + 9, 5, 4, i % 2 == 0 and 0xb8864f or 0x638d8b)
    end
  elseif id == "tree_banyan" then
    -- 温州市树 · 百年大榕树（宽伞冠 + 垂落气生须根 + 人物在树后半透明）
    local behind = playerY > cy + 8 and playerY < cy + 88 and math.abs(playerX - cx) < 52
    local alpha = behind and 145 or 255
    S.pixel(node, cx - 34, cy - 12, 68, 20, 0x0c1a14, 90) -- 大树荫
    -- 苍劲粗树干与板根
    S.pixel(node, cx - 12, cy - 4, 24, 42, 0x594230)
    S.pixel(node, cx - 18, cy - 6, 10, 12, 0x4a3626)
    S.pixel(node, cx + 8, cy - 6, 10, 12, 0x4a3626)
    -- 标志性垂落气生须根（随微风晃）
    local sway = math.floor(math.sin(now * 1.8 + gx) * 2)
    for _, rx in ipairs({ -28, -20, 18, 26 }) do
      S.pixel(node, cx + rx + sway, cy + 8, 2, 26, 0x6b5139, alpha)
    end
    -- 三层饱满浓绿榕树伞冠
    S.pixel(node, cx - 44, cy + 28, 88, 38, 0x265432, alpha)
    S.pixel(node, cx - 38, cy + 44, 76, 36, 0x336e3f, alpha)
    S.pixel(node, cx - 26, cy + 62, 52, 22, 0x498c50, alpha)
    S.pixel(node, cx - 18, cy + 70, 26, 10, 0x6cb368, alpha)
  elseif id == "tree_ougan" then
    -- 温州瓯柑果树（饱满圆冠 + 金黄瓯柑）
    S.pixel(node, cx - 18, cy - 8, 36, 12, 0x0c1a14, 80)
    S.pixel(node, cx - 5, cy - 2, 10, 22, 0x6b4a2f)
    S.pixel(node, cx - 22, cy + 16, 44, 30, 0x2c6634)
    S.pixel(node, cx - 18, cy + 28, 36, 22, 0x3e8242)
    S.pixel(node, cx - 12, cy + 40, 24, 12, 0x58a354)
    if obj.fruit then
      for _, f in ipairs({ { -12, 24 }, { 6, 22 }, { -4, 34 }, { 10, 34 }, { -10, 38 } }) do
        S.pixel(node, cx + f[1], cy + f[2], 6, 6, 0xf59d22)
        S.pixel(node, cx + f[1] + 1, cy + f[2] + 3, 2, 2, 0xffe082)
      end
    end
  elseif id == "bamboo" then
    -- 楠溪毛竹丛（挺拔分节翠竹）
    local sway = math.floor(math.sin(now * 2.5 + gx) * 2)
    S.pixel(node, cx - 14, cy - 6, 28, 10, 0x0d1c14, 75)
    for i, bx in ipairs({ -10, -2, 6 }) do
      local bh = 44 + (i % 2) * 10
      S.pixel(node, cx + bx, cy - 2, 4, bh, 0x4b8f43)
      for seg = 10, bh - 6, 12 do
        S.pixel(node, cx + bx - 1, cy + seg, 6, 2, 0x9ed97e)
      end
      S.pixel(node, cx + bx - 8 + sway, cy + bh - 8, 18, 10, 0x3c7d3c)
      S.pixel(node, cx + bx - 4 + sway, cy + bh, 12, 7, 0x66b359)
    end
  elseif id == "tree_pine" then
    S.pixel(node, cx - 16, cy - 6, 32, 10, 0x0c1a14, 80)
    S.pixel(node, cx - 5, cy - 2, 10, 20, 0x63422b)
    S.pixel(node, cx - 20, cy + 14, 40, 18, 0x264f3b)
    S.pixel(node, cx - 15, cy + 28, 30, 18, 0x33694d)
    S.pixel(node, cx - 9, cy + 42, 18, 14, 0x458561)
  elseif id == "rock_node" then
    S.pixel(node, x + 4, y + 4, 28, 20, 0x4d5963)
    S.pixel(node, x + 7, y + 10, 22, 16, 0x768591)
    S.pixel(node, x + 10, y + 20, 12, 4, 0xa8b7c2)
  elseif id == "clay_node" then
    S.pixel(node, x + 4, y + 4, 28, 18, 0x876c56)
    S.pixel(node, x + 8, y + 10, 20, 13, 0xb89a7f)
    S.pixel(node, x + 12, y + 16, 10, 4, 0xd9c2ab)
  elseif id == "herb_node" then
    S.pixel(node, x + 8, y + 6, 20, 14, 0x4f5c66)
    S.pixel(node, cx - 2, y + 14, 4, 14, 0x529947)
    S.pixel(node, cx - 6, y + 22, 12, 6, 0xf5dc78)
  elseif id == "clam_spot" or id == "mudskipper_spot" then
    local pop = math.floor(math.sin(now * 4 + gx) * 2)
    local col = id == "mudskipper_spot" and 0x5a8aa3 or 0xe8ddc8
    S.pixel(node, cx - 8, cy - 4, 16, 8, 0x9c8868)
    S.pixel(node, cx - 5, cy + 2 + pop, 4, 4, col)
    S.pixel(node, cx + 2, cy + 5 - pop, 5, 5, 0xffffff, 200)
  elseif id == "laver_rock" then
    S.pixel(node, x + 4, y + 4, 28, 22, 0x424a57)
    S.pixel(node, x + 8, y + 12, 20, 12, 0x452f59)
    S.pixel(node, x + 11, y + 16, 12, 5, 0x704e8c)
  elseif id == "salt_pile" then
    S.pixel(node, x + 5, y + 5, 26, 14, 0xc9dfe6)
    S.pixel(node, x + 10, y + 15, 16, 10, 0xf2fafc)
  elseif id == "driftwood" then
    S.pixel(node, x + 3, y + 10, 30, 10, 0x7a5438)
    S.pixel(node, x + 6, y + 13, 24, 5, 0xa87851)
  elseif id == "shipping_bin" or id == "storage_box" or id == "dock_crate" then
    -- 宋韵樟木出货箱 / 仓房樟木储物箱（带 1px 暗描边、铜角铁、箱盖高光与柔和接地影）
    local bodyCol = (id == "storage_box") and 0x8a5c34 or ((id == "dock_crate") and 0x7a6246 or 0x7c4c2a)
    local darkCol = (id == "storage_box") and 0x56381e or ((id == "dock_crate") and 0x4d3c2b or 0x4a2c17)
    local topCol  = (id == "storage_box") and 0xc49456 or ((id == "dock_crate") and 0xa88a64 or 0xb47c4a)
    S.pixel(node, x + 2, y - 1, 28, 5, 0x162936, 90)      -- 接地投影
    S.pixel(node, x + 3, y + 2, 26, 22, 0x1e2830)          -- 1px 暗像素外描边
    S.pixel(node, x + 4, y + 3, 24, 13, darkCol)           -- 箱体暗部
    S.pixel(node, x + 5, y + 4, 22, 11, bodyCol)           -- 箱体木纹面
    S.pixel(node, x + 4, y + 9, 24, 1, darkCol)            -- 横木条纹
    S.pixel(node, x + 4, y + 16, 24, 7, topCol)            -- 箱盖受光面
    S.pixel(node, x + 5, y + 21, 22, 1, 0xe8c78a, 175)     -- 箱盖顶沿高光
    S.pixel(node, x + 4, y + 15, 24, 1, 0x26201a)          -- 箱盖缝隙阴影
    S.pixel(node, x + 5, y + 4, 2, 18, 0x3b4852)           -- 左侧铁包边
    S.pixel(node, x + 25, y + 4, 2, 18, 0x3b4852)          -- 右侧铁包边
    S.pixel(node, cx - 3, y + 13, 6, 5, 0x382a1e)          -- 铜锁底框
    S.pixel(node, cx - 2, y + 14, 4, 3, 0xe8c068)          -- 铜锁扣
  elseif id == "notice_board" or id == "dock_sign" then
    -- 宋韵青瓦檐院口告示牌 / 渡口牌（带接地影、暗描边、青灰小檐与宣纸告示）
    S.pixel(node, x + 4, y - 1, 24, 4, 0x162936, 85)       -- 接地投影
    S.pixel(node, x + 7, y + 1, 5, 13, 0x2b2018)           -- 左木柱描边
    S.pixel(node, x + 8, y + 2, 3, 12, 0x6b472b)
    S.pixel(node, x + 20, y + 1, 5, 13, 0x2b2018)          -- 右木柱描边
    S.pixel(node, x + 21, y + 2, 3, 12, 0x6b472b)
    S.pixel(node, x + 3, y + 11, 26, 17, 0x1e2830)         -- 牌框暗描边
    S.pixel(node, x + 4, y + 12, 24, 15, 0x6e472b)         -- 木牌框
    S.pixel(node, x + 6, y + 14, 20, 11, (id == "dock_sign") and 0xd8eef2 or 0xf2e8cf)
    S.pixel(node, x + 8, y + 21, 14, 2, 0x524234)
    S.pixel(node, x + 8, y + 17, 11, 2, 0x7d6a58)
    -- 宋韵小青瓦顶檐
    S.pixel(node, x + 1, y + 26, 30, 5, 0x1e3248)
    S.pixel(node, x + 2, y + 27, 28, 3, 0x3d648a)
    S.pixel(node, x + 3, y + 29, 26, 1, 0x8ebed4)
  elseif id == "well" then
    -- 青石古水井
    S.pixel(node, x + 3, y + 4, 30, 22, 0x5b6773)
    S.pixel(node, x + 6, y + 12, 24, 14, 0x82919e)
    S.pixel(node, x + 9, y + 15, 18, 8, 0x2b6e8c)
    S.pixel(node, x + 5, y + 24, 4, 16, 0x6e472b)
    S.pixel(node, x + 27, y + 24, 4, 16, 0x6e472b)
    S.pixel(node, x + 2, y + 38, 32, 8, 0x2d3a47)
  elseif id == "fence" then
    S.pixel(node, x + 4, y + 2, 6, 26, 0x855a36)
    S.pixel(node, x + 26, y + 2, 6, 26, 0x855a36)
    S.pixel(node, x, y + 10, 36, 5, 0xb38050)
    S.pixel(node, x, y + 20, 36, 5, 0xc79460)
  elseif id == "wave_wall" then
    -- 温州防浪青石堤（厚重稳固）
    S.pixel(node, x, y, 36, 30, 0x3e4b57)
    S.pixel(node, x + 2, y + 8, 32, 22, 0x6a7c8c)
    S.pixel(node, x + 4, y + 24, 28, 6, 0x9eb2c2)
    S.pixel(node, x + 17, y + 8, 2, 16, 0x3e4b57)
  elseif id == "lantern" then
    -- 温州防风竹灯笼（带暖色光晕）
    local glow = 48 + math.floor(math.sin(now * 3.5 + gx) * 16)
    S.pixel(node, cx - 22, cy - 10, 44, 44, 0xffbe55, glow)
    S.pixel(node, cx - 3, y + 2, 6, 18, 0x5c3c24)
    S.pixel(node, cx - 9, y + 16, 18, 20, 0xd94b32)
    S.pixel(node, cx - 5, y + 20, 10, 12, 0xffd773)
    S.pixel(node, cx - 10, y + 36, 20, 4, 0x3b2619)
  elseif id == "ou_kiln" then
    -- 瓯窑柴烧炉
    S.pixel(node, x + 2, y + 2, 32, 30, 0x6e4738)
    S.pixel(node, x + 5, y + 18, 26, 18, 0x916350)
    S.pixel(node, cx - 6, y + 4, 12, 12, obj.output and 0xff9d3b or 0x291c18)
    S.pixel(node, cx - 4, y + 34, 8, 8, 0x6fb3a6)
    if obj.output and (obj.timer or 0) <= 0 then
      S.pixel(node, cx - 8, y + 44 + math.floor(math.sin(now * 5) * 2), 16, 14, 0xbef2e6)
    end
  elseif id == "dye_vat" then
    -- 蓝夹缬染缸
    S.pixel(node, x + 4, y + 2, 28, 24, 0x6e4e35)
    S.pixel(node, x + 6, y + 18, 24, 10, 0x26528c)
    S.pixel(node, x + 9, y + 21, 18, 4, 0x6faae8)
    if obj.output and (obj.timer or 0) <= 0 then
      S.pixel(node, cx - 8, y + 34 + math.floor(math.sin(now * 5) * 2), 16, 14, 0xdbeeff)
    end
  elseif id == "fishball_pot" then
    -- 温州鱼丸灶台
    S.pixel(node, x + 3, y + 2, 30, 22, 0x4b444f)
    S.pixel(node, x + 6, y + 16, 24, 10, 0xf2dfc0)
    S.pixel(node, x + 9, y + 18, 6, 6, 0xfff8e6)
    S.pixel(node, x + 19, y + 18, 6, 6, 0xfff8e6)
    if obj.output and (obj.timer or 0) <= 0 then
      S.pixel(node, cx - 8, y + 32 + math.floor(math.sin(now * 5) * 2), 16, 14, 0xffebb8)
    end
  end
end

-- 绘制传送发光路标 / 网格建造绿红虚影
function Renderer.drawOverlays(node, z, hoverGx, hoverGy, canPlace, selectedItem, playerGx, playerGy, now)
  local T = World.TILE
  -- 传送口呼吸光圈
  for _, p in ipairs(z.portals or {}) do
    local cx, cy = World.tileCenter(p.gx, p.gy)
    local pulse = 90 + math.floor(math.sin(now * 3.2) * 45)
    S.pixel(node, cx - 14, cy - 10, 28, 20, 0x7de0d4, pulse)
    S.pixel(node, cx - 8, cy - 6, 16, 12, 0xfff0b3, 180)
  end

  -- 鼠标网格悬停框 / 建造绿红预览虚影
  if hoverGx and hoverGy and hoverGx >= 1 and hoverGx <= z.w and hoverGy >= 1 and hoverGy <= z.h then
    local x, y = (hoverGx - 1) * T, (hoverGy - 1) * T
    local inRange = math.abs(hoverGx - playerGx) <= 3 and math.abs(hoverGy - playerGy) <= 3
    if selectedItem and selectedItem.placeable then
      local col = canPlace and 0x5be082 or 0xe8564a
      S.pixel(node, x + 2, y + 2, T - 4, T - 4, col, 105)
      S.pixel(node, x, y, T, 2, col, 230)
      S.pixel(node, x, y + T - 2, T, 2, col, 230)
      S.pixel(node, x, y, 2, T, col, 230)
      S.pixel(node, x + T - 2, y, 2, T, col, 230)
    elseif inRange then
      local col = 0xffd782
      S.pixel(node, x, y, T, 2, col, 185)
      S.pixel(node, x, y + T - 2, T, 2, col, 185)
      S.pixel(node, x, y, 2, T, col, 185)
      S.pixel(node, x + T - 2, y, 2, T, col, 185)
    end
  end
end

-- 按 Y 轴深度绘制全场景实体（物体 + NPC + 玩家 + 祖宅）
function Renderer.drawEntitiesSorted(node, z, player, now)
  local list = {}

  -- 1. 网格物件（已由 SpriteLayer 渲染真像素 PNG 的物件跳过，其余如出货箱/仓箱/鱼丸灶/防浪石堤/栅栏/灯笼由代码清晰绘制）
  local handledByPng = {
    tree_ougan = true, tree_banyan = true, tree_pine = true,
    sw_tree = true, sw_tree_sm = true,
    bamboo = true, rock_node = true, clay_node = true,
    well = true, lighthouse = true,
    ou_kiln = true, dye_vat = true,
  }
  for gy = 1, z.h do
    for gx = 1, z.w do
      local obj = z.grid[gy][gx].obj
      if obj and not handledByPng[obj.id] and not (Exterior.zones[z.id] and Exterior.objectArt[obj.id]) then
        local _, cy = World.tileCenter(gx, gy)
        list[#list + 1] = {
          y = cy,
          draw = function() Renderer.drawObject(node, obj, gx, gy, now, player.x, player.y) end,
        }
      end
    end
  end

  -- 2. 温州马头墙祖宅（已由 home.tmx 独立建筑瓦片渲染，不再用代码画旧矩形）
  if false then
    local hy = (z.house.gy - 1) * World.TILE + 6
    list[#list + 1] = {
      y = hy,
      draw = function() Renderer.drawWenzhouHouse(node, z, now) end,
    }
  end

  -- 3. 温州 NPC 头顶提示点（NPC 身体已由真手绘星露谷精灵绘制）
  for _, npc in ipairs(z.npcs or {}) do
    local nx, ny = World.tileCenter(npc.gx, npc.gy)
    list[#list + 1] = {
      y = ny - 2,
      draw = function()
        S.pixel(node, nx - 3, ny + 34 + math.floor(math.sin(now * 4) * 2), 6, 6, 0xffd778)
      end,
    }
  end

  table.sort(list, function(a, b) return a.y > b.y end)
  for _, item in ipairs(list) do
    item.draw()
  end
end

return Renderer
