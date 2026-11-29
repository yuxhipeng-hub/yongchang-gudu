-- 《永昌古渡》欢快可爱像素表情气泡系统（对标星露谷 / 动森像素气泡质感）
-- 支持 10 种可爱像素表情：heart / music / happy / sparkle / exclaim / question / sweat / angry / fish / lantern
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local Emotes = {}
Emotes.__index = Emotes

local OUTLINE = 0x1c2e3a
local FILL = 0xfffcf2
local SHADE = 0xe8e0cc

function Emotes.new(parent)
  local self = setmetatable({
    parent = parent,
    draw = parent and S.draw(parent, 14) or nil,
    active = {},
  }, Emotes)
  return self
end

function Emotes:rebind(parent)
  self.parent = parent
  self.draw = parent and S.draw(parent, 14) or nil
  self.active = {}
end

function Emotes:clear()
  self.active = {}
  if self.draw then self.draw:clear() end
end

-- 在指定目标（或固定坐标）头顶弹出可爱像素表情气泡
-- target: 可传 { x = ..., y = ... } 动态跟随，或直接传数字 x, y
function Emotes:show(target, kind, duration, offsetY)
  if not target then return end
  -- 同一个目标重复触发时直接刷新，避免气泡重叠
  for i = #self.active, 1, -1 do
    if self.active[i].target == target then
      table.remove(self.active, i)
    end
  end
  self.active[#self.active + 1] = {
    target = target,
    kind = kind or "happy",
    t = 0,
    dur = duration or 2.1,
    offsetY = offsetY or 38,
  }
end

local function px(draw, ox, oy, x, y, w, h, col, alpha)
  S.pixel(draw, ox + x, oy + y, w, h, col, alpha)
end

local function drawIcon(draw, cx, cy, kind, t, alpha)
  if kind == "heart" then
    local beat = math.sin(t * 8) > 0.3 and 1 or 0
    local c = 0xe84a5f
    local hi = 0xff9eb0
    px(draw, cx, cy, -4, 1 + beat, 3, 3, c, alpha)
    px(draw, cx, cy, 1, 1 + beat, 3, 3, c, alpha)
    px(draw, cx, cy, -3, 0 + beat, 6, 3, c, alpha)
    px(draw, cx, cy, -2, -2 + beat, 4, 2, c, alpha)
    px(draw, cx, cy, -1, -3 + beat, 2, 1, c, alpha)
    px(draw, cx, cy, -3, 2 + beat, 1, 1, hi, alpha)
  elseif kind == "music" then
    local bob = math.floor(math.sin(t * 7) * 1.2 + 0.5)
    local c = 0x2c8c99
    px(draw, cx, cy, -3, -3 + bob, 2, 2, c, alpha)
    px(draw, cx, cy, 2, -2 - bob, 2, 2, c, alpha)
    px(draw, cx, cy, -2, -2 + bob, 1, 6, c, alpha)
    px(draw, cx, cy, 3, -1 - bob, 1, 6, c, alpha)
    px(draw, cx, cy, -2, 3 + bob, 6, 2, c, alpha)
  elseif kind == "happy" then
    -- 眯眼开心笑脸 ^_^ + 粉腮红
    px(draw, cx, cy, -4, 1, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, -3, 2, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, -2, 1, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, 2, 1, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, 3, 2, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, 4, 1, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, -5, -1, 2, 1, 0xff99a8, alpha)
    px(draw, cx, cy, 3, -1, 2, 1, 0xff99a8, alpha)
    px(draw, cx, cy, -2, -2, 4, 1, OUTLINE, alpha)
    px(draw, cx, cy, -3, -1, 1, 1, OUTLINE, alpha)
    px(draw, cx, cy, 2, -1, 1, 1, OUTLINE, alpha)
  elseif kind == "sparkle" then
    local c = 0xf2b134
    local hi = 0xfff3a8
    local pulse = math.sin(t * 9) > 0 and 1 or 0
    px(draw, cx, cy, -1, -3 - pulse, 2, 7 + pulse * 2, c, alpha)
    px(draw, cx, cy, -3 - pulse, -1, 7 + pulse * 2, 2, c, alpha)
    px(draw, cx, cy, -1, -1, 2, 2, hi, alpha)
    px(draw, cx, cy, 3, 2, 1, 1, c, alpha)
    px(draw, cx, cy, -4, -3, 1, 1, c, alpha)
  elseif kind == "exclaim" then
    local c = 0xe85a3c
    px(draw, cx, cy, -1, -1, 2, 5, c, alpha)
    px(draw, cx, cy, -1, -3, 2, 1, c, alpha)
  elseif kind == "question" then
    local c = 0x2f6fa3
    px(draw, cx, cy, -2, 3, 4, 1, c, alpha)
    px(draw, cx, cy, 1, 1, 2, 2, c, alpha)
    px(draw, cx, cy, -1, 0, 2, 1, c, alpha)
    px(draw, cx, cy, -1, -1, 2, 1, c, alpha)
    px(draw, cx, cy, -1, -3, 2, 1, c, alpha)
  elseif kind == "sweat" then
    local c = 0x4fb3e8
    px(draw, cx, cy, -1, 2, 2, 2, c, alpha)
    px(draw, cx, cy, -2, -1, 4, 3, c, alpha)
    px(draw, cx, cy, -1, -2, 2, 1, c, alpha)
    px(draw, cx, cy, -1, 0, 1, 1, 0xe8f9ff, alpha)
  elseif kind == "angry" then
    local c = 0xd94336
    px(draw, cx, cy, -3, 1, 2, 1, c, alpha)
    px(draw, cx, cy, -2, 2, 1, 2, c, alpha)
    px(draw, cx, cy, 1, 1, 2, 1, c, alpha)
    px(draw, cx, cy, 1, 2, 1, 2, c, alpha)
    px(draw, cx, cy, -3, -2, 2, 1, c, alpha)
    px(draw, cx, cy, -2, -3, 1, 2, c, alpha)
    px(draw, cx, cy, 1, -2, 2, 1, c, alpha)
    px(draw, cx, cy, 1, -3, 1, 2, c, alpha)
  elseif kind == "fish" then
    local c = 0x3b96b8
    px(draw, cx, cy, -3, -1, 5, 3, c, alpha)
    px(draw, cx, cy, -2, -2, 3, 5, c, alpha)
    px(draw, cx, cy, 2, -2, 2, 5, 0x62bfd6, alpha)
    px(draw, cx, cy, -2, 0, 1, 1, OUTLINE, alpha)
  elseif kind == "lantern" then
    local c = 0xe84832
    px(draw, cx, cy, -1, 3, 2, 1, 0x3b2c20, alpha)
    px(draw, cx, cy, -3, -2, 6, 5, c, alpha)
    px(draw, cx, cy, -2, -1, 4, 3, 0xff9a44, alpha)
    px(draw, cx, cy, -1, 0, 2, 1, 0xfff1a8, alpha)
    px(draw, cx, cy, -1, -3, 2, 1, 0xf2c14e, alpha)
  end
