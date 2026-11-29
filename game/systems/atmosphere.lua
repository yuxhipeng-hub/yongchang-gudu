-- 《永昌古渡》2.5D 像素光影与生态氛围引擎（对标像素光影材质包级氛围感）
-- 核心视觉层级（全部挂在 L5 光影层 + 屏幕柔和调色层，零 UI 遮挡，60fps 轻量绘制）：
--   1. 时光光影预设（按 F7 实时切换：晨光清朗 / 琥珀暮光 / 华灯夜色 / 烟雨青岚）
--   2. 斜向体积丁达尔日光柱（柔和暖金透光带，随微风极缓慢呼吸明暗）
--   3. 流动大地云影（缓慢飘过山谷/村落/古城的柔青云影，瞬间赋予画面景深与“活的阳光”）
--   4. 瀑布水雾升腾 + 溪水/江面日光碎金星芒 + 荷塘/河面游鱼涟漪
--   5. 生态小生灵：像素白粉蝴蝶、青蓝水蜻蜓（靠近主角会轻盈飞开）、傍晚/灯会暖金流萤
local Dora = require("Dora")
local S = require("scenery")
local World = require("systems.grid_world")
local V = Dora.Vec2

local Atmosphere = {}
Atmosphere.__index = Atmosphere

Atmosphere.MODES = {
  {
    id = "morning_jade",
    name = "晨光清朗 · 宋韵青绿",
    sunbeamColor = 0xfff2c2,
    sunbeamAlpha = 26,
    cloudAlpha = 18,
    tintColor = 0xffeec8,
    tintAlpha = 10,
    fireflyScale = 0.25,
    glowScale = 0.65,
    mistAlpha = 36,
    glintAlpha = 175,
  },
  {
    id = "golden_dusk",
    name = "琥珀暮光 · 晚照瓯江",
    sunbeamColor = 0xffc878,
    sunbeamAlpha = 38,
    cloudAlpha = 20,
    tintColor = 0xff9f52,
    tintAlpha = 34,
    fireflyScale = 0.85,
    glowScale = 1.25,
    mistAlpha = 30,
    glintAlpha = 190,
  },
  {
    id = "lantern_night",
    name = "华灯夜色 · 千灯流萤",
    sunbeamColor = 0x8cc8ff,
    sunbeamAlpha = 14,
    cloudAlpha = 10,
    tintColor = 0x102238,
    tintAlpha = 88,
    fireflyScale = 1.45,
    glowScale = 1.85,
    mistAlpha = 28,
    glintAlpha = 135,
  },
  {
    id = "misty_dawn",
    name = "烟雨青岚 · 山谷晨雾",
    sunbeamColor = 0xdff5ef,
    sunbeamAlpha = 20,
    cloudAlpha = 24,
    tintColor = 0x88b8b8,
    tintAlpha = 26,
    fireflyScale = 0.35,
    glowScale = 0.90,
    mistAlpha = 58,
    glintAlpha = 120,
  },
}

local function makeRng(seed)
  local s = seed or 42719
  return function()
    s = (s * 16807) % 2147483647
    return s / 2147483647
  end
end

local function isIndoor(zoneId)
  return zoneId == "house_interior" or zoneId == "barn_interior" or zoneId == "temple_interior"
end

function Atmosphere.new(worldLightingParent, screenOverlayParent)
  local self = setmetatable({
    worldParent = worldLightingParent,
    screenParent = screenOverlayParent,
    worldDraw = worldLightingParent and S.draw(worldLightingParent, 8) or nil,
    screenDraw = screenOverlayParent and S.draw(screenOverlayParent, 10) or nil,
    modeIdx = 1,
    zoneId = "home",
    mapW = 2560,
    mapH = 2080,
    clock = 0,
    sunbeams = {},
    clouds = {},
    butterflies = {},
    fireflies = {},
    mists = {},
    glints = {},
    ripples = {},
    lampPoints = {},
  }, Atmosphere)
  return self
end

function Atmosphere:currentMode()
  return Atmosphere.MODES[self.modeIdx] or Atmosphere.MODES[1]
end

