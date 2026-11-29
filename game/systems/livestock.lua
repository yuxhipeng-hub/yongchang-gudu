-- 《永昌古渡》温州特色水乡养殖系统（星露谷手感：永强麻鸭戏水 / 温州土鸡啄米 / 浙南山羊与水牛放牧 / 每日抚摸产蛋产奶！）
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local Livestock = {}
Livestock.__index = Livestock

local SPECIES_CFG = {
  duck = {
    name = "永强麻鸭",
    tex = "assets/sw/village/livestock/wenzhou_duck.png",
    swimTex = "assets/sw/village/livestock/wenzhou_duck_swim.png",
    speed = 24,
    hopH = 2.0,
    hopFreq = 7.5,
    product = "egg_duck",
    productName = "永强青壳麻鸭蛋",
    petMsg = "嘎嘎～ 永强麻鸭开心地拍了拍翅膀！",
    scale = 1.0,
    shadowRx = 10, shadowRy = 4,
  },
  duck_swim = {
    name = "戏水麻鸭",
    tex = "assets/sw/village/livestock/wenzhou_duck_swim.png",
    speed = 16,
    hopH = 1.2,
    hopFreq = 3.2,
    product = "egg_duck",
    productName = "永强青壳麻鸭蛋",
    petMsg = "嘎嘎～ 荷塘里的麻鸭划出一圈清波！",
    scale = 1.0,
    isWater = true,
    shadowRx = 0, shadowRy = 0,
  },
  chicken = {
    name = "温州三黄土鸡",
    tex = "assets/sw/village/livestock/wenzhou_chicken.png",
    speed = 28,
    hopH = 2.4,
    hopFreq = 9.0,
    product = "egg_chicken",
    productName = "温州土鸡蛋",
    petMsg = "咯咯哒～ 三黄土鸡亲昵地蹭了蹭你的鞋边！",
    scale = 1.0,
    shadowRx = 9, shadowRy = 3.5,
  },
  goat = {
    name = "浙南小山羊",
    tex = "assets/sw/village/livestock/wenzhou_goat.png",
    speed = 26,
    hopH = 2.2,
    hopFreq = 6.5,
    product = "milk_goat",
    productName = "浙南鲜羊奶",
    petMsg = "咩～ 浙南小山羊摇着短尾巴啃了一口嫩草！",
    scale = 1.0,
    shadowRx = 13, shadowRy = 5,
  },
  buffalo = {
    name = "温州耕田水牛",
    tex = "assets/sw/village/livestock/wenzhou_buffalo.png",
    speed = 16,
    hopH = 1.2,
    hopFreq = 4.2,
    product = "milk_goat",
    productName = "农家鲜奶",
    petMsg = "哞—— 老水牛温顺地甩了甩尾巴，精神十足！",
    scale = 1.0,
    shadowRx = 20, shadowRy = 7,
  },
}

function Livestock.new(parentL3, lightingL5)
  local self = setmetatable({
    parent = parentL3,
    fxParent = lightingL5,
    animals = {},
    bubbles = {},
    clock = 0,
  }, Livestock)
  return self
end

function Livestock:clear()
  for _, a in ipairs(self.animals) do
    if a.holder and a.holder.removeFromParent then
      pcall(function() a.holder:removeFromParent() end)
    end
  end
  for _, b in ipairs(self.bubbles) do
    if b.node and b.node.removeFromParent then
      pcall(function() b.node:removeFromParent() end)
    end
  end
  self.animals = {}
  self.bubbles = {}
end

function Livestock:spawnAll(specs, T, mapH)
  self:clear()
  if not specs then return end
  for idx, spc in ipairs(specs) do
    local cfg = SPECIES_CFG[spc.kind]
    if cfg and Dora.Content:exist(cfg.tex) then
      local wx = math.floor(spc.tx * T + 0.5)
      local wy = math.floor((mapH - spc.ty) * T + 0.5)
      local holder = Dora.Node()
      holder.position = V(wx, wy)
      holder.order = math.floor(10000 - wy)

      -- 柔和椭圆形落影（水鸭除外）
      if cfg.shadowRx > 0 then
        local sh = S.draw(holder, -1)
        sh:drawDot(V(0, 2), cfg.shadowRx * 0.78, S.ink(0x162418, 52))
      end

      local sp = Dora.Sprite(cfg.tex)
      sp.filter = "Point"
      sp.anchor = V(0.5, 0.0)
      sp.scaleX = cfg.scale
      sp.scaleY = cfg.scale
      sp.position = V(0, 0)
      holder:addChild(sp)

      -- 产出就绪小星光/蛋壳提示徽标（星露谷风格，未收取时在头顶轻浮提示！）
      local readyNode = S.draw(holder, 5)
      local topY = math.floor(sp.height * cfg.scale + 4)
      readyNode:drawDot(V(0, topY), 4.5, S.ink(0xfff4c2, 230))
      readyNode:drawDot(V(0, topY), 2.5, S.ink(0xffb830, 255))

      self.parent:addChild(holder)

      local minX = (spc.x1 or (spc.tx - 2.2)) * T
      local maxX = (spc.x2 or (spc.tx + 2.2)) * T
      local minY = (mapH - (spc.y2 or (spc.ty + 1.8))) * T
      local maxY = (mapH - (spc.y1 or (spc.ty - 1.8))) * T

      self.animals[#self.animals + 1] = {
        id = spc.id or ("animal_" .. idx),
        kind = spc.kind,
        cfg = cfg,
        holder = holder,
        sp = sp,
        readyNode = readyNode,
        readyBaseY = topY,
        x = wx, y = wy,
        tx = wx, ty = wy,
        minX = minX, maxX = maxX,
        minY = minY, maxY = maxY,
        facing = ((idx % 2 == 0) and 1 or -1),
        walking = false,
        timer = 1.0 + (idx * 0.67) % 2.8,
        phase = idx * 1.37,
        hasProduct = true,
        pettedDay = 0,
      }
    end
  end