end

function Emotes:update(dt)
  if not self.draw then return end
  self.draw:clear()
  local i = 1
  while i <= #self.active do
    local e = self.active[i]
    e.t = e.t + dt
    if e.t >= e.dur then
      table.remove(self.active, i)
    else
      local tx = e.target.x or 0
      local ty = (e.target.y or 0) + e.offsetY
      -- 欢快弹性弹入 + 轻盈上下呼吸浮沉
      local pop = 0
      if e.t < 0.16 then
        local u = e.t / 0.16
        pop = math.floor((math.sin(u * math.pi) * 4) + 0.5)
      else
        pop = math.floor(math.sin((e.t - 0.16) * 4.5) * 1.4 + 0.5)
      end
      local fade = 1.0
      if e.t > e.dur - 0.35 then
        fade = math.max(0, (e.dur - e.t) / 0.35)
      end
      local alpha = math.floor(245 * fade)
      local bx = math.floor(tx + 0.5)
      local by = math.floor(ty + pop + 0.5)

      -- 像素圆角气泡底框 (18x14) + 下方小三角
      px(self.draw, bx, by, -8, -6, 16, 12, OUTLINE, alpha)
      px(self.draw, bx, by, -9, -5, 18, 10, OUTLINE, alpha)
      px(self.draw, bx, by, -7, -5, 14, 10, FILL, alpha)
      px(self.draw, bx, by, -8, -4, 16, 8, FILL, alpha)
      px(self.draw, bx, by, -7, -5, 14, 1, SHADE, alpha)
      -- 小三角指向角色头顶
      px(self.draw, bx, by, -2, -7, 4, 1, OUTLINE, alpha)
      px(self.draw, bx, by, -1, -8, 2, 1, OUTLINE, alpha)
      px(self.draw, bx, by, -1, -7, 2, 1, FILL, alpha)

      drawIcon(self.draw, bx, by, e.kind, e.t, alpha)
      i = i + 1
    end
  end
end

return Emotes
