-- 《永昌古渡》像素级随风摆动 + 四季更替植被系统（参考开源 2D 像素风吹网格权重架构）
-- 核心特性：
--   1. 基于 Dora.Grid 细分网格的根部锚定权重形变（树干/接缝零撕裂、树冠与垂枝自然随风呼吸摆动）
--   2. 0.5px 像素级量化位移 + Point 锐利采样，保持 16-bit 像素锐度不糊边
--   3. 实时联动天气风力（晴天微风 / 台风预警阵风 / 台风大风）
--   4. 完整四季架构（春/夏/秋/冬），支持四季色盘平滑过渡与独立四季贴图热替换（按 F6 可实时预览四季）
--   5. 兼容 LayeredWorld.overhangItems 背后半透明透视淡出 + L5 飘落树叶/花瓣/雪花氛围粒子
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local WindFoliage = {}
WindFoliage.__index = WindFoliage

WindFoliage.SEASONS = {
  {
    id = "spring",
    name = "春 · 翠芽暖风",
    tint = 0xe8ffd8,
    bambooTint = 0xecffe0,
    leafColor = 0xb8f09c,
    leafAccent = 0xffd2dc, -- 春日零星淡粉花瓣
    windBase = 1.05,
  },
  {
    id = "summer",
    name = "夏 · 浓荫苍翠",
    tint = 0xffffff,
    bambooTint = 0xffffff,
    leafColor = 0x72c87e,
    leafAccent = 0x9be09a,
    windBase = 1.0,
  },
  {
    id = "autumn",
    name = "秋 · 金榕霜叶",
    tint = 0xf4c872,
    bambooTint = 0xdce39a,
    leafColor = 0xe89c3c,
    leafAccent = 0xd6682c,
    windBase = 1.25,
  },
  {
    id = "winter",
    name = "冬 · 寒枝轻霜",
    tint = 0xc6dce8,
    bambooTint = 0xc8dedc,
    leafColor = 0xedf6fa,
    leafAccent = 0xd4eaf5,
    windBase = 1.15,
  },
}

local function resolveSeasonTexture(basePath, seasonId)
  if not basePath or not seasonId or seasonId == "summer" then return basePath end
  local seasonal = basePath:gsub("%.png$", "_" .. seasonId .. ".png")
  if Dora.Content:exist(seasonal) then
    return seasonal
  end
  return basePath
end

function WindFoliage.new(particleParent)
  local self = setmetatable({
    items = {},
    leaves = {},
    leafDraw = particleParent and S.draw(particleParent, 5) or nil,
    seasonIdx = 2, -- 默认盛夏浓绿宋韵，按 F6 或接日历系统切换春/夏/秋/冬
    clock = 0,
    windStrength = 1.0,
  }, WindFoliage)
  return self
end

function WindFoliage:currentSeason()
  return WindFoliage.SEASONS[self.seasonIdx] or WindFoliage.SEASONS[2]
end

