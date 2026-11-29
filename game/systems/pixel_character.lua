-- 《永昌古渡》V13 宋韵守渡人 8 方向 × 6 帧丝滑走路 + 2 帧呼吸待机动画引擎
-- 彻底修复原版左右方向静止、待机抬脚与斜向锁死问题：
--   - 自动启用 8 方向 (down/up/left/right/down_left/down_right/up_left/up_right) 64 帧序列图
--   - 9.5 fps 步频匹配 122 px/s 移速，迈步落地扎实不滑步；停步自然切回双脚稳踏呼吸待机
--   - 随跨步呼吸微调脚底接地阴影 + 每步触地扬起 1-2px 轻盈尘点，手感直追星露谷！
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local PixelCharacter = {}
PixelCharacter.__index = PixelCharacter

local HERO_FALLBACK = "assets/song_wenzhou/hero_clean.png"
local SHEET_V2_DIR  = "assets/song_wenzhou/hero_frames_v2/"
local SHEET_V1_DIR  = "assets/song_wenzhou/hero_frames/"

local TINTS = {
  [1] = 0xffffff,
  [2] = 0xdff7f0,
  [3] = 0xe8fae0,
  [4] = 0xffe4dc,
  [5] = 0xfaf2e1,
  [6] = 0xd8e0f0,
}

local VALID_8DIR = {
  down = true, up = true, left = true, right = true,
  down_left = true, down_right = true, up_left = true, up_right = true,
}

local VILLAGER_DIR = "assets/sw/village/npcs/"
local VILLAGER_FRAME_W, VILLAGER_FRAME_H = 42, 50
local VILLAGER_ROWS = { down = 0, right = 1, left = 2, up = 3,
  down_right = 1, up_right = 1, down_left = 2, up_left = 2 }

function PixelCharacter.new(parent, tintIdx, npcId)
  local atlasPath = npcId and (VILLAGER_DIR .. npcId .. ".png")
  local villagerAtlas = atlasPath and Dora.Content:exist(atlasPath) and Dora.Sprite(atlasPath)
  local hasV2 = not villagerAtlas and Dora.Content:exist(SHEET_V2_DIR .. "down_idle_0.png")
  local self = setmetatable({
    root = Dora.Node(),
    shadow = nil,
    dustDraw = nil,
    sprite = nil,
    curPath = nil,
    hasV2 = hasV2,
    villagerAtlas = villagerAtlas,
    hasV1 = (not hasV2 and not villagerAtlas) and Dora.Content:exist(SHEET_V1_DIR .. "down_0.png"),
    tint = TINTS[tintIdx or 1] or 0xffffff,
    walkTime = 0,
    idleTime = 0,
    lastStepFrame = -1,
    facing = 1,
    baseScale = 1 / 3, -- 54x96 @ 1/3 = 18x32 世界像素，3.0x 镜头下严格 1:1 物理像素零闪影！
    dust = {},
  }, PixelCharacter)

  self.shadow = S.draw(self.root, 0)
  self.dustDraw = S.draw(self.root, 0)
  self:drawShadow(0)

  if villagerAtlas then
    villagerAtlas.filter = "Point"
    villagerAtlas.anchor = V(0.5, 3 / VILLAGER_FRAME_H)
    villagerAtlas.order = 1
    self.root:addChild(villagerAtlas)
    self.sprite = villagerAtlas
    self:setVillagerFrame("down", 0)
  else
    local initPath = hasV2 and (SHEET_V2_DIR .. "down_idle_0.png")
                  or (self.hasV1 and (SHEET_V1_DIR .. "down_0.png") or HERO_FALLBACK)
    self:setFrame(initPath)
  end
  parent:addChild(self.root)
  return self
end

function PixelCharacter:setVillagerFrame(direction, column)
  local row = VILLAGER_ROWS[direction] or 0
  local frame = row * 8 + column
  if self.villagerFrame == frame then return end
  self.villagerFrame = frame
  self.villagerAtlas.textureRect = Dora.Rect(column * VILLAGER_FRAME_W, row * VILLAGER_FRAME_H,
    VILLAGER_FRAME_W, VILLAGER_FRAME_H)
  self.villagerAtlas.size = Dora.Size(VILLAGER_FRAME_W, VILLAGER_FRAME_H)
end

function PixelCharacter:drawShadow(strideExpand)
  if not self.shadow then return end
  self.shadow:clear()
  local ex = strideExpand or 0
  S.pixel(self.shadow, -7 - ex, -2, 14 + ex * 2, 4, 0x162936, 92)
  S.pixel(self.shadow, -5 - ex, -3, 10 + ex * 2, 5, 0x162936, 52)
end

function PixelCharacter:setTint(tintIdx)
  self.tint = TINTS[tintIdx or 1] or 0xffffff
  if self.sprite then
    self.sprite.color3 = S.ink(self.tint):toColor3()
  end
end

