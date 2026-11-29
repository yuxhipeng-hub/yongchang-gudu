-- 《永昌古渡》主入口。主村与三张外区各用 80×65 的网格。
local Dora = require("Dora")
local json = require("json")
local S = require("scenery")
local Items = require("data.items")
local Coast = require("data.coastal_layout")
local Avatar = require("systems.avatar")
local Inventory = require("systems.inventory")
local World = require("systems.grid_world")
local Renderer = require("systems.world_renderer")
local SpriteLayer = require("systems.sprite_layer")
local LayeredWorld = require("systems.layered_world")
local PixelCharacter = require("systems.pixel_character")
local BossRaid = require("systems.boss_raid")
local Atmosphere = require("systems.atmosphere")
local Creator = require("ui.character_creator")
local HudUI = require("ui.hud_ui")

local Director, Keyboard, View, Audio, V = Dora.Director, Dora.Keyboard, Dora.View, Dora.Audio, Dora.Vec2

-- 播放田园轻柔背景音乐（CC0）
if Dora.Content:exist("assets/audio/music.mp3") then
  pcall(function() Audio:playStream("assets/audio/music.mp3", true, 0.28) end)
end

local function playSfx(name)
  local path = "assets/audio/" .. name
  if Dora.Content:exist(path) then
    pcall(function() Audio:play(path) end)
  end
end

local SAVE_PATH = Dora.Path(Dora.Content.writablePath, "yongchang-gudu-v5-village.json")
local LEGACY_SAVE_PATH = Dora.Path(Dora.Content.writablePath, "yongchang-gudu-v4.json")

local root = Dora.Node()
Director.ui:addChild(root)
Director.clearColor = S.ink(0x36829a)

-- 世界渲染根节点（带平滑相机跟随）
local worldRoot = Dora.Node()
worldRoot.order = 1
root:addChild(worldRoot)

local layeredWorld = LayeredWorld.new(worldRoot)
local spriteLayer = SpriteLayer.new(worldRoot, layeredWorld)
local atmosphere = Atmosphere.new(layeredWorld.l5_lighting, root)
local bossRaid = BossRaid.new(layeredWorld.l3_ysort)
local playerActor = PixelCharacter.new(layeredWorld.l3_ysort, 1)

-- 配置永昌古渡 2.5D 高台与正中青石宽阶梯高程（优先读取 r4_courtyard_data.lua 精确台地范围，杜绝平地脚底跳高！）
local SwData = require("data.sw_world_data")
local okR4Elev, R4Elev = pcall(require, "data.r4_courtyard_data")
local srcElev = (okR4Elev and type(R4Elev) == "table" and R4Elev.enabled and R4Elev.elevationZones) or SwData.elevationZones
local srcStair = (okR4Elev and type(R4Elev) == "table" and R4Elev.enabled and R4Elev.stairZones) or SwData.stairZones
local T = World.TILE
local elevZones, stairZones = {}, {}
if srcElev then
  for _, ez in ipairs(srcElev) do
    elevZones[#elevZones + 1] = {
      x1 = (ez.gx1 - 1) * T, y1 = (ez.gy1 - 1) * T,
      x2 = ez.gx2 * T, y2 = ez.gy2 * T, z = ez.z or 6,
    }
  end
else
  elevZones = { { x1 = 6 * T, y1 = 24 * T, x2 = 35 * T, y2 = 36 * T, z = 6 } }
end
if srcStair then
  for _, sz in ipairs(srcStair) do
    stairZones[#stairZones + 1] = {
      x1 = (sz.gx1 - 1) * T, y1 = (sz.gy1 - 1) * T,
      x2 = sz.gx2 * T, y2 = sz.gy2 * T,
      dir = sz.dir or "north_up", zLow = sz.zLow or 0, zHigh = sz.zHigh or 6,
    }
  end
else
  stairZones = { { x1 = 17.5 * T, y1 = 22 * T, x2 = 20.5 * T, y2 = 24 * T, dir = "north_up", zLow = 0, zHigh = 6 } }
end
local archZones = {}
local okVilElev, VilElev = pcall(require, "data.village_layout")
if okVilElev and type(VilElev) == "table" and VilElev.enabled then
  for _, br in ipairs(VilElev.bridges or {}) do
    local bx = br.cx * T
    local by = (65 - br.cy) * T
    archZones[#archZones + 1] = {
      x1 = bx - 98, x2 = bx + 98,
      y1 = by - 16, y2 = by + 20,
      zMax = 10.0, -- 严格匹配 224x128 青石拱桥 10px 拱顶爬升曲线！
    }
  end
