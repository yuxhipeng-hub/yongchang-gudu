local S = require("scenery")
local V = require("Dora").Vec2

local MountainWater = {}
MountainWater.__index = MountainWater

-- Samples follow the painted river, in pixels from the top of mountain_ground.
-- Each sample stores the center, usable half-width, and flow speed.
local UPPER = {
  { 1328, 0, 42, 61 }, { 1350, 50, 51, 62 },
  { 1378, 100, 58, 69 }, { 1417, 150, 69, 72 },
  { 1462, 200, 79, 83 }, { 1490, 245, 75, 96 },
  { 1510, 288, 65, 108 },
}

local LOWER = {
  { 1515, 634, 74, 39 }, { 1540, 678, 134, 37 },
  { 1616, 728, 133, 39 }, { 1705, 787, 92, 44 },
  { 1738, 824, 74, 53 }, { 1748, 865, 58, 61 },
  { 1748, 914, 46, 67 }, { 1735, 961, 52, 75 },
  { 1709, 1016, 64, 87 }, { 1687, 1060, 63, 73 },
  { 1671, 1102, 62, 64 }, { 1651, 1157, 52, 59 },
  { 1652, 1193, 54, 61 }, { 1666, 1234, 57, 66 },
  { 1688, 1269, 58, 69 }, { 1715, 1313, 53, 64 },
  { 1734, 1356, 46, 58 }, { 1744, 1405, 47, 62 },
  { 1761, 1455, 47, 66 }, { 1779, 1499, 51, 72 },
  { 1808, 1546, 56, 93 }, { 1844, 1594, 72, 86 },
  { 1891, 1641, 78, 76 }, { 1945, 1690, 82, 68 },
  { 1998, 1737, 84, 68 }, { 2054, 1780, 87, 67 },
  { 2097, 1818, 82, 72 }, { 2157, 1860, 82, 78 },
  { 2224, 1900, 86, 82 }, { 2304, 1940, 93, 92 },
  { 2382, 1980, 104, 78 }, { 2447, 2020, 96, 71 },
  { 2494, 2060, 50, 68 }, { 2510, 2080, 30, 66 },
}

local function clamp(value, low, high)
  return math.max(low, math.min(high, value))
end

local function fadeAtEnds(position, length, ramp)
  return clamp(math.min(position, length - position) / ramp, 0, 1)
end

local function rounded(value)
  return math.floor(value + 0.5)
end

