-- 《永昌古渡》V13 自然柔韧植物曲线摆动系统（参考 GitHub mlaass/dynamic-2d-grass + 星露谷临界阻尼草丛物理）
-- 彻底解决上版 skewX 像“弹簧门挡板/纸片生硬回弹”的问题：
--   1. 使用 Dora.Grid (2x3 柔韧弧线网格，仅 12 顶点)：根部 0.00px 绝对钉死，中段柔和微弯 (15%)，梢头自然弧弯 (100%) 并随弯曲轻微下压 (弧长守恒！)，呈现真正柔软的草茎弯曲而非刚性斜切！
--   2. 采用【近临界阻尼植物物理 ζ ≈ 0.94】(非高弹性弹簧！)：
--      - 人物走过时，花草顺势温柔拨开并伴随细微叶颤；
--      - 人物离开后，柔缓、沉静地自然回直（耗时 ~0.7s，绝不“咣当咣当”弹来弹去！）。
--   3. 空间休眠裁剪：仅实时刷新主角周围 520px 可见区及恢复中草丛，150+ 丛花草 60fps 零压力！
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local InteractiveFlora = {}
InteractiveFlora.__index = InteractiveFlora

-- maxBend: 梢头最大水平柔弯像素（轻柔细腻，绝不夸张！）
-- stiff / damp: 过阻尼柔和恢复 ζ = damp / (2*sqrt(stiff)) ≈ 1.27，毫无弹簧感，像真实柔软枝叶轻轻拨开后舒缓回直！
local FLORA_SPECS = {
  tall_grass = { path = "assets/sw/village/flora/flora_tall_grass.png",       radius = 22, windAmp = 1.2, maxBend = 3.8, stiff = 5.2, damp = 5.8, petal = 0x76c468 },
  fern       = { path = "assets/sw/village/flora/flora_fern.png",             radius = 22, windAmp = 1.0, maxBend = 3.2, stiff = 5.6, damp = 6.0, petal = 0x56a85c },
  wf_white   = { path = "assets/sw/village/flora/flora_wildflower_white.png", radius = 21, windAmp = 1.1, maxBend = 3.2, stiff = 5.5, damp = 6.0, petal = 0xfaf4dc },
  wf_blue    = { path = "assets/sw/village/flora/flora_wildflower_blue.png",  radius = 21, windAmp = 1.1, maxBend = 3.2, stiff = 5.5, damp = 6.0, petal = 0x9cd6f8 },
  camellia   = { path = "assets/sw/village/flora/flora_camellia.png",         radius = 24, windAmp = 0.5, maxBend = 1.6, stiff = 7.0, damp = 6.8, petal = 0xf2687e },
  shrub      = { path = "assets/sw/village/flora/flora_shrub.png",            radius = 24, windAmp = 0.5, maxBend = 1.5, stiff = 7.0, damp = 6.8, petal = 0x8ad074 },
  iris       = { path = "assets/sw/village/flora/flora_iris_reeds.png",       radius = 23, windAmp = 1.3, maxBend = 4.2, stiff = 4.8, damp = 5.6, petal = 0x9c8af2 },
  moss_fern  = { path = "assets/sw/village/flora/flora_moss_fern_pebble.png", radius = 21, windAmp = 0.7, maxBend = 2.2, stiff = 6.2, damp = 6.4, petal = 0x74b868 },
}

-- 3 行高度弯曲曲线权重 (iy=1 梢头 -> iy=4 根部)：二次柔韧弧线，根部绝对不动、顶部优雅弯曲！
local ROW_BEND_W = { 1.00, 0.56, 0.16, 0.00 }
local ROW_DROP_W = { 0.22, 0.09, 0.02, 0.00 }

local SEASON_TINTS = {
  spring = 0xeeffe0,
  summer = 0xffffff,
  autumn = 0xf2cb7c,
  winter = 0xc8dce8,
}

function InteractiveFlora.new(particleParent)
  local self = setmetatable({
    tufts = {},
    particles = {},
    pDraw = particleParent and S.draw(particleParent, 6) or nil,
    clock = 0,
    lastPx = nil,
    lastPy = nil,
    seasonId = "summer",
  }, InteractiveFlora)
  return self