end
local ExteriorScenery = require("data.exterior_scenery")
-- Walkable deck centerline sampled from the shared stone bridge sprite, in world pixels.
-- X is distance from the arch center. Y is height above the sprite anchor.
local stoneDeckProfile = {
  { 0, 10 }, { 34, 7 }, { 58, 1 }, { 76, -8 },
  { 91, -17 }, { 105, -34 }, { 112, -34 }, { 144, 0 },
}
local exteriorArchZones = {}
local exteriorElevZones = {}
local exteriorStairZones = {}
for _, zoneId in ipairs({ "harbor", "mountain" }) do
  local scZone = ExteriorScenery.zones[zoneId]
  local arches = {}
  for _, br in ipairs(scZone.bridges or {}) do
    local bx, by = World.tileCenter(br[1], br[2])
    arches[#arches + 1] = {
      x1 = bx - 144, x2 = bx + 144,
      y1 = by - 30, y2 = by + 36,
      centerY = by,
      deckProfile = stoneDeckProfile,
      taperBanks = zoneId == "mountain",
    }
  end
  for _, br in ipairs(scZone.bridgeKits or {}) do
    local bx, by = World.tileCenter(br.gx, br.gy)
    arches[#arches + 1] = {
      x1 = bx - 108, x2 = bx + 108,
      y1 = by - 24, y2 = by + 28,
      zMax = 11.0,
    }
  end
  exteriorArchZones[zoneId] = arches

  local ezList, szList = {}, {}
  for _, ez in ipairs(scZone.elevationZones or {}) do
    ezList[#ezList + 1] = {
      x1 = (ez.gx1 - 1) * T, y1 = (ez.gy1 - 1) * T,
      x2 = ez.gx2 * T, y2 = ez.gy2 * T, z = ez.z or 18,
    }
  end
  for _, sz in ipairs(scZone.stairZones or {}) do
    szList[#szList + 1] = {
      x1 = (sz.gx1 - 1) * T, y1 = (sz.gy1 - 1) * T,
      x2 = sz.gx2 * T, y2 = sz.gy2 * T,
      dir = sz.dir or "north_up", zLow = sz.zLow or 0, zHigh = sz.zHigh or 18,
    }
  end
  exteriorElevZones[zoneId] = ezList
  exteriorStairZones[zoneId] = szList
end
layeredWorld:setElevationZones(elevZones, stairZones, archZones)
local groundDraw = S.draw(worldRoot, 12)
local overlayDraw = S.draw(worldRoot, 15)
local entityDraw = S.draw(worldRoot, 25)
local rainDraw = S.draw(root, 12)
local doorwayFade = S.draw(root, 60)

local world = World.new()
local hud = HudUI.new(root)

local inv = Inventory.new(function(itemId)
  local def = Items.get(itemId)
  if def and def.codex and not world.codex[itemId] then
    world.codex[itemId] = true
    hud:say("新词条已刻入《瓯越风物记》：" .. def.name .. "！", 3.0)
  end
end)

local player = {
  app = Avatar.defaultAppearance(),
  x = 0,
  y = 0,
  dir = "down",
  walkPhase = 0,
  swing = 0,
  hopTimer = 0,
  emoteIdx = 0,
  heldTool = nil,
}

local camX, camY = 0, 0
-- 星露谷多档视角缩放：1.0x(全村俯瞰) / 1.5x(宽广田园) / 2.0x(星露谷标准·默认零闪影) / 2.5x(中近景) / 3.0x(精细特写·零闪影)
local ZOOM_STEPS = { 1.0, 1.5, 2.0, 2.5, 3.0 }
local DEFAULT_ZOOM_IDX = 3 -- 默认 2.0x：严格贴合星露谷 2K 100% 正常视野 (40×23格)，且为纯整数倍率零闪影！
local zoomIdx = DEFAULT_ZOOM_IDX
local camZoom = ZOOM_STEPS[zoomIdx]
local now = 0
local started = false
local doorCooldown = 0
local roomTransition
local FADE_OUT, FADE_IN = 0.20, 0.28
local prayerDuration = 1.3
local prayerRemaining = 0

local function placeAtTile(gx, gy)
  player.x, player.y = World.tileCenter(gx, gy)
  camX, camY = player.x, player.y
end

local function teleportTo(zoneId, spawnOverride)
  if not world.zones[zoneId] then return end
  if bossRaid.active and zoneId ~= world.zoneId then bossRaid:reset() end
  world.zoneId = zoneId
  if exteriorArchZones[zoneId] then
    layeredWorld:setElevationZones(exteriorElevZones[zoneId] or {}, exteriorStairZones[zoneId] or {}, exteriorArchZones[zoneId])
  elseif zoneId == "home" then
    layeredWorld:setElevationZones(elevZones, stairZones, archZones)
  else
    layeredWorld:setElevationZones({}, {}, {})
  end
  doorCooldown = 0.45
  prayerRemaining = 0
  player.dir = zoneId == "temple_interior" and "up" or player.dir
  local backgrounds = {
    house_interior = 0x1f2630, barn_interior = 0x1f2630,
    temple_interior = 0x24211f,
    mountain = 0x30474d, harbor = 0x234853, beach = 0x283c49,
  }
  Director.clearColor = S.ink(backgrounds[zoneId] or 0x36829a)
  local z = world:current()
  local sp = spawnOverride or z.spawn
  placeAtTile(sp[1], sp[2])
  spriteLayer:markDirty()
  hud:say("已抵达：" .. z.name, 2.2)
end

local function saveGame()
  local payload = {
    version = 2,
    app = player.app,
    day = world.day,
    money = world.money,
    hp = world.hp,
    maxHp = world.maxHp,
    stamina = world.stamina,
    waterCan = world.waterCan,
    shelterLevel = world.shelterLevel,
    lighthouseLevel = world.lighthouseLevel,
    bossDefeats = world.bossDefeats,
    coast = world:serializeCoast(),
    story = world.story,
    codex = world.codex,
    storage = world.storage,
    zoomIdx = zoomIdx,
    inventory = inv:serialize(),
    homeGrid = world:serializeHomeGrid(),
  }
  Dora.Content:save(SAVE_PATH, json.encode(payload))
end

local function crossDoor(zoneId, spawn, saveOnArrival)
  if roomTransition or doorCooldown > 0 then return end
  roomTransition = { zoneId = zoneId, spawn = spawn, save = saveOnArrival, elapsed = 0 }
  hud:setHint("")