function PixelCharacter:setFrame(path)
  if self.curPath == path and self.sprite then return end
  self.curPath = path
  if self.sprite then
    self.sprite:removeFromParent()
    self.sprite = nil
  end
  if not Dora.Content:exist(path) then return end
  local sp = Dora.Sprite(path)
  if not sp then return end
  sp.filter = "Point"
  sp.anchor = V(0.5, 0.06)
  sp.scaleX, sp.scaleY = self.baseScale, self.baseScale
  sp.color3 = S.ink(self.tint):toColor3()
  sp.order = 1
  self.root:addChild(sp)
  self.sprite = sp
end

function PixelCharacter:spawnStepDust()
  if #self.dust >= 6 then return end
  local sgn = (self.lastStepFrame == 0) and -1 or 1
  self.dust[#self.dust + 1] = {
    x = sgn * 3,
    y = 0,
    vx = sgn * 6,
    vy = 5,
    life = 0,
    maxLife = 0.28,
  }
end

function PixelCharacter:update(dt, x, y, dir, moving, swing, tool, camZoom, sortY)
  local z = (camZoom and camZoom >= 1) and camZoom or 1
  local rx = moving and (math.floor(x * z + 0.5) / z) or math.floor(x + 0.5)
  local ry = moving and (math.floor(y * z + 0.5) / z) or math.floor(y + 0.5)
  self.root.position = V(rx, ry)
  self.root.order = math.floor(10000 - (sortY or y))
  dir = (dir and VALID_8DIR[dir]) and dir or "down"

  if self.villagerAtlas then
    if moving then
      self.idleTime = 0
      self.walkTime = self.walkTime + dt * 7.5
      self:setVillagerFrame(dir, 2 + math.floor(self.walkTime) % 6)
    else
      self.walkTime = 0
      self.idleTime = self.idleTime + dt
      self:setVillagerFrame(dir, math.floor(self.idleTime / 1.2) % 2)
    end
    return
  end

  if self.hasV2 then
    if moving then
      self.idleTime = 0
      -- 9.5 fps 的 6 帧自然步态，双脚跨步、异侧摆臂、过中线抬身丝滑连贯！
      self.walkTime = self.walkTime + dt * 9.5
      local f = math.floor(self.walkTime) % 6
      self:setFrame(SHEET_V2_DIR .. dir .. "_walk_" .. f .. ".png")
      local strideWide = (f == 0 or f == 3) and 1 or 0
      self:drawShadow(strideWide)
      if (f == 0 or f == 3) and f ~= self.lastStepFrame then
        self.lastStepFrame = f
        self:spawnStepDust()
      elseif f ~= 0 and f ~= 3 then
        self.lastStepFrame = f
      end
    else
      self.walkTime = 0
      self.lastStepFrame = -1
      self.idleTime = self.idleTime + dt
      -- 舒缓自然的 2 帧站立呼吸（每 1.1 秒轻轻起伏一次，双脚稳踏地面！）
      local idleF = (math.floor(self.idleTime / 1.1) % 2)
      self:setFrame(SHEET_V2_DIR .. dir .. "_idle_" .. idleF .. ".png")
      self:drawShadow(0)
    end

    if self.sprite then
      self.sprite.position = V(0, 0)
      self.sprite.angle = 0
      self.sprite.scaleX, self.sprite.scaleY = self.baseScale, self.baseScale
    end

    -- 轻柔脚步微尘更新
    if self.dustDraw then
      self.dustDraw:clear()
      local i = 1
      while i <= #self.dust do
        local p = self.dust[i]
        p.life = p.life + dt
        if p.life >= p.maxLife then
          table.remove(self.dust, i)
        else
          p.x = p.x + p.vx * dt
          p.y = p.y + p.vy * dt
          local a = math.floor((1.0 - p.life / p.maxLife) * 110)
          S.pixel(self.dustDraw, math.floor(p.x + 0.5), math.floor(p.y + 0.5), 2, 2, 0xd8e0cc, a)
          i = i + 1
        end
      end
    end
    return
  end

  if self.hasV1 then
    local d4 = (dir == "down_left" or dir == "up_left") and "left"
            or ((dir == "down_right" or dir == "up_right") and "right" or dir)
    if moving then
      self.walkTime = self.walkTime + dt * 7.5
      local f = math.floor(self.walkTime) % 4
      self:setFrame(SHEET_V1_DIR .. d4 .. "_" .. f .. ".png")
    else
      self.walkTime = 0
      self:setFrame(SHEET_V1_DIR .. d4 .. "_0.png")
    end
    if self.sprite then
      self.sprite.position = V(0, 0)
      self.sprite.angle = 0
      self.sprite.scaleX, self.sprite.scaleY = self.baseScale, self.baseScale
    end
    return
  end

  if not self.sprite then return end
  if dir:find("left") then self.facing = -1
  elseif dir:find("right") then self.facing = 1 end
  if moving then
    self.walkTime = self.walkTime + dt * 10
    self.sprite.position = V(0, (math.floor(self.walkTime) % 2 == 0) and 2 or 0)
  else
    self.sprite.position = V(0, 0)
  end
  self.sprite.angle = 0
  self.sprite.scaleX = self.baseScale * self.facing
  self.sprite.scaleY = self.baseScale
end

return PixelCharacter