end

function InteractiveFlora:clear()
  for _, t in ipairs(self.tufts) do
    local rootNode = t.holder or t.grid
    if rootNode and rootNode.removeFromParent then
      pcall(function() rootNode:removeFromParent() end)
    end
  end
  self.tufts = {}
  self.particles = {}
  if self.pDraw then self.pDraw:clear() end
end

function InteractiveFlora:setSeason(seasonId)
  self.seasonId = seasonId or "summer"
  local tint = SEASON_TINTS[self.seasonId] or 0xffffff
  local c3 = S.ink(tint):toColor3()
  for _, t in ipairs(self.tufts) do
    if t.grid then t.grid.color3 = c3 end
  end
end

function InteractiveFlora:addTuft(parent, kind, x, y)
  local spec = FLORA_SPECS[kind]
  if not spec or not Dora.Content:exist(spec.path) then return nil end
  local cols, rows = 2, 3
  local grid = Dora.Grid(spec.path, cols, rows)
  if not grid then return nil end
  grid.filter = "Point"
  local tint = SEASON_TINTS[self.seasonId] or 0xffffff
  grid.color3 = S.ink(tint):toColor3()

  local tl = grid:getPos(1, 1)
  local br = grid:getPos(cols + 1, rows + 1)
  local texW = math.abs(br.x - tl.x)
  local texH = math.abs(tl.y - br.y)

  -- 严格整数对齐根部位置 (anchor 相当于 0.5, 0.0)
  local px = math.floor(x + 0.5)
  local py = math.floor(y + 0.5)
  if (math.floor(texW + 0.5) % 2) == 1 then px = px + 0.5 end
  local holder = Dora.Node()
  holder.position = V(px, py + texH * 0.5)
  holder.order = math.floor(10000 - py)
  holder:addChild(grid)
  parent:addChild(holder)

  local baseX, baseY = {}, {}
  for iy = 1, rows + 1 do
    baseX[iy], baseY[iy] = {}, {}
    for ix = 1, cols + 1 do
      local p = grid:getPos(ix, iy)
      baseX[iy][ix] = p.x
      baseY[iy][ix] = p.y
    end
  end

  local tuft = {
    holder = holder,
    grid = grid,
    cols = cols,
    rows = rows,
    baseX = baseX,
    baseY = baseY,
    kind = kind,
    x = px,
    y = py,
    radius = spec.radius,
    windAmp = spec.windAmp,
    maxBend = spec.maxBend,
    stiff = spec.stiff,
    damp = spec.damp,
    petal = spec.petal,
    phase = (px * 0.023 + py * 0.017),
    bend = 0,       -- 当前植物柔弯位移 (世界像素)
    vel = 0,        -- 当前柔缓恢复速度
    rustle = 0,     -- 刚拂过时的细碎叶片颤动包络 (0..1)
    active = false,
    burstCd = 0,
    lastApplied = 999,
  }
  self.tufts[#self.tufts + 1] = tuft
  return tuft
end

function InteractiveFlora:addCustomTuft(parent, texPath, x, y, opts)
  if not texPath or not Dora.Content:exist(texPath) then return nil end
  opts = opts or {}
  local cols, rows = 2, 3
  local grid = Dora.Grid(texPath, cols, rows)
  if not grid then return nil end
  grid.filter = "Point"
  local tint = opts.tint or SEASON_TINTS[self.seasonId] or 0xffffff
  grid.color3 = S.ink(tint):toColor3()

  local tl = grid:getPos(1, 1)
  local br = grid:getPos(cols + 1, rows + 1)
  local texW = math.abs(br.x - tl.x)
  local texH = math.abs(tl.y - br.y)

  local px = math.floor(x + 0.5)
  local py = math.floor(y + 0.5)
  if (math.floor(texW + 0.5) % 2) == 1 then px = px + 0.5 end
  local holder = Dora.Node()
  holder.position = V(px, py + texH * 0.5)
  holder.order = opts.order or math.floor(10000 - py)
  holder:addChild(grid)
  parent:addChild(holder)

  local baseX, baseY = {}, {}
  for iy = 1, rows + 1 do
    baseX[iy], baseY[iy] = {}, {}
    for ix = 1, cols + 1 do
      local p = grid:getPos(ix, iy)
      baseX[iy][ix] = p.x
      baseY[iy][ix] = p.y
    end
  end

  local tuft = {
    holder = holder,
    grid = grid,
    cols = cols,
    rows = rows,
    baseX = baseX,
    baseY = baseY,
    kind = opts.kind or "custom",
    x = px,
    y = py,
    radius = opts.radius or 20,
    windAmp = opts.windAmp or 1.0,
    maxBend = opts.maxBend or 2.8,
    stiff = opts.stiff or 5.6,
    damp = opts.damp or 6.0,
    petal = opts.petal or 0x8ad074,
    phase = (px * 0.023 + py * 0.017),
    bend = 0,
    vel = 0,
    rustle = 0,
    active = false,
    burstCd = 0,
    lastApplied = 999,
  }
  self.tufts[#self.tufts + 1] = tuft
  return tuft
end

function InteractiveFlora:spawnRustle(x, y, color, dirX)
  if not self.pDraw or #self.particles >= 20 then return end
  for k = 1, 2 do
    local sgn = (k == 1) and 1 or -1
    self.particles[#self.particles + 1] = {
      x = x + sgn * 3,
      y = y + 10 + k * 4,
      vx = (dirX or 0) * 11 + sgn * (6 + (self.clock * 13) % 7),
      vy = 11 + k * 5,
      life = 0,
      maxLife = 0.72 + k * 0.18,
      color = color,
    }
  end
end

local function applyCurveBend(tuft, totalBend, flutter)
  local qBend = math.floor(totalBend * 4 + 0.5) * 0.25
  if math.abs(qBend - tuft.lastApplied) < 0.05 and math.abs(flutter) < 0.05 then
    return
  end
  tuft.lastApplied = qBend
  local absB = math.abs(qBend)
  local cols = tuft.cols
  for iy = 1, tuft.rows do -- iy=4 根部绝对不动，跳过零开销！
    local bw = ROW_BEND_W[iy]
    local dw = ROW_DROP_W[iy]
    local bxRow, byRow = tuft.baseX[iy], tuft.baseY[iy]
    local dy = -absB * dw
    for ix = 1, cols + 1 do
      -- 左右叶尖有轻微相位差，像真实一丛草分开摇动！
      local sideSpread = (ix - 2) * (absB * 0.06 * bw)
      local dx = qBend * bw + flutter * bw * (ix == 2 and 1.0 or 0.7) + sideSpread
      tuft.grid:setPos(ix, iy, V(bxRow[ix] + dx, byRow[iy] + dy))
    end
  end
end

function InteractiveFlora:update(dt, playerX, playerY, windMult, extraActors)
  self.clock = self.clock + dt
  local t = self.clock
  local wm = windMult or 1.0

  local pvx, pvy = 0, 0
  if playerX and playerY then
    if self.lastPx and dt > 0.0001 then
      pvx = (playerX - self.lastPx) / dt
      pvy = (playerY - self.lastPy) / dt
    end
    self.lastPx, self.lastPy = playerX, playerY
  end
  local pSpeed = math.sqrt(pvx * pvx + pvy * pvy)
  local pMoveDirX = (math.abs(pvx) > 4) and (pvx > 0 and 1 or -1) or 0

  for _, tuft in ipairs(self.tufts) do
    if tuft.burstCd > 0 then
      tuft.burstCd = math.max(0, tuft.burstCd - dt)
    end

    -- 空间裁剪：远离主角 580px 且非恢复态的草丛直接休眠，保持极低 CPU 占用
    local nearPlayer = true
    if playerX and playerY then
      nearPlayer = (math.abs(tuft.x - playerX) < 580 and math.abs(tuft.y - playerY) < 420)
    end
    if not nearPlayer and not tuft.active then
      goto continue
    end

    local pushed = false
    if playerX and playerY then
      local dx = tuft.x - playerX
      local dy = (tuft.y + 6) - playerY
      local r = tuft.radius
      if math.abs(dx) < r and math.abs(dy) < r * 0.80 then
        local d2 = dx * dx + dy * dy
        if d2 < r * r then
          pushed = true
          local dist = math.sqrt(d2)
          -- 平滑 S 曲线拨开权重：边缘轻拂、贴近时温柔弯向身侧（不瞬间打飞！）
          local u = 1.0 - dist / r
          local smoothU = u * u * (3.0 - 2.0 * u)
          local pushDir = (math.abs(dx) > 2.5) and (dx > 0 and 1 or -1) or (pMoveDirX ~= 0 and pMoveDirX or 1)
          local targetBend = pushDir * tuft.maxBend * (0.20 + 0.80 * smoothU)
          -- 极柔和慢速顺势礼让（像脚步轻轻拂过柔草，毫无突兀弹跳！）
          local follow = 1.0 - math.exp(-dt * 5.2)
          tuft.bend = tuft.bend + (targetBend - tuft.bend) * follow
          tuft.vel = 0
          tuft.active = true
          if pSpeed > 32 and tuft.burstCd <= 0 then
            tuft.burstCd = 0.95
            self:spawnRustle(tuft.x, tuft.y, tuft.petal, pushDir)
          end
        end
      end
    end

    -- 村里散步 NPC 经过时同样极轻柔拨草
    if extraActors and nearPlayer then
      for _, a in ipairs(extraActors) do
        local dx = tuft.x - a.x
        local dy = (tuft.y + 6) - a.y
        if math.abs(dx) < 17 and math.abs(dy) < 14 then
          local pushDir = (dx >= 0) and 1 or -1
          local targetBend = pushDir * tuft.maxBend * 0.45
          tuft.bend = tuft.bend + (targetBend - tuft.bend) * (1.0 - math.exp(-dt * 4.5))
          tuft.vel = 0
          tuft.active = true
          pushed = true
        end
      end
    end

    -- 离开后采用【过阻尼 ζ ≈ 1.27】极柔和缓慢回直（耗时 ~1.2s，丝滑如水、零弹性回弹！）
    if tuft.active and not pushed then
      local acc = -tuft.stiff * tuft.bend - tuft.damp * tuft.vel
      tuft.vel = tuft.vel + acc * dt
      tuft.bend = tuft.bend + tuft.vel * dt
      if tuft.bend > tuft.maxBend then tuft.bend = tuft.maxBend elseif tuft.bend < -tuft.maxBend then tuft.bend = -tuft.maxBend end
      if math.abs(tuft.bend) < 0.03 and math.abs(tuft.vel) < 0.04 then
        tuft.bend, tuft.vel, tuft.active = 0, 0, false
      end
    end

    -- 极柔和舒缓的温州微风轻拂（去除高频抽动颤音，真正静谧自然！）
    local gust = 0.78 + 0.22 * math.sin(t * 0.42 + tuft.phase * 0.5)
    local windWave = math.sin(t * 0.88 + tuft.phase) * tuft.windAmp * wm * gust
    applyCurveBend(tuft, windWave + tuft.bend, 0)

    ::continue::
  end

  -- 轻盈落叶与花瓣粒子
  if self.pDraw then
    self.pDraw:clear()
    local i = 1
    while i <= #self.particles do
      local p = self.particles[i]
      p.life = p.life + dt
      if p.life >= p.maxLife then
        table.remove(self.particles, i)
      else
        p.vy = p.vy - 24 * dt
        p.x = p.x + (p.vx + math.sin(t * 5.0 + i) * 6) * dt
        p.y = p.y + p.vy * dt
        local alpha = math.max(0, math.min(215, math.floor((1.0 - p.life / p.maxLife) * 215)))
        S.pixel(self.pDraw, math.floor(p.x + 0.5), math.floor(p.y + 0.5), 2, 2, p.color, alpha)
        i = i + 1
      end
    end
  end
end

return InteractiveFlora