end

local function updateRoomTransition(dt)
  doorwayFade:clear()
  local transition = roomTransition
  if not transition then return false end

  transition.elapsed = transition.elapsed + dt
  if not transition.arrived and transition.elapsed >= FADE_OUT then
    teleportTo(transition.zoneId, transition.spawn)
    player.dir = transition.spawn and "down" or "up"
    player.swing = 0
    if transition.save then saveGame() end
    transition.arrived = true
    transition.elapsed = FADE_OUT
    return true
  end
  if transition.elapsed >= FADE_OUT + FADE_IN then roomTransition = nil end
  return false
end

local function loadGame()
  local srcPath = Dora.Content:exist(SAVE_PATH) and SAVE_PATH or (Dora.Content:exist(LEGACY_SAVE_PATH) and LEGACY_SAVE_PATH or nil)
  if not srcPath then return false end
  local ok, data = pcall(json.decode, Dora.Content:load(srcPath))
  if not ok or type(data) ~= "table" or data.version ~= 2 then return false end
  player.app = data.app or Avatar.defaultAppearance()
  world.day = tonumber(data.day) or 1
  world.money = tonumber(data.money) or 150
  world.shelterLevel = tonumber(data.shelterLevel) or 1
  world.lighthouseLevel = tonumber(data.lighthouseLevel) or 1
  world.bossDefeats = tonumber(data.bossDefeats) or 0
  world:loadCoast(data.coast)
  if type(data.story) == "table" then world.story = data.story end
  world.maxHp = tonumber(data.maxHp) or (100 + (world.shelterLevel - 1) * 25)
  world.hp = tonumber(data.hp) or world.maxHp
  world.stamina = tonumber(data.stamina) or 100
  world.waterCan = math.max(0, math.min(world.maxWaterCan, tonumber(data.waterCan) or world.maxWaterCan))
  world.codex = type(data.codex) == "table" and data.codex or {}
  world.storage = type(data.storage) == "table" and data.storage or {}
  if tonumber(data.zoomIdx) then
    zoomIdx = math.max(1, math.min(#ZOOM_STEPS, math.floor(tonumber(data.zoomIdx))))
  end
  inv:load(data.inventory)
  if srcPath == SAVE_PATH then
    world:loadHomeGrid(data.homeGrid)
  else
    -- 从旧版海岸图平滑迁移到新版温州水乡古村：保留角色/背包/铜钱，清空旧海岸残余网格物件！
    saveGame()
  end
  teleportTo("home")
  return true
end

local function startNewGame(appearance)
  world = World.new()
  player.app = appearance or Avatar.defaultAppearance()
  inv.slots = {}
  inv.selected = 1

  -- 1..5 快捷栏固定发齐温州五大工具
  inv:add("tool_hoe", 1)
  inv:add("tool_can", 1)
  inv:add("tool_rake", 1)
  inv:add("tool_axe", 1)
  inv:add("tool_hammer", 1)

  -- 基础起步物资（马上可种可建！）
  inv:add("seed_ougan", 4)
  inv:add("blk_stone_road", 6)
  inv:add("blk_wave_wall", 2)
  inv:add("mat_wood", 10)
  inv:add("mat_stone", 10)

  -- 发放创角选择的开局行囊礼包
  local kit = Avatar.PRESETS.starterKits[player.app.starterKit or 1]
  if kit then
    for _, pair in ipairs(kit.items or {}) do
      inv:add(pair[1], pair[2])
    end
    if kit.bonusMoney then
      world.money = world.money + kit.bonusMoney
    end
  end

  teleportTo("home")
  started = true
  worldRoot.visible = true
  hud.root.visible = true
  saveGame()
  hud:say("欢迎回到永昌古渡，" .. player.app.name .. "！向上走青石阶穿过门楼进高台合院，按 B 背包 / C 合成 / F5 重新捏脸。", 4.8)
end

local creator = Creator.new(root, function(app)
  startNewGame(app)
end)

-- 默认先看有没有已存档的温州角色；若无存档则展示开局星露谷捏脸界面！
if loadGame() then
  started = true
  creator:setVisible(false)
  worldRoot.visible = true
  hud.root.visible = true
  hud:say("已读取存档：" .. (player.app.name or "阿渡") .. " 的永昌古渡（按 F5 可重新创建角色）", 3.5)
else
  started = false
  creator:setVisible(true)
  worldRoot.visible = false
  hud.root.visible = false
end

local viewW, viewH = 0, 0
local function applyZoomFromIdx(announce)
  local baseZoom = ZOOM_STEPS[zoomIdx] or 2.0
  camZoom = (viewH >= 2000) and (baseZoom + 1.0) or baseZoom
  if announce then
    local isInt = (math.abs(camZoom - math.floor(camZoom + 0.5)) < 0.01)
    local tag = isInt and "（整数像素 · 零闪影）" or ""
    hud:say(string.format("视野缩放：%.1fx %s  |  点右上 [-]/[+] 或按 [-]/[=] / Ctrl+滚轮调节", camZoom, tag), 2.0)
  end
end

local function stepZoom(delta)
  local nextIdx = math.max(1, math.min(#ZOOM_STEPS, zoomIdx + delta))
  if nextIdx ~= zoomIdx then
    zoomIdx = nextIdx
    applyZoomFromIdx(true)
    if started then saveGame() end
  else
    applyZoomFromIdx(true)
  end
end

local function resetZoom()
  zoomIdx = DEFAULT_ZOOM_IDX
  applyZoomFromIdx(true)
  if started then saveGame() end
end

local function updateViewport(w, h)
  if w <= 0 or h <= 0 or (w == viewW and h == viewH) then return end
  viewW, viewH = w, h
  applyZoomFromIdx(false)
  creator:layout(w, h, 1)
  hud:layout(w, h)
end

updateViewport(View.size.width, View.size.height)

local leftWas = false
local rightWas = false

local function screenToWorld(mx, my)
  return camX + mx / camZoom, camY + my / camZoom
end

local function findNearestPortal(px, py)
  local z = world:current()
  local gx, gy = World.worldToTile(px, py)
  for _, p in ipairs(z.portals or {}) do
    if p.walkWidth then
      local x, y = World.tileCenter(p.gx, p.gy)
      if math.abs(px - x) <= p.walkWidth and math.abs(py - y) <= p.r * World.TILE then
        return p
      end
    else
      local dx, dy = gx - p.gx, gy - p.gy
      if dx * dx + dy * dy <= (p.r or 1.8) ^ 2 then
        return p
      end
    end
  end
  return nil
end

local function coastHint(gx, gy, repaired, total)
  local fort = Coast.map.fort
  for _, gate in ipairs(Coast.map.gates) do
    if math.abs(gx - gate.x) <= 2 and math.abs(gy - gate.y) <= 2 then
      return gate.name .. " · 沿门洞步行进出永昌堡"
    end
  end
  if gx > fort.west and gx < fort.east and gy > fort.south and gy < fort.north then
    return "永昌堡内 · 上河西巷访右司马第 · 下河沿岸可到东昌桥与御史巷"
  end
  if math.abs(gx - Coast.altar[1]) <= 1 and math.abs(gy - Coast.altar[2]) <= 1 then
    return "引潮礁坛 · 带 1 盏引潮海盐灯，按 E 召唤锁潮巨蟹"
  end
  local tide = world:isLowTide() and "远礁已露出 · 赶海窗口" or "东侧远礁逢第 5 日开放"
  return "海塘 " .. repaired .. "/" .. total .. " 段 · 橙框可修堤 · " .. tide
end

local function findPrayerCushion(z, px, py)
  local nearest, best = nil, 36 * 36
  for _, cushion in ipairs(z.prayerCushions or {}) do
    local x, y = World.tileCenter(cushion[1], cushion[2])
    local distance = (px - x)^2 + (py - y)^2
    if distance < best then nearest, best = cushion, distance end
  end
  return nearest
end

local function findNearestNpc(px, py)
  local z = world:current()
  local gx, gy = World.worldToTile(px, py)
  for _, npc in ipairs(z.npcs or {}) do
    local dx, dy = gx - npc.gx, gy - npc.gy
    if dx * dx + dy * dy <= 4.2 then
      return npc
    end
  end
  return nil
end

local function nearHouseDoor(px, py)
  local z = world:current()
  if z.id ~= "home" or not z.house then return false end
  local gx, gy = World.worldToTile(px, py)
  return math.abs(gx - z.house.doorX) <= 1 and math.abs(gy - z.house.doorY) <= 1
end

local function nearBarnDoor(px, py)
  local z = world:current()
  if z.id ~= "home" or not z.barn then return false end
  local gx, gy = World.worldToTile(px, py)
  return math.abs(gx - z.barn.doorX) <= 1 and math.abs(gy - z.barn.doorY) <= 1
end

local function nearIndoorBed(px, py)
  local z = world:current()
  if z.id ~= "house_interior" or not z.bed then return false end
  local gx, gy = World.worldToTile(px, py)
  return math.abs(gx - z.bed.gx) <= 1 and math.abs(gy - z.bed.gy) <= 1
end

local NUM_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9" }

root:schedule(function(dt)
  dt = math.min(dt, 0.05)
  now = now + dt
  if doorCooldown > 0 then doorCooldown = math.max(0, doorCooldown - dt) end
  updateViewport(View.size.width, View.size.height)

  local leftDown = Dora.Mouse.leftButtonPressed
  local leftClick = leftDown and not leftWas
  leftWas = leftDown

  local okR, rightDown = pcall(function() return Dora.Mouse.rightButtonPressed end)
  rightDown = okR and rightDown or false
  local rightClick = rightDown and not rightWas
  rightWas = rightDown

  local cursor, visual = Dora.Mouse.position, Dora.App.visualSize
  local mx, my = nil, nil
  if visual.width > 0 and visual.height > 0 then
    mx = viewW * (cursor.x / visual.width - 0.5)
    my = viewH * (0.5 - cursor.y / visual.height)
  end

  -- 1. 处于开局捏人界面
  if not started then
    creator:update(dt, mx, my, leftClick)
    return false
  end

  local arrivedThroughDoor = updateRoomTransition(dt)
  -- 门槛转场期间由场景控制相机和输入。
  if not roomTransition and Keyboard:isKeyDown("F5") then
    hud:closeModal()
    started = false
    worldRoot.visible = false
    hud.root.visible = false
    creator:setVisible(true)
    return false
  elseif not roomTransition and Keyboard:isKeyDown("F6") then
    local s = spriteLayer:cycleSeason()
    if s then
      hud:say("四季更替预览：" .. s.name .. "（按 F6 继续切换）", 2.6)
    end
  elseif not roomTransition and Keyboard:isKeyDown("F7") then
    local m = atmosphere:cycleMode()
    if m then
      hud:say("光影氛围切换：" .. m.name .. "（按 F7 继续切换）", 2.6)
    end
  elseif not roomTransition and not hud.modal and Keyboard:isKeyDown("T") then
    local playerEmotes = { "happy", "music", "heart", "sparkle", "lantern" }
    player.emoteIdx = (player.emoteIdx % #playerEmotes) + 1
    player.hopTimer = 0.34
    spriteLayer:showEmote(player, playerEmotes[player.emoteIdx], 2.1, 38)
    local greeted = spriteLayer:greetNearbyNpcs(player.x, player.y, 175)
    playSfx("plant.wav")
    if greeted > 0 then
      hud:say("你欢快地挥手打招呼，附近 " .. greeted .. " 位街坊笑着回应了你！", 2.4)
    end
  elseif not roomTransition and (Keyboard:isKeyDown("[") or Keyboard:isKeyDown("-")) then
    stepZoom(-1)
  elseif not roomTransition and (Keyboard:isKeyDown("]") or Keyboard:isKeyDown("=")) then
    stepZoom(1)
  elseif not roomTransition and Keyboard:isKeyDown("0") then
    resetZoom()
  end

  -- 2. 弹窗快捷键切换
  if not roomTransition then
    if Keyboard:isKeyDown("B") or Keyboard:isKeyDown("Tab") then
      hud:toggleModal("backpack")
    elseif Keyboard:isKeyDown("C") then
      hud:toggleModal("craft")
    elseif Keyboard:isKeyDown("M") then
      hud:toggleModal("map")
    elseif Keyboard:isKeyDown("K") then
      hud:toggleModal("codex")
    elseif Keyboard:isKeyDown("Escape") and hud.modal then
      hud:closeModal()
    end
  end

  -- 3. 快捷栏数字键 1-9 & 滚轮切换（按住 Ctrl + 滚轮调节视角缩放！）
  if not hud.modal and not roomTransition then
    for i, key in ipairs(NUM_KEYS) do
      if Keyboard:isKeyDown(key) then inv:select(i) end
    end
    local wheel = Dora.Mouse.wheel.y
    if wheel and wheel ~= 0 then
      local ctrlDown = Keyboard:isKeyPressed("LCtrl") or Keyboard:isKeyPressed("RCtrl")
      if ctrlDown then
        stepZoom(wheel > 0 and 1 or -1)
      else
        inv:stepSelect(wheel > 0 and -1 or 1)
      end
    end
  end

  -- 4. 更新 HUD 与弹窗交互
  local uiConsumed = hud:update(dt, world, inv, player.app, mx, my, leftClick and not roomTransition, {
    boss = bossRaid,
    zoom = { value = camZoom, step = stepZoom, reset = resetZoom },
    teleport = function(targetZone)
      teleportTo(targetZone)
      saveGame()
    end,
  })

  world:updateWorkshops(dt)
  if player.swing > 0 then
    player.swing = math.max(0, player.swing - dt * 4.5)
  end

  local z = world:current()
  local playerGx, playerGy = World.worldToTile(player.x, player.y)

  -- 5. 角色移动与碰撞（弹窗打开时暂停角色移动）
  if not hud.modal and not roomTransition then
    local dx = (Keyboard:isKeyPressed("D") and 1 or 0) - (Keyboard:isKeyPressed("A") and 1 or 0)
    local dy = (Keyboard:isKeyPressed("W") and 1 or 0) - (Keyboard:isKeyPressed("S") and 1 or 0)
    if dx ~= 0 or dy ~= 0 then prayerRemaining = 0 end
    prayerRemaining = math.max(0, prayerRemaining - dt)
    if dx ~= 0 or dy ~= 0 then
      local len = math.sqrt(dx * dx + dy * dy)
      -- 真正的 8 方向平滑朝向（支持斜向 3/4 走路动作，彻底告别斜走硬锁单向！）
      if dx ~= 0 and dy ~= 0 then
        if dy < 0 then
          player.dir = (dx < 0) and "down_left" or "down_right"
        else
          player.dir = (dx < 0) and "up_left" or "up_right"
        end
      elseif dx ~= 0 then
        player.dir = dx > 0 and "right" or "left"
      else
        player.dir = dy > 0 and "up" or "down"
      end
      dx, dy = dx / len, dy / len
      local speed = 122 * world:speedFactorAt(player.x, player.y)
      if z.id == "home" then
        local ezNow = layeredWorld:elevationAt(player.x, player.y)
        if ezNow > 0.2 and ezNow < 11.8 then
          -- 星露谷式台阶坡度手感：上阶略稳重(0.86x)、下阶轻快(1.06x)
          speed = speed * (dy > 0.2 and 0.86 or (dy < -0.2 and 1.06 or 0.94))
        end
      end
      local distance = speed * dt
      local steps = math.max(1, math.ceil(distance / 5))
      for step = 1, steps do
        local nx, ny = player.x + dx * distance / steps, player.y + dy * distance / steps
        if world:isWalkable(nx, player.y) then player.x = nx end
        if world:isWalkable(player.x, ny) then player.y = ny end
      end
      player.walkPhase = player.walkPhase + dt * 1.15
    end
    playerGx, playerGy = World.worldToTile(player.x, player.y)

    -- 附近交互提示与按 E 交互（支持星露谷式直接推门进入正屋/侧仓两个独立室内房间 + 室内上床休息！）
    local nearDoor = nearHouseDoor(player.x, player.y)
    local nearBarn = nearBarnDoor(player.x, player.y)
    local nearBed = nearIndoorBed(player.x, player.y)
    local nearPortal = findNearestPortal(player.x, player.y)
    local nearFerry = nearPortal and nearPortal.ferry
    local prayerCushion = z.prayerCushions and findPrayerCushion(z, player.x, player.y)
    local nearNpc = findNearestNpc(player.x, player.y)
    local sceneHint = world:nearSceneLandmark(playerGx, playerGy)
    local nearAnimal = (z.id == "home" and spriteLayer.livestock) and spriteLayer.livestock:findNearest(player.x, player.y, 56) or nil
    local repairedSlots, totalSlots = 0, 0
    if z.id == "beach" then
      repairedSlots, totalSlots = world:seawallProgress()
    end
    if nearBed then
      hud:setHint("按 E 上床休息存档过夜  |  按 U 升级庇护所（当前 Lv." .. world.shelterLevel .. "）")
    elseif nearDoor then
      hud:setHint("按 E 或直走门槛进入【永昌祖宅 · 正屋室内】  |  按 U 升级庇护所（Lv." .. world.shelterLevel .. "）")
    elseif nearBarn then
      hud:setHint("按 E 或直走门槛进入【永昌祖宅 · 侧仓室内】")
    elseif nearFerry then
      hud:setHint("按 E 与乌篷船互动 · 选择目的地")
    elseif nearNpc then
      hud:setHint("按 E 与【" .. nearNpc.name .. " · " .. nearNpc.role .. "】" .. (nearNpc.shop and "交易/卖货" or "交谈"))
    elseif nearAnimal then
      local actTxt = nearAnimal.hasProduct and ("照看并收取【" .. nearAnimal.cfg.productName .. "】") or "轻抚投喂"
      hud:setHint("按 E " .. actTxt .. "（" .. nearAnimal.cfg.name .. "）")
    elseif nearPortal then
      local prompt = nearPortal.walkWidth and "沿台阶走或按 E  " or "按 E  "
      hud:setHint(prompt .. nearPortal.label)
    elseif prayerCushion then
      hud:setHint(prayerRemaining > 0 and "正在礼佛" or "按 E 在蒲团上跪拜")
    elseif z.id == "temple_interior" then
      hud:setHint("大雄宝殿 · 靠近蒲团可礼佛 · 南侧台阶返回寺院")
    elseif sceneHint then
      hud:setHint(sceneHint)
    elseif z.id == "beach" then
      hud:setHint(coastHint(playerGx, playerGy, repairedSlots, totalSlots))
    elseif z.id == "mountain" then
      hud:setHint("瑶溪 · 南口土径可返程 · 西北通青石采场 · 沿石桥过溪")
    elseif z.id == "harbor" then
      hud:setHint("寺前街 · 河埠商行交易交单 · 过桥到东巷染坊 · 北侧拦街福广场")
    elseif z.id == "home" then
      hud:setHint("祖宅合院：正屋/侧仓推门进屋 · 西厢烧瓷蓝染打水 · 东南古榕可绕后透视 · [F6] 四季 · [[/]] 调视角")
    else
      hud:setHint("")
    end

    -- 星露谷式顺滑自动进出门（双房间独立门槛 + 冷却与偏南1格安全回点，绝不二次弹回！）
    if doorCooldown <= 0 then
      if z.id == "home" and z.house and playerGx == z.house.doorX and playerGy == z.house.doorY then
        playSfx("success.wav")
        crossDoor("house_interior")
      elseif z.id == "home" and z.barn and playerGx == z.barn.doorX and playerGy == z.barn.doorY then
        playSfx("success.wav")
        crossDoor("barn_interior")
      elseif z.id == "house_interior" and z.exitDoor and playerGy == z.exitDoor.gy and (playerGx == z.exitDoor.gx or playerGx == z.exitDoor.gx2) then
        playSfx("success.wav")
        crossDoor("home", { world.zones.home.house.entryGx, world.zones.home.house.entryGy })
      elseif z.id == "barn_interior" and z.exitDoor and playerGy == z.exitDoor.gy and (playerGx == z.exitDoor.gx or playerGx == z.exitDoor.gx2) then
        playSfx("success.wav")
        crossDoor("home", { world.zones.home.barn.entryGx, world.zones.home.barn.entryGy })
      end
    end

    if not roomTransition and Keyboard:isKeyDown("U") and (nearDoor or nearBed) then
      local msg = world:upgradeShelter(inv)
      spriteLayer:markDirty()
      saveGame()
      playSfx("success.wav")
      hud:say(msg, 4.2)
    end

    local walkThrough = false
    if nearPortal and nearPortal.walkWidth and doorCooldown <= 0 and dy * nearPortal.walkDirection > 0 then
      local doorX, doorY = World.tileCenter(nearPortal.gx, nearPortal.gy)
      walkThrough = math.abs(player.x - doorX) <= nearPortal.walkWidth
        and (player.y - doorY) * nearPortal.walkDirection >= 0
    end
    if not roomTransition and (walkThrough or Keyboard:isKeyDown("E")) then
      if prayerCushion then
        if prayerRemaining <= 0 then
          player.x, player.y = World.tileCenter(prayerCushion[1], prayerCushion[2])
          player.dir = "up"
          prayerRemaining = prayerDuration
          spriteLayer:showEmote(player, "sparkle", 2.2, 38)
          hud:say("你面向佛像，合掌一拜。", 2.2)
        end
      elseif nearBed then
        local report = world:sleepNextDay(inv)
        world.hp = world.maxHp
        if spriteLayer.livestock then spriteLayer.livestock:resetDailyProducts() end
        saveGame()
        spriteLayer:markDirty()
        playSfx("success.wav")
        hud:say(report, 4.5)
      elseif nearDoor then
        if doorCooldown <= 0 then
          playSfx("success.wav")
          crossDoor("house_interior")
        end
      elseif nearBarn then
        if doorCooldown <= 0 then
          playSfx("success.wav")
          crossDoor("barn_interior")
        end
      elseif nearFerry then
        hud:toggleModal("ferry")
      elseif nearNpc then
        player.hopTimer = 0.24
        spriteLayer:showEmote(player, nearNpc.shop and "sparkle" or "happy", 1.8, 38)
        spriteLayer:reactNpc(nearNpc.id, nearNpc.shop and "happy" or nil)
        if nearNpc.shop then
          hud:toggleModal("shop")
        else
          local txt = nearNpc.getSay and nearNpc.getSay(world) or nearNpc.say
          hud:say(nearNpc.name .. "：" .. txt, 4.8)
        end
      elseif nearAnimal and spriteLayer.livestock then
        local amsg, gotProd = spriteLayer.livestock:interactNearest(player.x, player.y, inv, world.day)
        if amsg then
          player.hopTimer = 0.28
          spriteLayer:showEmote(player, gotProd and "sparkle" or "heart", 2.0, 38)
          if gotProd then saveGame(); playSfx("success.wav") else playSfx("plant.wav") end
          hud:say(amsg, 3.6)
        end
      elseif nearPortal and nearPortal.room then
        crossDoor(nearPortal.to, nearPortal.spawn, true)
      elseif nearPortal then
        teleportTo(nearPortal.to, nearPortal.arrival == "road" and Coast.arrivalByRoad or nearPortal.spawn)
        z = world:current()
        playerGx, playerGy = World.worldToTile(player.x, player.y)
        saveGame()
      else
        local msg, changed = world:interactNearby(inv, playerGx, playerGy)
        if msg == "SUMMON_BOSS" then
          local offering = { { id = "item_summon_boss", count = 1 } }
          if not inv:hasAll(offering) then
            hud:say("礁坛需要引潮海盐灯×1。按 C，用粗海盐×2 与温州青石×2 合成。", 4.2)
          else
            local ok, warn = bossRaid:spawn(world)
            if ok then
              inv:consumeAll(offering)
              saveGame()
              playSfx("axe.mp3")
              hud:say(warn, 4.5)
            else
              hud:say("锁潮巨蟹已经在岸线现身。", 2.4)
            end
          end
        elseif msg then
          if changed then spriteLayer:markDirty(); saveGame(); playSfx("success.wav") end
          hud:say(msg, 3.2)
        end
      end
    end
  end

  -- 6. 鼠标网格悬停与左键操作 / 右键快速拆除
  local hoverGx, hoverGy = nil, nil
  local selectedItem = inv:selectedItem()
  player.heldTool = selectedItem and selectedItem.tool or nil
  local canPlace = false
  if mx and my and not hud.modal and not roomTransition then
    local wx, wy = screenToWorld(mx, my)
    hoverGx, hoverGy = World.worldToTile(wx, wy)
    if selectedItem and selectedItem.placeable then
      canPlace = world:canPlace(selectedItem, hoverGx, hoverGy, playerGx, playerGy, player.x, player.y)
    end
    if leftClick and not uiConsumed then
      player.swing = 1.0
      if bossRaid.active and math.sqrt((bossRaid.x - player.x)^2 + (bossRaid.y - player.y)^2) < 88 then
        local baseDmg = (selectedItem and selectedItem.tool == "hammer") and 28 or 18
        local bmsg, killed = bossRaid:damage(baseDmg, world, inv)
        playSfx(killed and "success.wav" or "axe.mp3")
        if killed then saveGame() end
        if bmsg then hud:say(bmsg, killed and 5.0 or 2.0) end
      else
        local msg, changed = world:useSelectedAt(inv, hoverGx, hoverGy, playerGx, playerGy, player.x, player.y)
        if msg then
          spriteLayer:markDirty()
          if z.id == "beach" and (canPlace or changed) then saveGame() end
          if selectedItem then
            if selectedItem.tool == "hoe" then playSfx("hoe.wav")
            elseif selectedItem.tool == "can" then playSfx("water.mp3")
            elseif selectedItem.tool == "axe" or selectedItem.tool == "hammer" then playSfx("axe.mp3")
            elseif selectedItem.kind == "seed" then playSfx("plant.wav")
            elseif selectedItem.placeable then playSfx("success.wav") end
          end
          hud:say(msg, 2.6)
        end
      end
    elseif rightClick and not uiConsumed then
      local msg, changed = world:recoverBuilding(inv, hoverGx, hoverGy, playerGx, playerGy)
      if changed then spriteLayer:markDirty(); saveGame() end
      if msg then hud:say(msg, 2.0) end
    end
  end

  -- 7. 零闪影 + 零震动像素相机：纯整数 camZoom + 1物理屏幕像素对齐（移动丝滑不跳格，且每个源像素恒为 NxN 整数物理块，彻底根除闪影！）
  local elevZ = layeredWorld:elevationAt(player.x, player.y)
  local mapW, mapH = z.w * World.TILE, z.h * World.TILE
  local westEdge = z.visualWest or 0
  local halfW, halfH = (viewW / camZoom) * 0.5, (viewH / camZoom) * 0.5
  local targetX = math.max(westEdge + halfW, math.min(mapW - halfW, player.x))
  local targetY = math.max(halfH, math.min(mapH - halfH, player.y + 10 + elevZ * 0.65))
  if mapW - westEdge < viewW / camZoom then targetX = (mapW + westEdge) * 0.5 end
  if mapH < viewH / camZoom then targetY = mapH * 0.5 end
  local lerp = arrivedThroughDoor and 1 or (1 - math.exp(-dt * 14))
  camX = camX + (targetX - camX) * lerp
  camY = camY + (targetY - camY) * lerp

  local halfFixX = (math.floor(viewW + 0.5) % 2) * 0.5
  local halfFixY = (math.floor(viewH + 0.5) % 2) * 0.5
  local scrCamX = math.floor(camX * camZoom + 0.5)
  local scrCamY = math.floor(camY * camZoom + 0.5)
  worldRoot.scaleX, worldRoot.scaleY = camZoom, camZoom
  worldRoot.position = V(-scrCamX + halfFixX, -scrCamY + halfFixY)

  -- 8. 渲染温州网格世界与台风斜雨氛围
  groundDraw:clear()
  overlayDraw:clear()
  entityDraw:clear()
  rainDraw:clear()

  if spriteLayer.dirty or spriteLayer.lastZone ~= z.id then
    spriteLayer:rebuild(z, world)
    atmosphere:rebindWorldParent(layeredWorld.l5_lighting)
    atmosphere:configure(z, world)
  end
  local windMult = world:isTyphoonDay() and 2.5 or (world:isTyphoonWarning() and 1.65 or 1.0)
  spriteLayer:update(dt, windMult, player.x, player.y)
  atmosphere:update(dt, player.x, player.y, camX, camY, viewW, viewH, windMult, world)
  local rescued = bossRaid:update(dt, world, player, function(m, changed)
    hud:say(m, 3.6)
    if changed then
      spriteLayer:markDirty()
      saveGame()
    end
  end)
  if rescued then
    teleportTo("home")
    saveGame()
    hud:say("你在永昌古渡醒来，已恢复生命。加固海塘后再战锁潮巨蟹。", 4.2)
    return false
  end
  playerActor:setTint(player.app and player.app.shirtColor or 1)
  local isMoving = not roomTransition and not hud.modal
    and (Keyboard:isKeyPressed("W") or Keyboard:isKeyPressed("S") or Keyboard:isKeyPressed("A") or Keyboard:isKeyPressed("D"))
  player.hopTimer = math.max(0, (player.hopTimer or 0) - dt)
  local playerHopY = player.hopTimer > 0 and math.floor(math.sin((player.hopTimer / 0.34) * math.pi) * 6 + 0.5) or 0
  local actorSortY = exteriorArchZones[z.id] and player.y or nil
  playerActor:update(dt, player.x, player.y + elevZ + playerHopY, player.dir, isMoving, player.swing, player.heldTool, camZoom, actorSortY or player.y)
  local bow = math.min(1, (prayerDuration - prayerRemaining) * 6, prayerRemaining * 6)
  playerActor.root.scaleY = 1 - 0.36 * bow
  layeredWorld:updateOcclusion(player.x, player.y, dt)
  local showCoastalRisk = z.id == "beach" and (world:isTyphoonWarning() or world:isTyphoonDay())
  local coastProtection = showCoastalRisk and world:coastProtection()
  Renderer.drawGround(groundDraw, z, now, coastProtection)
  Renderer.drawOverlays(overlayDraw, z, hoverGx, hoverGy, canPlace, selectedItem, playerGx, playerGy, now)
  Renderer.drawEntitiesSorted(entityDraw, z, player, now)

  if z.id ~= "temple_interior" and (world:isTyphoonDay() or world:isTyphoonWarning()) then
    local count = world:isTyphoonDay() and 75 or 28
    local alpha = world:isTyphoonDay() and 155 or 85
    if world:isTyphoonDay() then
      S.pixel(rainDraw, -viewW / 2, -viewH / 2, viewW, viewH, 0x0b1c2c, 65)
    end
    for i = 1, count do
      local rx = ((i * 137 + math.floor(now * 320)) % math.max(1, math.floor(viewW))) - viewW / 2
      local ry = viewH / 2 - ((i * 89 + math.floor(now * 680)) % math.max(1, math.floor(viewH)))
      S.line(rainDraw, rx, ry, rx - 8, ry - 20, 0.8, 0xb8dced, alpha)
    end
  end

  if roomTransition then
    local elapsed = roomTransition.elapsed
    local t = elapsed <= FADE_OUT and elapsed / FADE_OUT or 1 - (elapsed - FADE_OUT) / FADE_IN
    local opacity = math.floor(255 * t * t * (3 - 2 * t) + 0.5)
    S.pixel(doorwayFade, -viewW / 2 - 1, -viewH / 2 - 1, viewW + 2, viewH + 2, 0x151817, opacity)
  end

  return false
end)

package.loaded.__yg_dev = {
  world = world,
  player = player,
  worldRoot = worldRoot,
  hud = hud,
  spriteLayer = spriteLayer,
  atmosphere = atmosphere,
  teleport = teleportTo,
  setStarted = function(flag)
    started = flag and true or false
    creator:setVisible(not started)
    worldRoot.visible = started
    hud.root.visible = started
  end,
  setAtmosphere = function(modeId)
    return atmosphere:setMode(modeId)
  end,
  setSeason = function(seasonId)
    local s = spriteLayer.wind and spriteLayer.wind:setSeason(seasonId)
    if s and spriteLayer.flora then spriteLayer.flora:setSeason(s.id) end
    return s
  end,
}

print("[永昌古渡] ready")