function Atmosphere:cycleMode()
  self.modeIdx = (self.modeIdx % #Atmosphere.MODES) + 1
  return self:currentMode()
end

function Atmosphere:setMode(idOrIdx)
  if type(idOrIdx) == "number" then
    self.modeIdx = ((idOrIdx - 1) % #Atmosphere.MODES) + 1
  else
    for i, m in ipairs(Atmosphere.MODES) do
      if m.id == idOrIdx then self.modeIdx = i; break end
    end
  end
  return self:currentMode()
end

function Atmosphere:rebindWorldParent(worldLightingParent)
  self.worldParent = worldLightingParent
  self.worldDraw = worldLightingParent and S.draw(worldLightingParent, 8) or nil
end

function Atmosphere:configure(z, world)
  self.zoneId = z.id
  self.mapW = z.w * World.TILE
  self.mapH = z.h * World.TILE
  self.sunbeams = {}
  self.clouds = {}
  self.butterflies = {}
  self.fireflies = {}
  self.mists = {}
  self.glints = {}
  self.ripples = {}
  self.lampPoints = {}

  if self.worldDraw then self.worldDraw:clear() end
  if self.screenDraw then self.screenDraw:clear() end

  local rng = makeRng(z.id == "mountain" and 9103 or (z.id == "harbor" and 5521 or (z.id == "beach" and 7741 or 3187)))

  if isIndoor(z.id) then
    -- 室内柔和尘埃微光（阳光透窗 / 香炉暖光）
    for i = 1, 14 do
      self.fireflies[i] = {
        x = (0.18 + rng() * 0.64) * self.mapW,
        y = (0.22 + rng() * 0.56) * self.mapH,
        vx = (rng() - 0.5) * 6,
        vy = 3 + rng() * 5,
        phase = rng() * math.pi * 2,
        color = z.id == "temple_interior" and 0xffe49c or 0xfff0c4,
        r = 1.5,
      }
    end
    return
  end

  -- 1. 流动大地云影（全室外区通用，4-5 团极其轻柔的青灰漂浮影团）
  for i = 1, 5 do
    self.clouds[i] = {
      x = rng() * self.mapW,
      y = (0.15 + rng() * 0.72) * self.mapH,
      w = 240 + rng() * 260,
      h = 95 + rng() * 90,
      speed = 11 + rng() * 9,
      phase = rng() * math.pi * 2,
    }
  end

  -- 2. 按场景量身定制斜向丁达尔日光束、水雾、星芒波光、蝴蝶与流萤
  local T = World.TILE
  local function addBeam(gx, gy, width, length, phase)
    local x, y = World.tileCenter(gx, gy)
    self.sunbeams[#self.sunbeams + 1] = {
      x = x, y = y, w = width or 74, len = length or 260, phase = phase or rng() * 6.28,
    }
  end
  local function addMist(gx, gy, spreadX, spreadY, count)
    local cx, cy = World.tileCenter(gx, gy)
    for _ = 1, count do
      self.mists[#self.mists + 1] = {
        cx = cx, cy = cy,
        sx = spreadX, sy = spreadY,
        x = cx + (rng() * 2 - 1) * spreadX,
        y = cy + (rng() * 2 - 1) * spreadY,
        r = 12 + rng() * 22,
        vx = 5 + rng() * 10,
        vy = 4 + rng() * 8,
        life = rng() * 4.5,
        maxLife = 3.8 + rng() * 2.4,
      }
    end
  end
  local function addGlints(spots)
    for _, pt in ipairs(spots) do
      local x, y = World.tileCenter(pt[1], pt[2])
      self.glints[#self.glints + 1] = {
        x = x, y = y, phase = rng() * 6.28, freq = 1.6 + rng() * 1.8,
      }
    end
  end
  local function addLamps(spots)
    for _, pt in ipairs(spots) do
      local x, y = World.tileCenter(pt[1], pt[2])
      self.lampPoints[#self.lampPoints + 1] = {
        x = x, y = y, r = pt[3] or 34, phase = rng() * 6.28,
      }
    end
  end

  if z.id == "mountain" then
    -- 瑶溪：瀑布深潭仙气水雾 + 林间日光柱 + 碧溪星芒 + 山谷蝴蝶/蜻蜓 + 溪畔流萤
    addBeam(48, 49, 108, 320, 0.3)
    addBeam(39, 15, 76, 240, 1.4)
    addBeam(66, 54, 92, 270, 2.2)
    addBeam(24, 34, 72, 230, 3.5)
    addBeam(69, 27, 82, 245, 4.1)
    addMist(48, 44.5, 118, 46, 18)
    addMist(54, 33.5, 65, 34, 6)
    addMist(64, 51, 90, 36, 6)
    addGlints({
      { 46, 42 }, { 50, 41 }, { 54, 39 }, { 53, 35 }, { 52, 30 },
      { 54, 25 }, { 56, 19 }, { 60, 14 }, { 65, 10 }, { 71, 6 },
    })
    addLamps({
      { 40, 9.8, 30 }, { 64.6, 54.5, 36 }, { 73.2, 54.2, 36 },
      { 70.2, 24.8, 38 }, { 9.5, 41.2, 30 },
    })
  elseif z.id == "home" then
    addBeam(44, 58, 96, 280, 0.5)
    addBeam(59, 34, 84, 260, 1.8)
    addBeam(16, 22, 80, 250, 2.9)
    addBeam(44, 15, 92, 265, 4.0)
    addMist(44, 11, 140, 26, 8)
    addMist(16, 21, 56, 28, 5)
    addGlints({
      { 59, 44 }, { 58, 36 }, { 57, 26 }, { 48, 12 }, { 40, 11 },
      { 30, 12 }, { 64, 12 }, { 16, 21 }, { 17, 22 },
    })
    addLamps({
      { 42.8, 60.4, 32 }, { 45.2, 60.4, 32 }, { 70, 43.2, 36 },
      { 74, 36.2, 38 }, { 64, 33.2, 32 }, { 44, 16.2, 38 },
      { 62.5, 20.5, 32 }, { 50.5, 35.5, 32 },
    })
  elseif z.id == "harbor" then
    addBeam(40, 56, 112, 310, 0.4)
    addBeam(51, 37, 86, 260, 1.9)
    addBeam(40, 12, 92, 260, 3.1)
    addMist(40, 6, 150, 30, 8)
    addGlints({
      { 51, 52 }, { 50, 40 }, { 52, 31 }, { 54, 19 },
      { 36, 7 }, { 44, 7 }, { 26, 6 }, { 62, 6 },
    })
    addLamps({
      { 40, 54, 42 }, { 40, 42, 36 }, { 45, 26, 36 },
      { 59, 34, 34 }, { 34, 28, 34 }, { 40, 14, 36 },
    })
  elseif z.id == "beach" then
    addBeam(32, 34, 96, 290, 0.7)
    addBeam(56, 52, 88, 280, 2.0)
    addBeam(61, 26, 94, 290, 3.4)
    addMist(63, 30, 60, 240, 12)
    addGlints({
      { 65, 52 }, { 66, 40 }, { 65, 28 }, { 66, 16 },
      { 24, 38 }, { 40, 24 }, { 14, 12 }, { 50, 46 },
    })
    addLamps({
      { 56, 53.5, 48 }, { 32, 11.5, 36 }, { 32, 55.5, 36 },
      { 18.5, 33, 36 }, { 46.5, 35, 36 }, { 36, 30, 34 },
    })
  end

  -- 3. 生态小生灵：像素蝴蝶 + 蜻蜓（分布在可游览的开阔区域）
  local bfColors = { 0xfff7d6, 0xffd0dc, 0xa8ecff, 0xffe49c }
  local bfCount = (z.id == "mountain" or z.id == "home") and 14 or 9
  for i = 1, bfCount do
    local bx = (0.14 + rng() * 0.72) * self.mapW
    local by = (0.14 + rng() * 0.72) * self.mapH
    local isDragonfly = (i % 3 == 0)
    self.butterflies[i] = {
      x = bx, y = by,
      homeX = bx, homeY = by,
      vx = 0, vy = 0,
      phase = rng() * 6.28,
      wingFreq = isDragonfly and 22 or (11 + rng() * 4),
      color = isDragonfly and 0x72e8e0 or bfColors[(i % #bfColors) + 1],
      accent = isDragonfly and 0x265e70 or 0x3b4d5e,
      isDragonfly = isDragonfly,
      wanderTimer = rng() * 2.5,
      tx = bx, ty = by,
    }
  end

  -- 4. 萤火虫 / 微光精灵（晨光少量点缀树荫，暮光/夜色全面亮起）
  local ffCount = (z.id == "mountain" or z.id == "harbor") and 28 or 20
  for i = 1, ffCount do
    self.fireflies[i] = {
      x = (0.10 + rng() * 0.80) * self.mapW,
      y = (0.10 + rng() * 0.80) * self.mapH,
      vx = (rng() - 0.5) * 14,
      vy = (rng() - 0.5) * 10,
      phase = rng() * 6.28,
      color = (i % 4 == 0) and 0xb8ff9e or 0xffe68a,
      r = (i % 3 == 0) and 2.2 or 1.6,
    }
  end

  -- 5. 水面游鱼/落叶涟漪
  for i = 1, math.min(6, #self.glints) do
    local g = self.glints[((i * 2 - 1) % #self.glints) + 1]
    self.ripples[i] = {
      x = g.x, y = g.y,
      t = rng() * 3.5,
      period = 3.2 + rng() * 2.2,
    }
  end
end

function Atmosphere:update(dt, playerX, playerY, camX, camY, viewW, viewH, windMult, world)
  self.clock = self.clock + dt
  local t = self.clock
  local mode = self:currentMode()
  local wm = windMult or 1.0
  local isStorm = world and (world:isTyphoonDay() or world:isTyphoonWarning())

  -- 1. 屏幕级柔和氛围调色（不刺眼、不遮挡 UI）
  if self.screenDraw then
    self.screenDraw:clear()
    if not isIndoor(self.zoneId) and viewW and viewH then
      local a = mode.tintAlpha
      if isStorm then a = math.max(a, 28) end
      if a > 0 then
        local col = isStorm and 0x1a3246 or mode.tintColor
        S.pixel(self.screenDraw, -viewW * 0.5 - 2, -viewH * 0.5 - 2, viewW + 4, viewH + 4, col, a)
      end
      -- 极轻柔边缘暖暗角（提升电影/光影材质包沉浸感）
      local vigA = (mode.id == "lantern_night") and 34 or 14
      local band = math.floor(math.min(viewW, viewH) * 0.08)
      S.pixel(self.screenDraw, -viewW * 0.5, viewH * 0.5 - band, viewW, band, 0x0e1c26, vigA)
      S.pixel(self.screenDraw, -viewW * 0.5, -viewH * 0.5, viewW, band, 0x0e1c26, vigA)
    end
  end

  if not self.worldDraw then return end
  self.worldDraw:clear()

  local fx = camX or playerX or (self.mapW * 0.5)
  local fy = camY or playerY or (self.mapH * 0.5)
  local cullX = (viewW or 1280) * 0.65 + 320
  local cullY = (viewH or 720) * 0.65 + 320
  local function nearCam(x, y)
    return math.abs(x - fx) <= cullX and math.abs(y - fy) <= cullY
  end

  -- 2. 流动大地云影（晴日/暮光/晨雾）
  if not isIndoor(self.zoneId) and not isStorm and mode.cloudAlpha > 0 then
    for _, cl in ipairs(self.clouds) do
      cl.x = cl.x + cl.speed * wm * dt
      if cl.x - cl.w * 0.5 > self.mapW + 120 then
        cl.x = -cl.w * 0.5 - 80
      end
      if nearCam(cl.x, cl.y) then
        local pulse = 0.8 + 0.2 * math.sin(t * 0.35 + cl.phase)
        local ca = math.floor(mode.cloudAlpha * pulse)
        local cx, cy = math.floor(cl.x), math.floor(cl.y)
        S.pixel(self.worldDraw, cx - cl.w * 0.5, cy - cl.h * 0.5, cl.w, cl.h, 0x16303d, ca)
        S.pixel(self.worldDraw, cx - cl.w * 0.34, cy - cl.h * 0.34, cl.w * 0.68, cl.h * 0.68, 0x16303d, math.floor(ca * 0.7))
      end
    end
  end

  -- 3. 斜向体积丁达尔日光柱（极柔暖光，不抢前景主体）
  if not isIndoor(self.zoneId) and not isStorm and mode.sunbeamAlpha > 0 then
    for _, sb in ipairs(self.sunbeams) do
      if nearCam(sb.x, sb.y) then
        local breathe = 0.68 + 0.32 * math.sin(t * 0.65 + sb.phase)
        local a1 = math.floor(mode.sunbeamAlpha * breathe)
        local a2 = math.floor(a1 * 0.55)
        local skew = 92
        local x0, y0 = sb.x, sb.y + sb.len * 0.5
        local x1, y1 = sb.x + skew, sb.y - sb.len * 0.5
        local hw = sb.w * 0.5
        S.poly(self.worldDraw, {
          { x0 - hw, y0 }, { x0 + hw, y0 },
          { x1 + hw * 1.25, y1 }, { x1 - hw * 0.85, y1 },
        }, mode.sunbeamColor, a2)
        S.poly(self.worldDraw, {
          { x0 - hw * 0.45, y0 }, { x0 + hw * 0.45, y0 },
          { x1 + hw * 0.55, y1 }, { x1 - hw * 0.35, y1 },
        }, mode.sunbeamColor, a1)
      end
    end
  end

  -- 4. 瀑布与山谷/水岸柔白水雾粒子
  if #self.mists > 0 and mode.mistAlpha > 0 then
    for _, m in ipairs(self.mists) do
      m.life = m.life + dt
      if m.life >= m.maxLife then
        m.life = 0
        m.x = m.cx + math.sin(t * 3.7 + m.r) * m.sx * 0.85
        m.y = m.cy + math.cos(t * 2.9 + m.vx) * m.sy * 0.75
      else
        m.x = m.x + m.vx * wm * dt
        m.y = m.y + m.vy * dt
      end
      if nearCam(m.x, m.y) then
        local u = m.life / m.maxLife
        local fade = math.sin(u * math.pi)
        local a = math.floor(mode.mistAlpha * fade)
        if a > 3 then
          local rx, ry = math.floor(m.x + 0.5), math.floor(m.y + 0.5)
          local rr = m.r * (0.75 + 0.5 * u)
          self.worldDraw:drawDot(V(rx, ry), rr, S.ink(0xeafbf6, a))
        end
      end
    end
  end

  -- 5. 水面日光星芒闪烁 + 游鱼涟漪
  if mode.glintAlpha > 0 and not isStorm then
    for _, gl in ipairs(self.glints) do
      if nearCam(gl.x, gl.y) then
        local s = math.sin(t * gl.freq + gl.phase)
        if s > 0.35 then
          local k = (s - 0.35) / 0.65
          local a = math.floor(mode.glintAlpha * k)
          local gx, gy = math.floor(gl.x + 0.5), math.floor(gl.y + 0.5)
          S.pixel(self.worldDraw, gx - 2, gy, 5, 1, 0xf5fff8, a)
          S.pixel(self.worldDraw, gx, gy - 2, 1, 5, 0xf5fff8, math.floor(a * 0.85))
          S.pixel(self.worldDraw, gx, gy, 2, 2, 0xffffff, a)
        end
      end
    end
  end

  for _, rp in ipairs(self.ripples) do
    rp.t = (rp.t + dt) % rp.period
    if rp.t < 1.35 and nearCam(rp.x, rp.y) then
      local u = rp.t / 1.35
      local r = 3 + u * 16
      local a = math.floor(math.sin(u * math.pi) * 115)
      if a > 6 then
        local segs = 8
        for j = 0, segs - 1 do
          local a0 = (j / segs) * math.pi * 2
          local a1 = ((j + 1) / segs) * math.pi * 2
          S.line(self.worldDraw,
            rp.x + math.cos(a0) * r, rp.y + math.sin(a0) * r * 0.45,
            rp.x + math.cos(a1) * r, rp.y + math.sin(a1) * r * 0.45,
            0.9, 0xd8faf0, a)
        end
      end
    end
  end

  -- 6. 建筑与灯笼呼吸暖光晕（暮光/夜色/拦街福时极其温暖治愈）
  local lampBoost = mode.glowScale or 1.0
  if world and world.story and world.story.festival and self.zoneId == "harbor" then
    lampBoost = lampBoost * 1.35
  end
  for _, lp in ipairs(self.lampPoints) do
    if nearCam(lp.x, lp.y) then
      local flicker = 0.88 + 0.12 * math.sin(t * 3.4 + lp.phase)
      local aOuter = math.min(90, math.floor(26 * lampBoost * flicker))
      local aInner = math.min(130, math.floor(42 * lampBoost * flicker))
      local rOuter = lp.r * (0.95 + 0.12 * lampBoost)
      self.worldDraw:drawDot(V(lp.x, lp.y), rOuter, S.ink(0xffa94d, aOuter))
      self.worldDraw:drawDot(V(lp.x, lp.y), rOuter * 0.48, S.ink(0xffe69c, aInner))
    end
  end

  -- 7. 生态蝴蝶与青蓝蜻蜓（白天/暮光活跃，靠近主角轻盈受惊翩飞！）
  if not isIndoor(self.zoneId) and not isStorm and mode.id ~= "lantern_night" then
    for _, bf in ipairs(self.butterflies) do
      bf.wanderTimer = bf.wanderTimer - dt
      if bf.wanderTimer <= 0 then
        bf.wanderTimer = 1.6 + ((bf.phase + t) % 2.4)
        local ang = t * 1.9 + bf.phase * 3.1
        local rad = 36 + (bf.phase * 19) % 58
        bf.tx = bf.homeX + math.cos(ang) * rad
        bf.ty = bf.homeY + math.sin(ang) * rad
      end
      -- 靠近主角时轻盈躲开，增加生动交互感
      if playerX and playerY then
        local dx, dy = bf.x - playerX, bf.y - playerY
        local d2 = dx * dx + dy * dy
        if d2 < 68 * 68 and d2 > 1 then
          local d = math.sqrt(d2)
          bf.tx = bf.x + (dx / d) * 85
          bf.ty = bf.y + (dy / d) * 85
          bf.wanderTimer = 1.1
        end
      end
      local mx, my = bf.tx - bf.x, bf.ty - bf.y
      local md = math.max(1, math.sqrt(mx * mx + my * my))
      local spd = bf.isDragonfly and 46 or 28
      if md > 3 then
        bf.vx = bf.vx + ((mx / md) * spd - bf.vx) * math.min(1, dt * 3.5)
        bf.vy = bf.vy + ((my / md) * spd - bf.vy) * math.min(1, dt * 3.5)
      end
      bf.x = bf.x + bf.vx * dt
      bf.y = bf.y + (bf.vy + math.sin(t * 4.2 + bf.phase) * 12) * dt

      if nearCam(bf.x, bf.y) then
        local bx, by = math.floor(bf.x + 0.5), math.floor(bf.y + 0.5)
        local flap = math.sin(t * bf.wingFreq + bf.phase) > 0
        if bf.isDragonfly then
          S.pixel(self.worldDraw, bx - 2, by, 5, 1, bf.color, 235)
          local wy = flap and 2 or 1
          S.pixel(self.worldDraw, bx - 1, by + 1, 3, wy, 0xe8ffff, 195)
          S.pixel(self.worldDraw, bx - 1, by - wy, 3, wy, 0xe8ffff, 195)
        else
          S.pixel(self.worldDraw, bx, by, 1, 2, bf.accent, 230)
          if flap then
            S.pixel(self.worldDraw, bx - 3, by + 1, 3, 2, bf.color, 240)
            S.pixel(self.worldDraw, bx + 1, by + 1, 3, 2, bf.color, 240)
            S.pixel(self.worldDraw, bx - 2, by - 1, 2, 2, bf.color, 210)
            S.pixel(self.worldDraw, bx + 1, by - 1, 2, 2, bf.color, 210)
          else
            S.pixel(self.worldDraw, bx - 1, by + 1, 2, 3, bf.color, 235)
            S.pixel(self.worldDraw, bx + 1, by + 1, 2, 3, bf.color, 235)
          end
        end
      end
    end
  end

  -- 8. 暖金流萤 / 室内阳光尘粒
  local ffLimit = math.max(1, math.floor(#self.fireflies * (isIndoor(self.zoneId) and 1.0 or mode.fireflyScale)))
  for i = 1, math.min(#self.fireflies, ffLimit) do
    local ff = self.fireflies[i]
    ff.x = ff.x + (ff.vx + math.sin(t * 1.4 + ff.phase) * 9) * dt
    ff.y = ff.y + (ff.vy + math.cos(t * 1.7 + ff.phase) * 7) * dt
    if ff.x < 40 then ff.x = self.mapW - 40 elseif ff.x > self.mapW - 40 then ff.x = 40 end
    if ff.y < 40 then ff.y = self.mapH - 40 elseif ff.y > self.mapH - 40 then ff.y = 40 end
    if nearCam(ff.x, ff.y) then
      local glow = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 3.1 + ff.phase))
      local fxP, fyP = math.floor(ff.x + 0.5), math.floor(ff.y + 0.5)
      local aCore = math.floor(235 * glow)
      local aHalo = math.floor(62 * glow)
      self.worldDraw:drawDot(V(fxP, fyP), ff.r * 3.4, S.ink(ff.color, aHalo))
      S.pixel(self.worldDraw, fxP - 1, fyP - 1, 2, 2, 0xffffff, aCore)
    end
  end
end

return Atmosphere