end

function Livestock:spawnHeart(x, y, isGold)
  if not self.fxParent then return end
  local d = S.draw(self.fxParent, 12)
  local col = isGold and S.ink(0xffd24a, 245) or S.ink(0xff6b82, 245)
  local hi  = S.ink(0xfff5e4, 240)
  d:drawDot(V(-3, 2), 3.4, col)
  d:drawDot(V(3, 2), 3.4, col)
  d:drawDot(V(0, -1), 4.0, col)
  d:drawDot(V(-2, 3), 1.3, hi)
  d.position = V(x, y)
  self.bubbles[#self.bubbles + 1] = { node = d, x = x, y = y, life = 0, maxLife = 1.15 }
end

function Livestock:resetDailyProducts()
  for _, a in ipairs(self.animals) do
    a.hasProduct = true
    if a.readyNode then a.readyNode.visible = true end
  end
end

function Livestock:findNearest(px, py, maxDist)
  local best, bestD = nil, maxDist or 54
  for _, a in ipairs(self.animals) do
    local d = math.sqrt((a.x - px) ^ 2 + (a.y - py) ^ 2)
    if d < bestD then
      best, bestD = a, d
    end
  end
  return best
end

function Livestock:interactNearest(px, py, inv, dayNum)
  local a = self:findNearest(px, py, 56)
  if not a then return nil, false end
  local cfg = a.cfg
  if a.hasProduct and inv and cfg.product then
    a.hasProduct = false
    if a.readyNode then a.readyNode.visible = false end
    inv:add(cfg.product, 1)
    self:spawnHeart(a.x, a.y + a.readyBaseY + 6, true)
    return "照顾了" .. cfg.name .. "，收获 1 份【" .. cfg.productName .. "】！（可在永昌茶肆售卖或食用）", true
  else
    a.pettedDay = dayNum or 1
    self:spawnHeart(a.x, a.y + a.readyBaseY + 6, false)
    return cfg.petMsg, false
  end
end

function Livestock:update(dt)
  self.clock = self.clock + dt
  for _, a in ipairs(self.animals) do
    a.timer = a.timer - dt
    if a.timer <= 0 then
      a.walking = not a.walking
      if a.walking then
        local r1 = (math.sin(self.clock * 1.7 + a.phase * 3.1) * 0.5 + 0.5)
        local r2 = (math.cos(self.clock * 1.3 + a.phase * 2.7) * 0.5 + 0.5)
        a.tx = a.minX + (a.maxX - a.minX) * r1
        a.ty = a.minY + (a.maxY - a.minY) * r2
        a.timer = 2.0 + (a.phase % 2.2)
      else
        a.timer = 1.8 + ((a.phase * 1.7) % 3.0)
      end
    end

    local hop = 0
    if a.walking then
      local dx, dy = a.tx - a.x, a.ty - a.y
      local dist = math.sqrt(dx * dx + dy * dy)
      if dist > 2.5 then
        local step = math.min(dist, a.cfg.speed * dt)
        a.x = a.x + (dx / dist) * step
        a.y = a.y + (dy / dist) * step
        if math.abs(dx) > 1.5 then
          a.facing = (dx >= 0) and 1 or -1
        end
        hop = math.abs(math.sin(self.clock * a.cfg.hopFreq + a.phase)) * a.cfg.hopH
      else
        a.walking = false
      end
    else
      -- 待机温柔呼吸/水面轻浮
      if a.cfg.isWater then
        hop = math.sin(self.clock * 2.4 + a.phase) * 1.1
      else
        -- 偶尔啄米/低头小动作
        local peck = math.sin(self.clock * 2.0 + a.phase)
        if peck > 0.85 then
          hop = -0.8
        end
      end
    end

    local px = math.floor(a.x + 0.5)
    local py = math.floor(a.y + 0.5)
    a.holder.position = V(px, py)
    a.holder.order = math.floor(10000 - py)
    a.sp.scaleX = a.cfg.scale * a.facing
    a.sp.position = V(0, math.floor(hop + 0.5))

    if a.readyNode and a.hasProduct then
      local bob = math.sin(self.clock * 3.5 + a.phase) * 2.2
      a.readyNode.position = V(0, bob)
    end
  end

  -- 飘浮爱心/收获星光动画
  for i = #self.bubbles, 1, -1 do
    local b = self.bubbles[i]
    b.life = b.life + dt
    if b.life >= b.maxLife then
      if b.node and b.node.removeFromParent then pcall(function() b.node:removeFromParent() end) end
      table.remove(self.bubbles, i)
    else
      local t = b.life / b.maxLife
      b.node.position = V(b.x, b.y + t * 22)
      b.node.opacity = 1.0 - t * t
    end
  end
end

return Livestock