function WindFoliage:setSeason(idxOrId)
  local target = self.seasonIdx
  if type(idxOrId) == "number" then
    target = ((idxOrId - 1) % #WindFoliage.SEASONS) + 1
  elseif type(idxOrId) == "string" then
    for i, s in ipairs(WindFoliage.SEASONS) do
      if s.id == idxOrId then target = i; break end
    end
  end
  self.seasonIdx = target
  local s = self:currentSeason()
  for _, item in ipairs(self.items) do
    local tintHex = item.isBamboo and s.bambooTint or s.tint
    item.grid.color3 = S.ink(tintHex):toColor3()
  end
  return s
end

function WindFoliage:cycleSeason()
  return self:setSeason(self.seasonIdx + 1)
end

function WindFoliage:clear()
  for _, item in ipairs(self.items) do
    if item.holder and item.holder.removeFromParent then
      pcall(function() item.holder:removeFromParent() end)
    end
  end
  self.items = {}
  self.leaves = {}
  if self.leafDraw then
    self.leafDraw:clear()
  end
end

-- 添加一块带根部权重锁定的风吹网格植被（可直接挂入 L4 overhangItems 支持人物在背后半透明透视！）
-- opts:
--   texPath, x, y, width, height, anchorX, anchorY, scale, order
--   cols, rows, ampX, ampY, freq, phase, isBamboo
--   pinCenterBottom (bool: 针对 r4_banyan_canopy 锁定底部中央接树干区，彻底杜绝树冠与树干接缝撕裂！)
--   emitLeaves (bool: 是否定期从树冠飘落应季树叶/花瓣/雪花)
function WindFoliage:addSwaySprite(parent, opts)
  local season = self:currentSeason()
  local texPath = resolveSeasonTexture(opts.texPath, season.id)
  if not Dora.Content:exist(texPath) then return nil end

  local cols = opts.cols or 8
  local rows = opts.rows or 6
  local grid = Dora.Grid(texPath, cols, rows)
  if not grid then return nil end
  grid.filter = "Point"
  local tintHex = opts.tint or (opts.isBamboo and season.bambooTint or season.tint)
  grid.color3 = S.ink(tintHex):toColor3()

  -- Dora.Grid 顶点默认以 (0,0) 为中心，读出真实纹理宽高以便精确对齐 Sprite 锚点
  local tl = grid:getPos(1, 1)
  local br = grid:getPos(cols + 1, rows + 1)
  local texW = math.abs(br.x - tl.x)
  local texH = math.abs(tl.y - br.y)
  local sc = opts.scale or 1.0
  local flipX = opts.flipX and -1 or 1
  local ax = opts.anchorX or 0.5
  local ay = opts.anchorY or 0.06

  -- 用外层 Node 承载精确锚点坐标（保持 Grid 像素底边与左边缘严格落在整数世界像素，消除 0.5px 偏移与接缝闪烁！）
  local ox = math.floor(opts.x + 0.5) + (0.5 - ax) * texW * sc
  local oy = math.floor(opts.y + 0.5) + (0.5 - ay) * texH * sc
  local holder = Dora.Node()
  holder.position = V(ox, oy)
  holder.scaleX, holder.scaleY = sc * flipX, sc
  if opts.order then holder.order = opts.order end
  holder:addChild(grid)
  parent:addChild(holder)

  -- 预计算每个网格顶点的原始坐标与风力权重 w ∈ [0, 1]
  local baseX, baseY, weight, normX, normY = {}, {}, {}, {}, {}
  for iy = 1, rows + 1 do
    baseX[iy], baseY[iy], weight[iy], normX[iy], normY[iy] = {}, {}, {}, {}, {}
    -- iy=1 为最顶部 (ny=1), iy=rows+1 为最底部 (ny=0)
    local ny = 1.0 - (iy - 1) / rows
    for ix = 1, cols + 1 do
      local nx = (ix - 1) / cols
      local p = grid:getPos(ix, iy)
      baseX[iy][ix] = p.x
      baseY[iy][ix] = p.y
      normX[iy][ix] = nx
      normY[iy][ix] = ny

      local w = 0.0
      if opts.pinCenterBottom then
        -- 古榕树冠专用权重：中央与树干衔接段 (ny <= 0.44 且居中) 严格钉死 0.0，上层伞冠与左右垂枝自然柔摆！
        local distFromCenter = math.abs(nx - 0.5)
        if ny <= 0.44 and distFromCenter < 0.30 then
          w = 0.0
        elseif ny <= 0.44 then
          -- 两侧下垂树冠与气生须根：轻微飘荡
          local edgeT = math.max(0, math.min(1, (distFromCenter - 0.28) / 0.22))
          w = edgeT * (0.28 + ny * 0.55)
        else
          local hT = math.max(0, math.min(1, (ny - 0.40) / 0.60))
          w = (hT ^ 1.35) * (0.72 + distFromCenter * 0.65)
        end
      elseif opts.isWillow then
        -- 临水垂柳：中部枝干轻微摆动，下部细长柳条帘幕与顶冠大幅柔美飘拂！
        local distFromCenter = math.abs(nx - 0.5)
        if ny < 0.50 then
          w = 0.35 + (0.50 - ny) * 1.15 + distFromCenter * 0.45
        else
          w = 0.35 + (ny - 0.50) * 1.25
        end
      else
        -- 香樟 / 瓯柑 / 竹林 / 芦苇：根部钉死，越往梢头摆幅越柔和
        w = ny ^ 1.65
      end
      weight[iy][ix] = math.min(1.15, w)
    end
  end

  local item = {
    holder = holder,
    grid = grid,
    cols = cols,
    rows = rows,
    baseX = baseX,
    baseY = baseY,
    weight = weight,
    normX = normX,
    normY = normY,
    ampX = opts.ampX or 3.2,
    ampY = opts.ampY or 0.9,
    freq = opts.freq or 1.45,
    phase = opts.phase or (opts.x * 0.017 + opts.y * 0.011),
    isBamboo = opts.isBamboo or false,
    emitLeaves = opts.emitLeaves or false,
    leafColorOverride = opts.leafColor,
    cx = holder.position.x,
    cy = holder.position.y,
    halfW = texW * sc * 0.44,
    halfH = texH * sc * 0.42,
    leafTimer = 0.8 + ((opts.x * 0.03 + opts.y * 0.02) % 1.8),
  }
  self.items[#self.items + 1] = item
  return grid, holder
end

function WindFoliage:update(dt, windMult, focusX, focusY)
  self.clock = self.clock + dt
  local season = self:currentSeason()
  local wm = (windMult or 1.0) * (season.windBase or 1.0)
  local t = self.clock
  local cullDist = 960

  for _, item in ipairs(self.items) do
    local visible = true
    if focusX and focusY then
      if math.abs(item.cx - focusX) > cullDist or math.abs(item.cy - focusY) > cullDist then
        visible = false
      end
    end
    if visible then
      -- 主风波 + 次级阵风波 + 慢速阵风包络，模拟真实温州江畔自然风韵
      local gustEnv = 0.72 + 0.28 * math.sin(t * 0.48 + item.phase * 0.6)
      local effAmpX = item.ampX * wm * gustEnv
      local effAmpY = item.ampY * wm * gustEnv

      for iy = 1, item.rows + 1 do
        local bxRow, byRow = item.baseX[iy], item.baseY[iy]
        local wRow, nxRow, nyRow = item.weight[iy], item.normX[iy], item.normY[iy]
        for ix = 1, item.cols + 1 do
          local w = wRow[ix]
          if w > 0.001 then
            local nx, ny = nxRow[ix], nyRow[ix]
            local primary = math.sin(t * item.freq + item.phase + nx * 1.9 - ny * 0.7)
            local flutter = 0.38 * math.sin(t * (item.freq * 2.15) + item.phase * 1.7 + nx * 4.2 + ny * 2.8)
            local rawDx = (primary + flutter) * effAmpX * w
            local rawDy = (math.cos(t * (item.freq * 1.25) + item.phase + nx * 2.5) * 0.6 - math.abs(primary) * 0.22) * effAmpY * w
            -- 0.5px 像素级量化：在保持丝滑随风摆动的同时避免像素毛边抖动
            local dx = math.floor(rawDx * 2 + 0.5) * 0.5
            local dy = math.floor(rawDy * 2 + 0.5) * 0.5
            item.grid:setPos(ix, iy, V(bxRow[ix] + dx, byRow[ix] + dy))
          end
        end
      end

      -- 应季飘落叶片 / 花瓣 / 霜雪（轻量点缀，强化“风在吹”的真实活感！）
      if item.emitLeaves and self.leafDraw then
        item.leafTimer = item.leafTimer - dt * wm
        if item.leafTimer <= 0 and #self.leaves < 22 then
          item.leafTimer = 0.75 + ((math.sin(t * 7.3 + item.phase) + 1) * 0.65)
          local rx = item.cx + (math.sin(t * 13.7 + #self.leaves * 2.3) * item.halfW * 0.82)
          local ry = item.cy + item.halfH * (0.15 + 0.55 * ((math.cos(t * 5.1) + 1) * 0.5))
          local useAccent = ((#self.leaves % 3) == 0)
          self.leaves[#self.leaves + 1] = {
            x = rx,
            y = ry,
            vx = 10 + 14 * wm,
            vy = -12 - 6 * ((t * 3.1) % 1),
            life = 0,
            maxLife = 3.2 + ((t * 1.9) % 1.4),
            phase = t * 4.3 + #self.leaves,
            color = item.leafColorOverride or (useAccent and season.leafAccent or season.leafColor),
          }
        end
      end
    end
  end

  if self.leafDraw then
    self.leafDraw:clear()
    local i = 1
    while i <= #self.leaves do
      local lf = self.leaves[i]
      lf.life = lf.life + dt
      if lf.life >= lf.maxLife then
        table.remove(self.leaves, i)
      else
        lf.x = lf.x + (lf.vx + math.sin(t * 3.2 + lf.phase) * 9) * dt
        lf.y = lf.y + (lf.vy + math.cos(t * 2.6 + lf.phase) * 4) * dt
        local fade = 1.0
        if lf.life < 0.35 then
          fade = lf.life / 0.35
        elseif lf.life > lf.maxLife - 0.7 then
          fade = (lf.maxLife - lf.life) / 0.7
        end
        local alpha = math.max(0, math.min(220, math.floor(fade * 210)))
        local px = math.floor(lf.x + 0.5)
        local py = math.floor(lf.y + 0.5)
        S.pixel(self.leafDraw, px, py, 3, 2, lf.color, alpha)
        S.pixel(self.leafDraw, px + 1, py - 1, 2, 1, 0x1e362a, math.floor(alpha * 0.45))
        i = i + 1
      end
    end
  end
end

return WindFoliage
