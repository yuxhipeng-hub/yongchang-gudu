-- 泰拉瑞亚式随机 / 主动召唤海煞 Boss 系统（【锁潮巨蟹】东海登陆冲击防浪大坝！）
local Dora = require("Dora")
local S = require("scenery")
local World = require("systems.grid_world")
local Coast = require("data.coastal_layout")
local V = Dora.Vec2

local BossRaid = {}
BossRaid.__index = BossRaid

function BossRaid.new(worldRoot)
  local self = setmetatable({
    active = false,
    name = "东海海煞 · 锁潮巨蟹",
    x = 0, y = 0,
    vx = 0, vy = 0,
    hp = 180, maxHp = 180,
    state = "stalk", -- stalk / charge / stunned
    stateTimer = 0,
    hitFlash = 0,
    attackCooldown = 0,
    node = Dora.Node(),
    sprite = nil,
    fxDraw = nil,
  }, BossRaid)

  self.node.order = 6
  self.node.visible = false
  worldRoot:addChild(self.node)

  self.fxDraw = S.draw(self.node, 0)
  if Dora.Content:exist("assets/highcraft/boss_crab.png") then
    local sp = Dora.Sprite("assets/highcraft/boss_crab.png")
    if sp then
      sp.filter = "Point"
      sp.anchor = V(0.5, 0.25)
      sp.scaleX, sp.scaleY = 1, 1
      sp.order = 1
      self.node:addChild(sp)
      self.sprite = sp
    end
  end
  return self
end

function BossRaid:reset()
  self.active = false
  self.node.visible = false
end

function BossRaid:spawn(world)
  if self.active or world.zoneId ~= "beach" then return false end
  self.active = true
  self.x, self.y = World.tileCenter(Coast.bossSpawn[1], Coast.bossSpawn[2])
  local scaleLv = math.max(1, world.shelterLevel or 1)
  self.maxHp = 140 + (scaleLv - 1) * 60
  self.hp = self.maxHp
  self.state = "stalk"
  self.stateTimer = 1.6
  self.hitFlash = 0
  self.attackCooldown = 0
  self.node.visible = true
  return true, "锁潮巨蟹在引潮礁坛外登陆！引它撞击 Lv.2 以上的青石堤，再用匠作锤攻击。"
end

function BossRaid:damage(amount, world, inv)
  if not self.active then return nil end
  local mult = (self.state == "stunned") and 2.0 or 1.0
  local dmg = math.floor(amount * mult)
  self.hp = self.hp - dmg
  self.hitFlash = 0.18
  if self.hp <= 0 then
    self:reset()
    world.money = world.money + 320
    world.bossDefeats = (world.bossDefeats or 0) + 1
    inv:add("mat_tide_core", 2)
    inv:add("mat_wood", 6)
    return "捷报！击退【锁潮巨蟹】，爆出 镇海青石核×2 + 320文 + 原木×6！（可用于升级Lv.3庇护所与镇海大坝）", true
  end
  return (self.state == "stunned" and "破防重击 -" or "命中海煞 -") .. dmg .. "（余血 " .. self.hp .. "）", false
end

local function battleCell(world, x, y)
  local gx, gy = World.worldToTile(x, y)
  local box = Coast.battleArea
  if gx < box[1] or gx > box[3] or gy < box[2] or gy > box[4] then return nil end
  local cell = world:cell(world:current(), gx, gy)
  if cell and cell.ground ~= "water" and cell.ground ~= "cliff" and not cell.houseBlock then return cell end
end