local function river(points, count, random)
  local segments, length = {}, 0
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local span = math.sqrt(dx * dx + dy * dy)
    segments[#segments + 1] = { a = a, b = b, start = length, span = span, vx = dx / span, vy = dy / span }
    length = length + span
  end
  local waves = {}
  for i = 1, count do
    waves[i] = {
      distance = length * (i - 1 + random()) / count,
      lane = (random() * 2 - 1) * 0.83,
      speed = 0.72 + random() * 0.68,
      width = 6 + random() * 16,
      phase = random() * math.pi * 2,
      strength = 0.54 + random() * 0.46,
    }
  end
  return { segments = segments, length = length, waves = waves }
end

local V22_LOWER = {
  { 1824, 1280, 128, 36 }, { 1860, 1340, 96, 42 },
  { 1888, 1410, 62, 54 }, { 1840, 1560, 66, 64 },
  { 1848, 1780, 66, 66 }, { 1952, 2000, 62, 62 },
  { 2064, 2220, 74, 70 }, { 2288, 2450, 88, 76 },
  { 2580, 2670, 98, 80 }, { 2700, 2790, 90, 74 },
}

function MountainWater.new(parent, mapHeight, isV22)
  -- Keep the arrangement reproducible without consuming the game's random stream.
  local seed = 71631
  local function random()
    seed = (seed * 16807) % 2147483647
    return seed / 2147483647
  end
  local self = setmetatable({
    node = S.draw(parent, 3),
    height = mapHeight,
    isV22 = isV22 or false,
    time = 0,
    rivers = isV22 and { river(V22_LOWER, 96, random) } or { river(UPPER, 22, random), river(LOWER, 123, random) },
    waterfall = {},
    foam = {},
  }, MountainWater)
  if not isV22 then
    for i = 1, 58 do
      self.waterfall[i] = {
        x = 1394 + random() * 242,
        row = (i - 1 + random()) / 58 * 320,
        speed = 181 + random() * 157,
        length = 9 + random() * 28,
        phase = random() * math.pi * 2,
        bright = i % 3 ~= 0,
      }
    end
  end
  return self
end

function MountainWater:addFoam(sprite, phase)
  self.foam[#self.foam + 1] = { sprite = sprite, center = sprite.position, phase = phase }
end

local function sample(flow, distance)
  local segments = flow.segments
  local low, high = 1, #segments
  while low < high do
    local mid = (low + high) // 2
    local segment = segments[mid]
    if distance >= segment.start + segment.span then low = mid + 1 else high = mid end
  end
  local segment = segments[low]
  local nextSegment = segments[low + 1] or segment
  local previousSegment = segments[low - 1] or segment
  local t = (distance - segment.start) / segment.span
  local a, b = segment.a, segment.b
  -- Blend the direction through each bend so crests turn with the water.
  local vx = ((previousSegment.vx + segment.vx) * (1 - t) + (segment.vx + nextSegment.vx) * t) * 0.5
  local vy = ((previousSegment.vy + segment.vy) * (1 - t) + (segment.vy + nextSegment.vy) * t) * 0.5
  return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t,
    a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t, vx, vy
end

local function drawRiver(self, flow, dt)
  for i, wave in ipairs(flow.waves) do
    local x, row, halfWidth, speed, vx, vy = sample(flow, wave.distance)
    local sweep = self.time * (1.55 + wave.speed) + wave.phase
    local rippleWidth = math.min(wave.width, halfWidth * 0.38)
    local offset = (halfWidth - rippleWidth * 0.58) * clamp(wave.lane + math.sin(sweep * 0.53) * 0.13, -0.93, 0.93)
    local vxWorld, vyWorld = vx, -vy
    local nx, ny = vy, vx
    x = x + nx * offset
    local y = self.height - row + ny * offset
    local flicker = (0.48 + 0.52 * math.sin(sweep) ^ 2) * wave.strength
    local envelope = fadeAtEnds(wave.distance, flow.length, 27)
    local glow = rounded(flicker * envelope * (speed > 80 and 111 or 86))
    if glow > 2 then
      local half = rippleWidth * 0.5
      local bend = 2.1 + half * 0.21
      local tipX, tipY = x + vxWorld * bend, y + vyWorld * bend
      local tailX, tailY = x - nx * half, y - ny * half
      local headX, headY = x + nx * half, y + ny * half
      S.line(self.node, tailX, tailY, tipX, tipY, 1.25, 0x8dddca, rounded(glow * 0.68))
      S.line(self.node, tipX, tipY, headX, headY, 0.82, 0xcef2df, glow)
      if i % 4 == 0 then
        local wakeX, wakeY = tipX - vxWorld * 5, tipY - vyWorld * 5
        S.line(self.node, wakeX - nx * 3, wakeY - ny * 3, wakeX + nx * 3, wakeY + ny * 3,
          0.75, 0xd9f9e8, rounded(glow * 0.66))
      end
    end
    wave.distance = (wave.distance + dt * speed * wave.speed) % flow.length
  end
end

local function drawFalls(self, dt)
  for _, thread in ipairs(self.waterfall) do
    local row = 291 + thread.row
    local leftCliff = clamp(math.min((row - 350) / 12, (464 - row) / 12), 0, 1)
    -- A rocky spur interrupts the left side of the waterfall.
    local visible = clamp((thread.x - 1393 - leftCliff * 62) / 15, 0, 1)
    local strength = fadeAtEnds(thread.row, 320, 25) * visible
    if strength > 0.04 then
      local drift = math.sin(self.time * 5 + thread.phase) * 1.6
      local x, y = thread.x + drift, self.height - row
      local travel = math.min(thread.length, 610 - row)
      local color = thread.bright and 0xdffcf1 or 0x448f9b
      local opacity = rounded(strength * (thread.bright and 134 or 118))
      S.line(self.node, x, y, x + drift * 0.36, y - travel, thread.bright and 1.5 or 1.2, color, opacity)
    end
    thread.row = (thread.row + dt * thread.speed) % 320
  end
end

local function drawPool(self)
  local px0 = self.isV22 and 1824 or 1505
  local py0 = self.isV22 and 1120 or 661
  for i = 0, 6 do
    local progress = (self.time * 0.56 + i * 0.173) % 1
    local alpha = rounded(math.sin(progress * math.pi) * (77 + i * 3))
    local radius = 15 + progress * 87
    local x = px0 + math.sin(i * 1.83) * 31 + 24 * progress
    local y = self.height - (py0 + i % 3 * 12 + 23 * progress)
    local start = (i % 3) * 0.66 + 3.27
    for j = 0, 5 do
      local a = start + j * 0.19
      local b = a + 0.19
      S.line(self.node, x + math.cos(a) * radius, y + math.sin(a) * radius * 0.28,
        x + math.cos(b) * radius, y + math.sin(b) * radius * 0.28, 0.9, 0xcbf0df, alpha)
    end
  end
end

function MountainWater:update(dt)
  self.time = self.time + dt
  self.node:clear()
  for _, flow in ipairs(self.rivers) do drawRiver(self, flow, dt) end
  drawFalls(self, dt)
  drawPool(self)
  for _, foam in ipairs(self.foam) do
    local beat = self.time * 3.2 + foam.phase
    foam.sprite.opacity = 0.67 + math.sin(beat) * 0.18
    foam.sprite.position = V(foam.center.x + math.sin(beat * 0.77) * 2.6,
      foam.center.y + math.cos(beat) * 2.1)
  end
end

return MountainWater