function BossRaid:update(dt, world, player, onToast)
  if not self.active or world.zoneId ~= "beach" then
    self.node.visible = false
    return
  end
  self.node.visible = true
  self.hitFlash = math.max(0, self.hitFlash - dt)
  self.attackCooldown = math.max(0, self.attackCooldown - dt)
  self.stateTimer = self.stateTimer - dt

  local dx, dy = player.x - self.x, player.y - self.y
  local dist = math.max(1, math.sqrt(dx * dx + dy * dy))

  if self.state == "stunned" then
    -- 撞上防浪大坝后眩晕破防，露出水核任玩家猛攻！
    if self.stateTimer <= 0 then
      self.state = "stalk"
      self.stateTimer = 1.8
    end
  elseif self.state == "stalk" then
    -- 缓慢逼近玩家并蓄力
    local spd = 48
    local nx, ny = self.x + (dx / dist) * spd * dt, self.y + (dy / dist) * spd * dt
    local c = battleCell(world, nx, ny)
    if c and not (c.obj and c.obj.id == "wave_wall") then
      self.x, self.y = nx, ny
    end
    if self.stateTimer <= 0 then
      self.state = "charge"
      self.stateTimer = 1.15
      self.vx = (dx / dist) * 165
      self.vy = (dy / dist) * 165
    end
  elseif self.state == "charge" then
    local nx = self.x + self.vx * dt
    local ny = self.y + self.vy * dt
    -- 关键机制：检测是否撞上了玩家修筑的【防浪大坝】！
    local c = battleCell(world, nx, ny)
    if c and c.obj and c.obj.id == "wave_wall" then
      local lv = c.obj.level or 1
      if lv >= 2 then
        -- Lv.2 青石堤 / Lv.3 镇海城堞大坝稳稳挡住并震晕 Boss！
        self.state = "stunned"
        self.stateTimer = 3.6
        if lv >= 3 then
          -- Lv.3 镇海大坝自带反伤火盆！
          self.hp = math.max(1, self.hp - 25)
          if onToast then onToast("镇海大坝反击 -25！锁潮巨蟹撞坝眩晕破防，快上去左键输出！") end
        else
          if onToast then onToast("青石防浪堤立功！锁潮巨蟹撞坝眩晕破防（伤害翻倍），快上去左键输出！") end
        end
      else
        -- Lv.1 木桩堰被冲毁
        c.obj = nil
        if onToast then onToast("Lv.1 防浪堤被撞毁！将海塘升级到 Lv.2 才能挡住巨蟹。", true) end
        self.state = "stalk"
        self.stateTimer = 1.5
      end
    else
      -- 限制活动在东海到中段耕地之间（不冲进西侧永昌堡核心安全区）
      if c then
        self.x, self.y = nx, ny
      end
      if self.stateTimer <= 0 then
        self.state = "stalk"
        self.stateTimer = 1.8
      end
    end
  end

  -- 玩家受击判定
  if dist < 34 and self.attackCooldown <= 0 and self.state ~= "stunned" then
    self.attackCooldown = 1.4
    world.hp = math.max(0, world.hp - 16)
    if onToast then onToast("被锁潮巨蟹击中 -16 生命！可吃温州鱼丸/瓯柑回血，或引它撞东岸青石大坝！") end
    if world.hp <= 0 then
      -- 倒地回永昌祖宅安全区恢复，不丢道具
      world.hp = world.maxHp
      self:reset()
      return true
    end
  end

  local rx, ry = math.floor(self.x + 0.5), math.floor(self.y + 0.5)
  self.node.position = V(rx, ry)
  self.node.order = math.floor(10000 - ry)

  self.fxDraw:clear()
  S.pixel(self.fxDraw, -32, -8, 64, 12, 0x10202b, 100)
  if self.state == "stunned" then
    -- 破防青金眩晕光圈
    S.pixel(self.fxDraw, -26, 46, 52, 6, 0x5ef2e6, 220)
  elseif self.state == "charge" then
    S.pixel(self.fxDraw, -22, 46, 44, 5, 0xf2523d, 220)
  end
  if self.sprite then
    local col = self.hitFlash > 0 and 0xff9e8a or (self.state == "stunned" and 0xa8fff6 or 0xffffff)
    self.sprite.color3 = S.ink(col):toColor3()
  end
end

return BossRaid
