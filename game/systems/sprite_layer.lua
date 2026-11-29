-- 《永昌古渡》星露谷标准 Tiled (.tmx) 多图层 + 立体动态海面 + 独立室内房间 + Y-Sort 精修实体渲染层
local Dora = require("Dora")
local S = require("scenery")
local Items = require("data.items")
local SwData = require("data.sw_world_data")
local Exterior = require("data.exterior_scenery")
local World = require("systems.grid_world")
local PixelCharacter = require("systems.pixel_character")
local WindFoliage = require("systems.wind_foliage")
local InteractiveFlora = require("systems.interactive_flora")
local Livestock = require("systems.livestock")
local MountainWater = require("systems.mountain_water")
local Emotes = require("systems.emotes")
local V = Dora.Vec2

local SpriteLayer = {}
SpriteLayer.__index = SpriteLayer

function SpriteLayer.new(parent, layeredWorld)
  local self = setmetatable({
    layered = layeredWorld,
    groundNode = layeredWorld and layeredWorld.l2_terrain or Dora.Node(),
    objNode = layeredWorld and layeredWorld.l3_ysort or Dora.Node(),
    overhangNode = layeredWorld and layeredWorld.l4_overhang or Dora.Node(),
    wind = WindFoliage.new(layeredWorld and layeredWorld.l5_lighting or nil),
    flora = InteractiveFlora.new(layeredWorld and layeredWorld.l5_lighting or nil),
    emotes = Emotes.new(layeredWorld and layeredWorld.l5_lighting or nil),
    livestock = Livestock.new(
      layeredWorld and layeredWorld.l3_ysort or Dora.Node(),
      layeredWorld and layeredWorld.l5_lighting or nil
    ),
    sceneNodes = {},
    waterFrames = {},
    foamFrames = {},
    npcActors = {},
    clock = 0,
    waterClock = 0,
    waterIdx = 1,
    dirty = true,
    lastZone = nil,
  }, SpriteLayer)
  if not layeredWorld then
    self.groundNode.order = 10
    self.objNode.order = 20
    self.overhangNode.order = 30
    parent:addChild(self.groundNode)
    parent:addChild(self.objNode)
    parent:addChild(self.overhangNode)
  end
  return self
end

function SpriteLayer:addSceneObj(node)
  if not node then return nil end
  self.objNode:addChild(node)
  self.sceneNodes[#self.sceneNodes + 1] = node
  return node
end

function SpriteLayer:markDirty()
  self.dirty = true
end

local function makeTileNode(tmxPath, layers, order, scale)
  local tn = Dora.TileNode(tmxPath, layers)
  if not tn then return nil end
  tn.filter = "Point"
  local sc = scale or 2
  tn.scaleX, tn.scaleY = sc, sc
  tn.position = V(0, 0)
  tn.order = order or 0
  return tn
end

local function makeSpriteScale(path, x, y, scale, anchorX, anchorY, order, tintHex)
  if not Dora.Content:exist(path) then return nil end
  local sp = Dora.Sprite(path)
  if not sp then return nil end
  sp.filter = "Point"
  local ax = anchorX or 0.5
  local ay = anchorY or 0.0
  local sc = scale or 2
  sp.anchor = V(ax, ay)
  sp.scaleX = sc
  sp.scaleY = sc
  -- 严格整数像素边缘对齐（奇数尺寸配合 0.5 锚点补 0.5px，彻底消除 Point 采样亚像素闪烁！）
  local px = math.floor(x + 0.5)
  local py = math.floor(y + 0.5)
  if ax == 0.5 and (math.floor(sp.width * sc + 0.5) % 2 == 1) then px = px + 0.5 end
  if ay == 0.5 and (math.floor(sp.height * sc + 0.5) % 2 == 1) then py = py + 0.5 end
  sp.position = V(px, py)
  if tintHex then sp.color3 = S.ink(tintHex):toColor3() end
  if order then sp.order = order end
  return sp
end

local function addContactShadow(parent, path, x, y, width, depth)
  local shadow = makeSpriteScale(path, x, y, 1, 0.5, 0.5, 3)
  if shadow then
    shadow.scaleX = width / shadow.width
    shadow.scaleY = depth / shadow.height
    parent:addChild(shadow)
  end
end

local function addExterior(self, z, world)
  local scenery = Exterior.zones[z.id]
  local terrainFile = scenery.ground
    or ((scenery.terrainPrefix and (scenery.terrainPrefix .. (world:isLowTide() and "ebb" or "normal"))
        or Exterior.ground .. z.id) .. "_ground.png")
  local terrain = makeSpriteScale(terrainFile, 0, 0, 1, 0, 0, 0)
  assert(terrain and terrain.width == z.w * World.TILE and terrain.height == z.h * World.TILE,
    "Exterior terrain does not match the grid: " .. tostring(terrainFile))
  self.groundNode:addChild(terrain)
  if scenery.westernGround then
    local west = makeSpriteScale(scenery.westernGround, z.visualWest, 0, 1, 0, 0, 0)
    assert(west and west.width == -z.visualWest and west.height == terrain.height, "Invalid west boundary art")
    self.groundNode:addChild(west)
    for _, ridge in ipairs(scenery.westernRidges) do
      local sprite = makeSpriteScale(ridge[1], ridge[2], ridge[3], 1, 0, 0, 2)
      sprite.scaleX, sprite.scaleY = ridge[4] / sprite.width, ridge[5] / sprite.height
      sprite.opacity = ridge[6] or 1
      self.groundNode:addChild(sprite)
    end
  end
  if scenery.groundOverlay then
    local patch = scenery.groundOverlay
    local sprite = makeSpriteScale(patch[1], patch[2], patch[3], 1, 0, 0, 1)
    assert(sprite, "Missing terrain overlay for " .. terrainPath)
    self.groundNode:addChild(sprite)
  end
  if z.id == "mountain" then
    self.mountainWater = MountainWater.new(self.groundNode, z.h * World.TILE, scenery.waterfalls ~= nil)
  else
    local terrainPath = scenery.terrainPrefix and (scenery.terrainPrefix .. (world:isLowTide() and "ebb" or "normal"))
      or Exterior.ground .. z.id
    for f = 0, 7 do
      local frame = makeTileNode(terrainPath .. "_water.tmx", "Surface_" .. f, 1, 1)
      assert(frame, "Missing water animation for " .. terrainPath)
      frame.visible = f == 0
      if scenery.waterOpacity then frame.opacity = scenery.waterOpacity end
      self.groundNode:addChild(frame)
      self.waterFrames[f + 1] = frame
    end
  end
  -- 瑶溪 V22：三段式对齐动画瀑布帧（相位 0/1 无抖动循环 + 潭底白沫呼吸）
  self.v22Waterfalls = {}
  for idx, wf in ipairs(scenery.waterfalls or {}) do
    local x, y = World.tileCenter(wf.gx, wf.gy)
    local sprites = {}
    for fi, fpath in ipairs(wf.frames) do
      local sp = makeSpriteScale(fpath, x, y, 1, 0.5, 0.5, wf.order or 5)
      if sp then
        sp.visible = (fi == 1)
        self.groundNode:addChild(sp)
        sprites[#sprites + 1] = sp
      end
    end
    if #sprites > 0 then
      self.v22Waterfalls[#self.v22Waterfalls + 1] = {
        sprites = sprites, pulse = wf.pulse, phase = idx * 0.85, baseY = y,
      }
    end
  end
  -- 瑶溪 V22：岸边湿石融合补片
  for _, spPt in ipairs(scenery.shorePatches or {}) do
    local x, y = World.tileCenter(spPt[1], spPt[2])
    local sp = makeSpriteScale("assets/sw/yaoxi_v22/bridge/bridge_shore_patch.png", x, y, 1, 0.5, 0.5, 3)
    if sp then self.groundNode:addChild(sp) end
  end
  -- 瑶溪 V22：青石拱桥三段无缝过渡套件（桥影水纹 + 左右压岸石桥台 + 拱桥面 + 前景雕花栏杆）
  for _, br in ipairs(scenery.bridgeKits or {}) do
    local bx, by = World.tileCenter(br.gx, br.gy)
    local bdir = "assets/sw/yaoxi_v22/bridge/"
    local sh = makeSpriteScale(bdir .. "bridge_shadow.png", bx, by - 26, 1, 0.5, 0.5, 3)
    if sh then self.groundNode:addChild(sh) end
    local abL = makeSpriteScale(bdir .. "bridge_abut_l.png", bx - 140, by - 46, 1, 0.5, 0.0, 4)
    if abL then self.groundNode:addChild(abL) end
    local abR = makeSpriteScale(bdir .. "bridge_abut_r.png", bx + 140, by - 46, 1, 0.5, 0.0, 4)
    if abR then self.groundNode:addChild(abR) end
    local dk = makeSpriteScale(bdir .. "bridge_deck.png", bx, by - 58, 1, 0.5, 0.0, 5)
    if dk then self.groundNode:addChild(dk) end
    self:addSceneObj(makeSpriteScale(bdir .. "bridge_front_rail.png", bx, by - 58, 1, 0.5, 0.0, math.floor(10035 - by)))
  end
  -- 瑶溪 V22：统一 Hi-Bit 画风动态植物（trunk + WindFoliage 动态 canopy + 背后透视）
  for idx, tr in ipairs(scenery.v22Trees or {}) do
    local kind, gx, gy = tr[1], tr[2], tr[3]
    local x, y = World.tileCenter(gx, gy)
    local order = math.floor(10000 - y)
    local prefix = "assets/sw/yaoxi_v22/flora/" .. kind
    local isBamboo = kind:find("bamboo") ~= nil
    local isWillow = kind:find("willow") ~= nil
    local leafCol = kind:find("peach") and 0xffbfd4
      or (kind:find("tallow") and 0xe07b3c
      or (isBamboo and 0x8ad472 or nil))
    local spTrunk = self:addSceneObj(makeSpriteScale(prefix .. "_trunk.png", x, y, 1, 0.5, 0.0, order))
    if self.wind then
      local cg = self.wind:addSwaySprite(self.objNode, {
        texPath = prefix .. "_canopy.png", x = x, y = y, scale = 1.0,
        anchorX = 0.5, anchorY = 0.0, order = order + 1,
        cols = isBamboo and 4 or 6, rows = 5,
        ampX = isWillow and 3.0 or (isBamboo and 2.8 or 2.2),
        ampY = isWillow and 0.8 or 0.55,
        freq = isBamboo and 1.65 or (isWillow and 1.25 or 1.4),
        phase = idx * 0.83 + x * 0.01,
        isBamboo = isBamboo, isWillow = isWillow,
        emitLeaves = (idx % 2 == 0), leafColor = leafCol,
      })
      if cg and self.layered then
        self.layered:registerOverhangNode(spTrunk and { cg, spTrunk } or cg, {
          x1 = x - 44, y1 = y + 14, x2 = x + 44, y2 = y + 96, fade = 0.44,
        })
      end
    end
  end
  -- 瑶溪 V22：统一 Hi-Bit 动态地被草花（走过柔弯拨开 + 叶颤花瓣）
  for _, gf in ipairs(scenery.v22GroundFlora or {}) do
    local kind, gx, gy = gf[1], gf[2], gf[3]
    local x, y = World.tileCenter(gx, gy)
    local path = "assets/sw/yaoxi_v22/flora/" .. kind .. ".png"
    local petal = kind:find("camellia") and 0xf2687e
      or (kind:find("wildflower") and 0xfff8e8
      or (kind:find("calamus") and 0x76c470 or 0x62b462))
    if self.flora then
      self.flora:addCustomTuft(self.objNode, path, x, y, {
        windAmp = 1.0, maxBend = 3.0, radius = 20, petal = petal,
      })
    end
  end
  for _, wall in ipairs(scenery.walls or {}) do
    local order = math.floor(10000 - wall[4])
    local sprite = self:addSceneObj(makeSpriteScale(scenery.terrainPrefix .. wall[1], wall[2], wall[3], 1, 0, 0, order))
    local box = wall[5]
    if sprite and box and self.layered then
      self.layered:registerOverhangNode(sprite, { x1 = box[1], y1 = box[2], x2 = box[3], y2 = box[4], fade = box[5] })
    end
  end

  local FLORA_PATH_MAP = {
    ["flora_tall_grass.png"] = "tall_grass",
    ["flora_fern.png"] = "fern",
    ["flora_wildflower_white.png"] = "wf_white",
    ["flora_wildflower_blue.png"] = "wf_blue",
    ["flora_camellia.png"] = "camellia",
    ["flora_shrub.png"] = "shrub",
    ["flora_iris_reeds.png"] = "iris",
    ["flora_moss_fern_pebble.png"] = "moss_fern",
  }

  local function matchFloraKind(path)
    if not path then return nil end
    for suffix, kind in pairs(FLORA_PATH_MAP) do
      if path:sub(-#suffix) == suffix then return kind end
    end
    return nil
  end

  local function isWindPlantProp(path)
    if not path then return false, false end
    if path:find("fence") then return false, false end
    if path:find("bamboo") then return true, true end
    if path:find("pine") or path:find("blossom") or path:find("canopy") or path:find("willow") then
      return true, false
    end
    return false, false
  end

  for _, group in ipairs(scenery) do
    local isBambooGrp = group[1] and group[1]:find("bamboo") ~= nil
    for i = 2, #group do
      local x, y = World.tileCenter(group[i][1], group[i][2])
      if group.flat then
        if self.flora and group[1]:find("grass") then
          self.flora:addCustomTuft(self.groundNode, group[1], x, y - 10, {
            order = 2, windAmp = 0.75, maxBend = 2.4, radius = 18,
            tint = scenery.vegetationTint, petal = 0x86c970,
          })
        else
          local sprite = makeSpriteScale(group[1], x, y, 1, 0.5, 0.5, 2, scenery.vegetationTint)
          if sprite then self.groundNode:addChild(sprite) end
        end
      elseif self.wind and isBambooGrp then
        self.wind:addSwaySprite(self.objNode, {
          texPath = group[1], x = x, y = y - 8, scale = 1.0,
          anchorX = 0.5, anchorY = 0.0, order = math.floor(10000 - y),
          cols = 4, rows = 5, ampX = 2.5, ampY = 0.65,
          freq = 1.55, phase = i * 0.73,
          isBamboo = true, emitLeaves = (i % 3 == 0),
          leafColor = 0x8ad472, tint = scenery.vegetationTint,
        })
      else
        self:addSceneObj(makeSpriteScale(group[1], x, y - 8, 1, 0.5, 0, math.floor(10000 - y), scenery.vegetationTint))
      end
    end
  end
  for _, building in ipairs(scenery.buildings or {}) do
    local x, y = World.tileCenter(building[2], building[3])
    local prefix = "assets/sw/village/" .. building[1]
    local sill = Exterior.footprints[building[1]][2]
    local order = math.floor(10000 - (y + sill))
    local base = makeSpriteScale(prefix .. "_base.png", x, y, 1, 0.5, 0, order)
    self:addSceneObj(base)
    self:addSceneObj(makeSpriteScale(prefix .. "_roof.png", x, y, 1, 0.5, 0, order))
  end
  local village = "assets/sw/village/"
  for _, grove in ipairs(scenery.trees or {}) do
    local kind = grove[1]
    local prefix = village .. "wenzhou_" .. kind
    local isWillow = kind:find("willow") ~= nil
    local leafCol = kind:find("white_peach") and 0xfff8f2
      or (kind:find("peach") and 0xffbfd4
      or (kind:find("tallow") and 0xe07b3c
      or (kind:find("ougan") and 0xf2b544 or nil)))
    for i = 2, #grove do
      local x, y = World.tileCenter(grove[i][1], grove[i][2])
      local order = math.floor(10000 - y)
      if scenery.contactShadow then
        addContactShadow(self.groundNode, scenery.contactShadow, x + 10, y + 5, 57, 24)
      end
      local spTrunk = self:addSceneObj(makeSpriteScale(prefix .. "_trunk.png", x, y, 1, 0.5, 0, order, scenery.vegetationTint))
      if self.wind then
        local cg = self.wind:addSwaySprite(self.objNode, {
          texPath = prefix .. "_canopy.png", x = x, y = y, scale = 1.0,
          anchorX = 0.5, anchorY = 0.0, order = order + 1,
          cols = 6, rows = 5,
          ampX = isWillow and 3.0 or 2.2,
          ampY = isWillow and 0.85 or 0.55,
          freq = isWillow and 1.25 or 1.45,
          phase = i * 0.91 + x * 0.01,
          isWillow = isWillow,
          emitLeaves = (i % 2 == 0),
          leafColor = leafCol,
          tint = scenery.vegetationTint,
        })
        if cg and self.layered then
          self.layered:registerOverhangNode({ cg, spTrunk }, {
            x1 = x - 52, y1 = y + 18, x2 = x + 52, y2 = y + 112, fade = 0.44,
          })
        end
      else
        self:addSceneObj(makeSpriteScale(prefix .. "_canopy.png", x, y, 1, 0.5, 0, order + 1, scenery.vegetationTint))
      end
    end
  end
  for _, bridge in ipairs(scenery.bridges or {}) do
    local x, y = World.tileCenter(bridge[1], bridge[2])
    local deck = makeSpriteScale(scenery.bridgeDeck or (village .. "wenzhou_stone_bridge_h.png"), x, y, 1, 0.5, 0.5, 4)
    if deck then self.groundNode:addChild(deck) end
    self:addSceneObj(makeSpriteScale(scenery.bridgeFrontRail or (village .. "wenzhou_stone_bridge_h_front_rail.png"),
      x, y, 1, 0.5, 0.5, math.floor(10030 - y)))
  end
  for _, gl in ipairs(scenery.groundLandmarks or {}) do
    local x, y = World.tileCenter(gl[2], gl[3])
    local sp = makeSpriteScale(gl[1], x, y, 1, 0.5, 0, gl.order or 3, gl.tint or scenery.vegetationTint)
    if sp then
      self.groundNode:addChild(sp)
      if self.mountainWater and gl.waterMotion then
        self.mountainWater:addFoam(sp, gl.waterMotion)
      end
    end
  end
  self.harborBoats = {}
  for _, bt in ipairs(scenery.boats or {}) do
    local x, y = World.tileCenter(bt[2], bt[3])
    local sp = makeSpriteScale(bt[1], x, y, bt.scale or 1, 0.5, 0.5, 4)
    if sp then
      self.groundNode:addChild(sp)
      self.harborBoats[#self.harborBoats + 1] = { sp = sp, baseY = sp.position.y, phase = bt.phase or 0 }
    end
  end
  for _, st in ipairs(scenery.structures or {}) do
    local x, y = World.tileCenter(st.gx, st.gy)
    local order = math.floor(10000 - (y + (st.sill or 8)))
    local tint = st.tint or scenery.buildingTint
    local baseSp = makeSpriteScale(st.base, x, y, st.scale or 1, 0.5, 0, order, tint)
    if baseSp then self:addSceneObj(baseSp) end
    if baseSp and scenery.contactShadow then
      addContactShadow(self.groundNode, scenery.contactShadow, x + 9, y + 13, baseSp.width * baseSp.scaleX * 1.16, 55)
    end
    if st.roof then
      local isPlantRoof = st.swayRoof or (st.roof and st.roof:find("blossom") ~= nil)
      if isPlantRoof and self.wind then
        local fb = st.fadeBox
        local box = fb and { x1 = x + fb[1], y1 = y + fb[2], x2 = x + fb[3], y2 = y + fb[4], fade = fb[5] or 0.38 } or nil
        local cg = self.wind:addSwaySprite(self.overhangNode, {
          texPath = st.roof, x = x, y = y, scale = st.scale or 1.0,
          anchorX = 0.5, anchorY = 0.0, order = 8,
          cols = 6, rows = 5, ampX = 2.4, ampY = 0.65,
          freq = 1.45, emitLeaves = true,
          leafColor = st.leafColor or 0xfff8f0, tint = tint,
        })
        if cg and box and self.layered then
          self.layered:registerOverhangNode(baseSp and { cg, baseSp } or cg, box)
        end
      elseif self.layered then
        local fb = st.fadeBox
        local box = fb and { x1 = x + fb[1], y1 = y + fb[2], x2 = x + fb[3], y2 = y + fb[4], fade = fb[5] or 0.38 } or nil
        local roofWidth = st.scale and baseSp and baseSp.width * st.scale or nil
        local roof = self.layered:addOverhangSprite(st.roof, x, y, roofWidth, 0.0, box, baseSp and { baseSp } or nil)
        if roof and tint then roof.color3 = S.ink(tint):toColor3() end
      else
        local roofSp = makeSpriteScale(st.roof, x, y, st.scale or 1, 0.5, 0, 10, tint)
        if roofSp then self.overhangNode:addChild(roofSp) end
      end
    elseif baseSp and self.layered and st.fadeBox then
      local fb = st.fadeBox
      self.layered:registerOverhangNode(baseSp, {
        x1 = x + fb[1], y1 = y + fb[2], x2 = x + fb[3], y2 = y + fb[4], fade = fb[5],
      })
    end
    if st.glows and self.layered then
      for _, g in ipairs(st.glows) do
        self.layered:addWarmGlow(x + g[1], y + g[2], g[3] or 22, g[4] or 32)
      end
    end
  end
  for idx, pr in ipairs(scenery.props or {}) do
    local x, y = World.tileCenter(pr[2], pr[3])
    local order = math.floor(10000 - (y + (pr.sill or 6)))
    local floraKind = matchFloraKind(pr[1])
    local isWindProp, isBambooProp = isWindPlantProp(pr[1])
    if floraKind and self.flora then
      self.flora:addTuft(self.objNode, floraKind, x, y)
    elseif pr[1] and pr[1]:find("cliff_flower") and self.flora then
      self.flora:addCustomTuft(self.objNode, pr[1], x, y, {
        order = order, windAmp = 1.0, maxBend = 2.6, radius = 18,
        petal = pr[1]:find("pink") and 0xffb8cc or 0xfff8e8,
      })
    elseif isWindProp and self.wind then
      local cg = self.wind:addSwaySprite(self.objNode, {
        texPath = pr[1], x = x, y = y, scale = pr.scale or 1.0,
        flipX = pr.flipX, anchorX = 0.5, anchorY = 0.0, order = order,
        cols = isBambooProp and 4 or 6,
        rows = isBambooProp and 4 or 5,
        ampX = isBambooProp and 2.8 or 2.0,
        ampY = isBambooProp and 0.7 or 0.5,
        freq = isBambooProp and 1.65 or 1.3,
        phase = idx * 0.71 + x * 0.015,
        isBamboo = isBambooProp,
        emitLeaves = (idx % (isBambooProp and 5 or 2) == 0),
        leafColor = isBambooProp and 0x86d672 or nil,
        tint = pr.tint or scenery.propTint,
      })
      if cg and pr.fadeBox and self.layered then
        local fb = pr.fadeBox
        self.layered:registerOverhangNode(cg, {
          x1 = x + fb[1], y1 = y + fb[2], x2 = x + fb[3], y2 = y + fb[4], fade = fb[5] or 0.36,
        })
      end
    else
      local sp = makeSpriteScale(pr[1], x, y, pr.scale or 1, 0.5, 0, order, pr.tint or scenery.propTint)
      if sp then
        if pr.flipX then sp.scaleX = -sp.scaleX end
        self:addSceneObj(sp)
        if pr.fadeBox and self.layered then
          local fb = pr.fadeBox
          self.layered:registerOverhangNode(sp, {
            x1 = x + fb[1], y1 = y + fb[2], x2 = x + fb[3], y2 = y + fb[4], fade = fb[5] or 0.36,
          })
        end
      end
    end
  end
  for idx, bn in ipairs(scenery.banyans or {}) do
    local x, y = World.tileCenter(bn.gx, bn.gy)
    if bn.pit then
      local spPit = makeSpriteScale(bn.pit, x, y + 12, 1, 0.5, 0.5, 3)
      if spPit then self.groundNode:addChild(spPit) end
    end
    local spTrunk = makeSpriteScale(bn.trunk, x, y - 6, 1, 0.5, 0, math.floor(10000 - (y + 6)))
    if spTrunk then self:addSceneObj(spTrunk) end
    local canopyBox = { x1 = x - 102, y1 = y + 26, x2 = x + 102, y2 = y + 162, fade = 0.36 }
    if self.wind and self.layered then
      local cg = self.wind:addSwaySprite(self.overhangNode, {
        texPath = bn.canopy, x = x, y = y - 6, scale = 1.0,
        anchorX = 0.5, anchorY = 0.0, order = 6,
        cols = 8, rows = 6, ampX = 2.8, ampY = 0.75,
        freq = 1.35, phase = idx * 0.6,
        pinCenterBottom = true, emitLeaves = true,
      })
      if cg then self.layered:registerOverhangNode({ cg, spTrunk }, canopyBox) end
    elseif self.layered then
      self.layered:addOverhangSprite(bn.canopy, x, y - 6, nil, 0.0, canopyBox, spTrunk and { spTrunk } or nil)
    else
      local spCan = makeSpriteScale(bn.canopy, x, y - 6, 1, 0.5, 0, 12)
      if spCan then self.overhangNode:addChild(spCan) end
    end
  end
  if world.story.festival and scenery.festival then
    for _, site in ipairs(scenery.festival) do
      local x, y = World.tileCenter(site[1], site[2])
      self:addSceneObj(makeSpriteScale(Exterior.ground .. "festival_lantern.png", x, y,
        1, 0.5, 0, math.floor(10000 - y)))
      if self.layered then self.layered:addWarmGlow(x, y + 36, 22, 26) end
    end
  end
end

-- 星露谷 / PyDew 标准 16 邻域耕地自动拼接表
local function pickSoilKey(z, gx, gy)
  local function isTilled(x, y)
    local c = z.grid[y] and z.grid[y][x]
    return c and c.ground == "tilled"
  end
  local t = isTilled(gx, gy + 1)
  local b = isTilled(gx, gy - 1)
  local l = isTilled(gx - 1, gy)
  local r = isTilled(gx + 1, gy)
  if t and b and l and r then return "x" end
  if l and not (t or b or r) then return "r" end
  if r and not (t or b or l) then return "l" end
  if l and r and not (t or b) then return "lr" end
  if t and not (b or l or r) then return "b" end
  if b and not (t or l or r) then return "t" end
  if t and b and not (l or r) then return "tb" end
  if l and b and not (t or r) then return "tr" end
  if r and b and not (t or l) then return "tl" end
  if l and t and not (b or r) then return "br" end
  if r and t and not (b or l) then return "bl" end
  if t and b and r and not l then return "tbr" end
  if t and b and l and not r then return "tbl" end
  if l and r and t and not b then return "lrb" end
  if l and r and b and not t then return "lrt" end
  return "o"
end

function SpriteLayer:rebuild(z, world)
  self.world = world
  self.groundNode:removeAllChildren()
  for _, n in ipairs(self.sceneNodes) do
    if n and n.removeFromParent then pcall(function() n:removeFromParent() end) end
  end
  self.sceneNodes = {}
  self.overhangNode:removeAllChildren()
  if self.layered then
    self.layered.l5_lighting:removeAllChildren()
    self.layered.overhangItems = {}
  end
  if self.wind then
    self.wind:clear()
    self.wind.leafDraw = self.layered and S.draw(self.layered.l5_lighting, 5) or nil
  end
  if self.flora then
    self.flora:clear()
    self.flora.pDraw = self.layered and S.draw(self.layered.l5_lighting, 6) or nil
  end
  if self.emotes then
    self.emotes:rebind(self.layered and self.layered.l5_lighting or nil)
  end
  if self.livestock then
    self.livestock:clear()
  end
  self.waterFrames = {}
  self.foamFrames = {}
  self.v22Waterfalls = {}
  self.v22WfClock = 0
  self.v22WfIdx = 1
  self.mountainWater = nil
  self.waterIdx = 1
  self.waterClock = 0
  self.boatSprite, self.boatBaseY = nil, nil
  self.sampanSprite, self.sampanBaseY = nil, nil
  self.harborBoats = {}
  self.npcActors = {}
  self.dirty = false
  self.lastZone = z.id

  local T = World.TILE

  if z.id == "home" and Dora.Content:exist("assets/sw/maps/home.tmx") then
    local okVil, VillageLayout = pcall(require, "data.village_layout")
    local useVillage = okVil and type(VillageLayout) == "table" and VillageLayout.enabled and Dora.Content:exist("assets/sw/maps/village_world.tmx")
    self.boatSprite = nil
    self.boatBaseY = nil

    if useVillage then
      -- 【全新温州水乡古村落地皮 + 8 帧星露谷风格流动清溪水波】彻底取消右侧大海与所有旧实验块！
      local vg = makeTileNode("assets/sw/maps/village_world.tmx", "VillageGround", 2, 1)
      if vg then self.groundNode:addChild(vg) end
      for f = 0, 7 do
        local okW, vw = pcall(makeTileNode, "assets/sw/maps/village_world.tmx", "VillageWater_" .. f, 3, 1)
        if okW and vw then
          vw.visible = (f == 0)
          self.groundNode:addChild(vw)
          self.waterFrames[#self.waterFrames + 1] = vw
        end
      end

      -- 两座温州永昌堡地标青石拱桥（底座/桥面/北莲花栏杆在 L2 order=6；南侧雕花莲花栏杆挂入 L3 Y-Sort，角色从双栏杆之间真实穿行！）
      for _, br in ipairs(VillageLayout.bridges or {}) do
        local bx = math.floor(br.cx * T + 0.5)
        local by = math.floor((65 - br.cy) * T + 0.5)
        local spBr = makeSpriteScale("assets/sw/village/wenzhou_stone_bridge_h.png", bx, by, 1.0, 0.5, 0.5, 6)
        if spBr then self.groundNode:addChild(spBr) end
        if Dora.Content:exist("assets/sw/village/wenzhou_stone_bridge_h_front_rail.png") then
          -- 南栏杆位于桥面南沿 (by - 22)，用更低 Y 基准 (by - 30) 保证主角走在桥面 [by-14..by+18] 时恒在南栏杆之后、北栏杆之前！
          local spRail = makeSpriteScale("assets/sw/village/wenzhou_stone_bridge_h_front_rail.png", bx, by, 1.0, 0.5, 0.5, math.floor(10000 - (by - 30)))
          if spRail then self:addSceneObj(spRail) end
        end
      end

      -- 南岸永昌古渡大码头（青石河埠头 + 木桩大栈桥 + 宋韵飞檐古渡牌楼，主角可从牌楼下穿行登船！）
      if VillageLayout.ferry_dock and Dora.Content:exist("assets/sw/village/wenzhou_ferry_dock_base.png") then
        local dtx = math.floor(VillageLayout.ferry_dock.tx * T + 0.5)
        local dty = math.floor((65 - VillageLayout.ferry_dock.ty) * T + 0.5)
        local spDockBase = makeSpriteScale("assets/sw/village/wenzhou_ferry_dock_base.png", dtx, dty, 1.0, 0.5, 0.5, 6)
        if spDockBase then self.groundNode:addChild(spDockBase) end
        if self.layered and Dora.Content:exist("assets/sw/village/wenzhou_ferry_dock_roof.png") then
          self.layered:addOverhangSprite(
            "assets/sw/village/wenzhou_ferry_dock_roof.png",
            dtx, dty - 98, nil, 0.0,
            { x1 = dtx - 64, y1 = dty + 10, x2 = dtx + 64, y2 = dty + 96, fade = 0.42 },
            nil
          )
        end
        if self.layered then
          self.layered:addWarmGlow(dtx - 38, dty + 44, 22, 34)
          self.layered:addWarmGlow(dtx + 38, dty + 44, 22, 34)
        end
      end

      -- 南岸永昌古渡全新大乌篷渡船（随水波轻柔起伏！）
      self.sampanSprite = nil
      self.sampanBaseY = nil
      if VillageLayout.boat then
        local btx = math.floor(VillageLayout.boat.tx * T + 0.5)
        local bty = math.floor((65 - VillageLayout.boat.ty) * T + 0.5)
        local spBoat = makeSpriteScale("assets/sw/village/wenzhou_wupeng_boat.png", btx, bty, 1.0, 0.5, 0.5, 8)
        if spBoat then
          self.groundNode:addChild(spBoat)
          self.boatSprite = spBoat
          self.boatBaseY = spBoat.position.y
        end
      end
      -- 溪畔渔家小舴艋舟（停泊于渔村河湾随水轻摇！）
      if VillageLayout.sampan and Dora.Content:exist("assets/sw/village/wenzhou_fishing_sampan.png") then
        local stx = math.floor(VillageLayout.sampan.tx * T + 0.5)
        local sty = math.floor((65 - VillageLayout.sampan.ty) * T + 0.5)
        local spSam = makeSpriteScale("assets/sw/village/wenzhou_fishing_sampan.png", stx, sty, 1.0, 0.5, 0.5, 7)
        if spSam then
          self.groundNode:addChild(spSam)
          self.sampanSprite = spSam
          self.sampanBaseY = spSam.position.y
        end
      end

      -- 保留已验收的 V4 祖宅高地岩壁 + 6 级高清主石阶 + 院内石砖 (order=5)
      if Dora.Content:exist("assets/sw/maps/highland_v3.tmx") then
        local highlandV3 = makeTileNode("assets/sw/maps/highland_v3.tmx", "HighlandV3", 5, 1)
        if highlandV3 then self.groundNode:addChild(highlandV3) end
      end
    else
      for f = 0, 3 do
        local wf = makeTileNode("assets/sw/maps/home.tmx", "WaterAnim_" .. f, 0)
        if wf then
          wf.visible = (f == 0)
          self.groundNode:addChild(wf)
          self.waterFrames[f + 1] = wf
        end
        local ff = makeTileNode("assets/sw/maps/home.tmx", "ShoreFoam_" .. f, 1)
        if ff then
          ff.visible = (f == 0)
          self.groundNode:addChild(ff)
          self.foamFrames[f + 1] = ff
        end
      end
    end

    local hasCeladon32 = Dora.Content:exist("assets/sw/maps/home_celadon_32.tmx")
    if hasCeladon32 then
      if not useVillage then
        local coastBase = makeTileNode("assets/sw/maps/home.tmx", { "SandCoast", "GrassGround", "Cliffs_T1", "Cliffs_T2" }, 2, 2)
        if coastBase then self.groundNode:addChild(coastBase) end
        local celadonGrass = makeTileNode("assets/sw/maps/home_celadon_32.tmx", "CeladonGrassBase", 3, 1)
        if celadonGrass then self.groundNode:addChild(celadonGrass) end
        local restMap = makeTileNode("assets/sw/maps/home.tmx", { "Paths_Plaza", "Seawall_Pier", "Decor" }, 4, 2)
        if restMap then self.groundNode:addChild(restMap) end
        local sampleArt = makeTileNode("assets/sw/maps/home_celadon_32.tmx", { "SampleCliffsStairs", "SampleRoads", "SampleDecor" }, 5, 1)
        if sampleArt then self.groundNode:addChild(sampleArt) end
        if Dora.Content:exist("assets/sw/maps/highland_v3.tmx") then
          local highlandV3 = makeTileNode("assets/sw/maps/highland_v3.tmx", "HighlandV3", 5, 1)
          if highlandV3 then self.groundNode:addChild(highlandV3) end
        end
      end

      -- 西北后墙外前后错落竹林 (order=6，严格 1.0x 原生像素比例，接入 WindFoliage 随风摇曳且绝不产生非整数闪影！)
      if Dora.Content:exist("assets/sw/buildings_r5/r5_bamboo_tall.png") then
        local backWallY = math.floor((65 - 2.3) * T + 0.5)
        local bambooSpecs = {
          -- 后排较高竹冠（西北侧 tx=29.5..38.8）
          { "assets/sw/buildings_r5/r5_bamboo_tall.png", 30.0 * T, backWallY + 14, 1.0, 2.2 },
          { "assets/sw/buildings_r5/r5_bamboo_tall.png", 32.8 * T, backWallY + 18, 1.0, 2.5 },
          { "assets/sw/buildings_r5/r5_bamboo_tall.png", 36.2 * T, backWallY + 14, 1.0, 2.1 },
          { "assets/sw/buildings_r5/r5_bamboo_tall.png", 38.4 * T, backWallY + 10, 1.0, 1.9 },
          -- 前排交叠矮竹丛（与后排竹冠自然交叠，竹脚藏于后墙后）
          { "assets/sw/buildings_r5/r5_bamboo_low.png",  31.4 * T, backWallY + 4,  1.0, 1.6 },
          { "assets/sw/buildings_r5/r5_bamboo_low.png",  34.6 * T, backWallY + 6,  1.0, 1.8 },
          { "assets/sw/buildings_r5/r5_bamboo_low.png",  37.6 * T, backWallY + 2,  1.0, 1.5 },
        }
        for idx, b in ipairs(bambooSpecs) do
          if self.wind then
            self.wind:addSwaySprite(self.groundNode, {
              texPath = b[1], x = b[2], y = b[3], scale = b[4],
              anchorX = 0.5, anchorY = 0.0, order = 6,
              cols = 4, rows = 4, ampX = b[5], ampY = 0.45,
              freq = 1.65 + (idx % 3) * 0.14, phase = idx * 0.95,
              isBamboo = true,
            })
          else
            local spB = makeSpriteScale(b[1], b[2], b[3], b[4], 0.5, 0.0, 6)
            if spB then self.groundNode:addChild(spB) end
          end
        end
      end

      -- 院墙基层 (order=7，盖住墙后竹脚，清晰形成「竹林 → 后白墙 → 院内错缝石板」三层纵深！)
      local sampleWalls = makeTileNode("assets/sw/maps/home_celadon_32.tmx", "SampleWalls", 7, 1)
      if sampleWalls then self.groundNode:addChild(sampleWalls) end
      -- 前墙上段青瓦墙帽 (1.2x 人高前墙上檐挂入 L4 前景层，角色走近前墙内侧时自然被高墙遮挡！)
      local sampleWallsTop = makeTileNode("assets/sw/maps/home_celadon_32.tmx", "SampleWallsTop", 2, 1)
      if sampleWallsTop then self.overhangNode:addChild(sampleWallsTop) end
    else
      local terrainLayers = {
        "SandCoast", "GrassGround", "Cliffs_T1", "Cliffs_T2",
        "Paths_Plaza", "Seawall_Pier", "Decor",
      }
      local baseMap = makeTileNode("assets/sw/maps/home.tmx", terrainLayers, 2, 2)
      if baseMap then self.groundNode:addChild(baseMap) end
    end

    -- 2.5 【仅限旧版 54x40 地皮叠加层；80x65 灰盒阶段暂停加载旧坐标裁片，原 PNG 文件保留不动】
    if not SwData.layoutVersion then
      if Dora.Content:exist("assets/sw/round2_entrance_ground.png") then
        local plate = Dora.Sprite("assets/sw/round2_entrance_ground.png")
        if plate then
          plate.filter = "Point"
          plate.anchor = V(0, 0)
          plate.scaleX, plate.scaleY = 2, 2
          plate.position = V(5 * T, (40 - 26) * T)
          plate.order = 3
          self.groundNode:addChild(plate)
        end
      end

      if Dora.Content:exist("assets/sw/patch_stairs_lower_full.png") then
        local patch = Dora.Sprite("assets/sw/patch_stairs_lower_full.png")
        if patch then
          patch.filter = "Point"
          patch.anchor = V(0.5, 1.0)
          local sc = (3 * T) / 132.0
          patch.scaleX, patch.scaleY = sc, sc
          patch.position = V(math.floor(18.5 * T + 0.5), (40 - 18) * T)
          patch.order = 4
          self.groundNode:addChild(patch)
        end
      end
    end

    -- 2.6 & 3. 祖宅建筑实装（r5 优先单验五开间正屋与空间层次；其余院内建筑暂隐待下一轮放回）
    local okR4, R4Data = pcall(require, "data.r4_courtyard_data")
    local isR5Solo = okR4 and type(R4Data) == "table" and R4Data.r5SoloHouse and Dora.Content:exist("assets/sw/buildings_r5/r5_house_base.png")
    local hasR4Buildings = Dora.Content:exist("assets/sw/buildings_r4/r4_house_base.png")
    local hasR3Buildings = Dora.Content:exist("assets/sw/buildings/ancestral_house.png")
    if isR5Solo then
      -- 1) 五开间祖宅正屋（向北后移 1.5 格至 ty=6.5，腾出宽敞大气的宋韵前院；屋后 gy=62 仍留可绕行檐下通道！）
      --    门洞居中对齐 tx=43 (gx=44, gy=60) 与主石阶正中！
      local hx, hy = math.floor(43.5 * T + 0.5), (65 - 6.5) * T
      local spSh = makeSpriteScale("assets/sw/buildings_r5/r5_house_shadow.png", hx, hy + 4, 1.0, 0.5, 0.5, 8)
      if spSh then self.groundNode:addChild(spSh) end
      local spHouseBase = makeSpriteScale("assets/sw/buildings_r5/r5_house_base.png", hx, hy, 1.0, 0.5, 0.0, math.floor(10000 - hy))
      if spHouseBase then self:addSceneObj(spHouseBase) end
      if self.layered then
        self.layered:addOverhangSprite(
          "assets/sw/buildings_r5/r5_house_roof.png",
          hx, hy, nil, 0.0,
          { x1 = 37.5 * T, y1 = 60.6 * T, x2 = 49.5 * T, y2 = 63.5 * T, fade = 0.36 },
          { spHouseBase }
        )
      end

      -- 2) 西厢三开间手作工坊（严格 anchorY=0.0 整数像素对齐，消除移动时亚像素闪烁！）
      if R4Data.r6LeftCourtyard and Dora.Content:exist("assets/sw/buildings_r4/r4_workshop_base.png") then
        local wx, wy = math.floor(33.4 * T + 0.5), math.floor((65 - 6.0) * T - 2)
        local spWorkBase = makeSpriteScale("assets/sw/buildings_r4/r4_workshop_base.png", wx, wy, 1.0, 0.5, 0.0, math.floor(10000 - wy))
        if spWorkBase then self:addSceneObj(spWorkBase) end
        if self.layered then
          self.layered:addOverhangSprite(
            "assets/sw/buildings_r4/r4_workshop_roof.png",
            wx, wy, nil, 0.0,
            { x1 = 30.0 * T, y1 = 60.6 * T, x2 = 36.8 * T, y2 = 63.5 * T, fade = 0.36 },
            { spWorkBase }
          )
        end
      end

      -- 3) 东厢双开间宋韵侧仓（严格 anchorY=0.0 整数像素对齐！）
      if Dora.Content:exist("assets/sw/buildings_r4/r4_barn_base.png") then
        local bx, by = math.floor(53.6 * T + 0.5), math.floor((65 - 6.0) * T - 2)
        local spBarnBase = makeSpriteScale("assets/sw/buildings_r4/r4_barn_base.png", bx, by, 1.0, 0.5, 0.0, math.floor(10000 - by))
        if spBarnBase then self:addSceneObj(spBarnBase) end
        if self.layered then
          self.layered:addOverhangSprite(
            "assets/sw/buildings_r4/r4_barn_roof.png",
            bx, by, nil, 0.0,
            { x1 = 50.6 * T, y1 = 60.6 * T, x2 = 56.8 * T, y2 = 63.5 * T, fade = 0.36 },
            { spBarnBase }
          )
        end
      end

      -- 4) 东南庭院百年古榕树（全部件 1.0x 原生整数像素对齐，人物走到树后时整棵树同步透视淡出！）
      if Dora.Content:exist("assets/sw/buildings_r4/r4_banyan_canopy.png") then
        local txB, tyB = math.floor(52.7 * T + 0.5), math.floor((65 - 10.65) * T + 0.5)
        local spPit = makeSpriteScale("assets/sw/buildings_r4/r4_banyan_pit.png", txB, tyB + 8, 1.0, 0.5, 0.5, 8)
        if spPit then self.groundNode:addChild(spPit) end
        local spTrunk = makeSpriteScale("assets/sw/buildings_r4/r4_banyan_trunk.png", txB, tyB - 18, 1.0, 0.5, 0.0, math.floor(10000 - (tyB + 4)))
        if spTrunk then self:addSceneObj(spTrunk) end
        local canopyBox = { x1 = 49.0 * T, y1 = 54.9 * T, x2 = 56.4 * T, y2 = 60.0 * T, fade = 0.36 }
        if self.wind and self.layered then
          local canopyGrid = self.wind:addSwaySprite(self.overhangNode, {
            texPath = "assets/sw/buildings_r4/r4_banyan_canopy.png",
            x = txB, y = tyB - 18, scale = 1.0,
            anchorX = 0.5, anchorY = 0.0, order = 6,
            cols = 8, rows = 6, ampX = 3.2, ampY = 0.85,
            freq = 1.38, phase = 0.4,
            pinCenterBottom = true,
            emitLeaves = true,
          })
          if canopyGrid then
            self.layered:registerOverhangNode({ canopyGrid, spTrunk }, canopyBox)
          end
        elseif self.layered then
          self.layered:addOverhangSprite(
            "assets/sw/buildings_r4/r4_banyan_canopy.png",
            txB, tyB - 18, nil, 0.0, canopyBox,
            { spTrunk }
          )
        end
      end
      -- 5) 东岸水乡古村 4 栋统一宋韵村舍（全部支持整屋背后透视淡出！）+ 52 棵动态风吹树木（垂柳/香樟/瓯柑）+ 随风芦苇！
      if useVillage then
        for _, vb in ipairs(VillageLayout.buildings or {}) do
          local vbx = math.floor(vb.tx * T + 0.5)
          local vby = math.floor((65 - vb.ty) * T + 0.5)
          local spVB = makeSpriteScale(vb.base, vbx, vby, 1.0, 0.5, 0.0, math.floor(10000 - vby))
          if spVB then self:addSceneObj(spVB) end
          if self.layered and Dora.Content:exist(vb.roof) then
            local bw = (vb.block and (vb.block[3] - vb.block[1] + 1) * T * 0.55) or (3.0 * T)
            self.layered:addOverhangSprite(
              vb.roof, vbx, vby, nil, 0.0,
              { x1 = vbx - bw, y1 = vby + 1.6 * T, x2 = vbx + bw, y2 = vby + 4.8 * T, fade = 0.36 },
              { spVB }
            )
          end
        end

        -- 4 种干净像素温州本土树（香樟/重阳木/乌桕/瓯柑，古榕专留主屋院内！）：干冠分离风吹摇曳 + 整树背后透视！
        local treeCfg = {
          camphor   = { trunk = "assets/sw/village/wenzhou_camphor_trunk.png",   canopy = "assets/sw/village/wenzhou_camphor_canopy.png",   ampX = 1.6, ampY = 0.35, freq = 1.12, halfW = 46, topH = 100 },
          bischofia = { trunk = "assets/sw/village/wenzhou_bischofia_trunk.png", canopy = "assets/sw/village/wenzhou_bischofia_canopy.png", ampX = 1.7, ampY = 0.38, freq = 1.18, halfW = 44, topH = 106 },
          tallow    = { trunk = "assets/sw/village/wenzhou_tallow_trunk.png",    canopy = "assets/sw/village/wenzhou_tallow_canopy.png",    ampX = 1.9, ampY = 0.42, freq = 1.10, halfW = 44, topH = 96 },
          ougan     = { trunk = "assets/sw/village/wenzhou_ougan_trunk.png",     canopy = "assets/sw/village/wenzhou_ougan_canopy.png",     ampX = 1.4, ampY = 0.30, freq = 1.24, halfW = 34, topH = 84 },
        }
        for idx, tr in ipairs(VillageLayout.trees or {}) do
          local cfg = treeCfg[tr.kind]
          if cfg and Dora.Content:exist(cfg.trunk) then
            local txP = math.floor(tr.tx * T + 0.5)
            local tyP = math.floor((65 - tr.ty) * T + 0.5)
            local spTr = makeSpriteScale(cfg.trunk, txP, tyP, 1.0, 0.5, 0.0, math.floor(10000 - tyP))
            if spTr then self:addSceneObj(spTr) end
            if self.wind and self.layered then
              local cg = self.wind:addSwaySprite(self.overhangNode, {
                texPath = cfg.canopy,
                x = txP, y = tyP, scale = 1.0,
                anchorX = 0.5, anchorY = 0.0, order = 5,
                cols = 5, rows = 4, ampX = cfg.ampX, ampY = cfg.ampY,
                freq = cfg.freq + (idx % 4) * 0.06, phase = idx * 0.87,
                emitLeaves = (tr.kind == "tallow" and idx % 3 == 1),
              })
              if cg then
                self.layered:registerOverhangNode(
                  { cg, spTr },
                  { x1 = txP - cfg.halfW, y1 = tyP + 10, x2 = txP + cfg.halfW, y2 = tyP + cfg.topH, fade = 0.36 }
                )
              end
            end
          end
        end

        -- 河岸与小荷塘随风摇曳芦苇丛
        if self.wind and Dora.Content:exist("assets/sw/village/wenzhou_reeds.png") then
          for idx, rd in ipairs(VillageLayout.reeds or {}) do
            local rxP = math.floor(rd.tx * T + 0.5)
            local ryP = math.floor((65 - rd.ty) * T + 0.5)
            self.wind:addSwaySprite(self.groundNode, {
              texPath = "assets/sw/village/wenzhou_reeds.png",
              x = rxP, y = ryP, scale = 1.0,
              anchorX = 0.5, anchorY = 0.0, order = 7,
              cols = 3, rows = 3, ampX = 2.4, ampY = 0.4,
              freq = 1.85 + (idx % 3) * 0.16, phase = idx * 1.13,
              isBamboo = true,
            })
          end
        end

        -- 茶肆门前暖灯笼与渡口乌篷船头暖光
        if self.layered then
          local sx1, sy1 = World.tileCenter(69.5, 44.8)
          local sx2, sy2 = World.tileCenter(71.5, 44.8)
          self.layered:addWarmGlow(sx1, sy1, 20, 30)
          self.layered:addWarmGlow(sx2, sy2, 20, 30)
          local bxG, byG = World.tileCenter(45.5, 11.2)
          self.layered:addWarmGlow(bxG, byG, 18, 28)
        end

        -- 6) 温州生态可踩踏摆动花草 (186处) + 宋韵青石路灯/青苔溪石/缠藤竹篱笆/木路牌 (33处)！
        local okFl, VillageFlora = pcall(require, "data.village_flora")
        if okFl and type(VillageFlora) == "table" then
          if self.flora then
            for _, fl in ipairs(VillageFlora.flora or {}) do
              local gx = math.floor(fl.tx) + 1
              local gy = 65 - math.floor(fl.ty)
              local cell = z.grid[gy] and z.grid[gy][gx]
              if not (cell and cell.ground == "tilled") then
                local fx = math.floor(fl.tx * T + 0.5)
                local fy = math.floor((65 - fl.ty) * T + 0.5)
                self.flora:addTuft(self.objNode, fl.kind, fx, fy)
              end
            end
          end
          local propPathMap = {
            lantern          = "assets/sw/village/flora/prop_stone_lantern.png",
            boulder          = "assets/sw/village/flora/prop_moss_boulder.png",
            fence            = "assets/sw/village/flora/prop_bamboo_fence.png",
            sign             = "assets/sw/village/flora/prop_wood_sign.png",
            village_board    = "assets/sw/village/props/prop_village_board.png",
            grain_mat        = "assets/sw/village/props/prop_grain_mat.png",
            village_well     = "assets/sw/village/props/prop_village_well.png",
            woodpile         = "assets/sw/village/props/prop_woodpile.png",
            indigo_rack      = "assets/sw/village/props/prop_indigo_rack.png",
            fish_rack        = "assets/sw/village/props/prop_fish_rack.png",
            livestock_trough = "assets/sw/village/props/prop_livestock_trough.png",
          }
          for _, pr in ipairs(VillageFlora.props or {}) do
            local pth = propPathMap[pr.kind]
            if pth and Dora.Content:exist(pth) then
              local px = math.floor(pr.tx * T + 0.5)
              local py = math.floor((65 - pr.ty) * T + 0.5)
              if pr.flat then
                local spFlat = makeSpriteScale(pth, px, py, 1.0, 0.5, 0.5, 8)
                if spFlat then self.groundNode:addChild(spFlat) end
              else
                local spP = makeSpriteScale(pth, px, py, 1.0, 0.5, 0.0, math.floor(10000 - py))
                if spP then self:addSceneObj(spP) end
              end
              if pr.glow and self.layered then
                self.layered:addWarmGlow(px, py + 24, 24, 34)
              end
            end
          end
        end

        -- 7) 温州特色养殖活体禽畜（荷塘戏水麻鸭 / 温州土鸡 / 浙南小山羊 / 温州耕田水牛，星露谷级生动漫步与产蛋产奶！）
        if self.livestock and VillageLayout.livestock then
          self.livestock:spawnAll(VillageLayout.livestock, T, 65)
        end
      end
    elseif hasR4Buildings then
      -- 1) 带后进正屋 (tx=40..46, ty=5..9；门洞居中对齐 tx=43, ty=9 -> gx=44, gy=56，后院 ty=3..4 可绕行！)
      local hx, hy = math.floor(43.5 * T + 0.5), (65 - 10) * T - 2
      local spHouseBase = makeSpriteScale("assets/sw/buildings_r4/r4_house_base.png", hx, hy, 1.0, 0.5, 0.02, math.floor(10000 - hy))
      if spHouseBase then self:addSceneObj(spHouseBase) end
      if self.layered then
        self.layered:addOverhangSprite(
          "assets/sw/buildings_r4/r4_house_roof.png",
          hx, hy, nil, 0.02,
          { x1 = 39.2 * T, y1 = (65 - 9) * T, x2 = 47.8 * T, y2 = (65 - 3) * T, fade = 0.36 }
        )
      end

      -- 2) 扩建三开间作坊 (tx=31..36, ty=6..8；等比缩放，瓦垄与立柱比例与正屋一致！)
      local wx, wy = math.floor(34.0 * T + 0.5), (65 - 9) * T - 2
      local spWorkBase = makeSpriteScale("assets/sw/buildings_r4/r4_workshop_base.png", wx, wy, 1.0, 0.5, 0.03, math.floor(10000 - wy))
      if spWorkBase then self:addSceneObj(spWorkBase) end
      if self.layered then
        self.layered:addOverhangSprite(
          "assets/sw/buildings_r4/r4_workshop_roof.png",
          wx, wy, nil, 0.03,
          { x1 = 30.5 * T, y1 = (65 - 8.5) * T, x2 = 37.5 * T, y2 = (65 - 4.5) * T, fade = 0.38 }
        )
      end

      -- 3) 双开间侧仓 (tx=51..56, ty=6..8；仓门朝院内，门槛 tx=53, ty=8 -> gx=54, gy=57 接砖道！)
      local bx, by = math.floor(53.8 * T + 0.5), (65 - 9) * T - 2
      local spBarnBase = makeSpriteScale("assets/sw/buildings_r4/r4_barn_base.png", bx, by, 1.0, 0.5, 0.03, math.floor(10000 - by))
      if spBarnBase then self:addSceneObj(spBarnBase) end
      if self.layered then
        self.layered:addOverhangSprite(
          "assets/sw/buildings_r4/r4_barn_roof.png",
          bx, by, nil, 0.03,
          { x1 = 50.8 * T, y1 = (65 - 8.5) * T, x2 = 57.0 * T, y2 = (65 - 4.5) * T, fade = 0.38 }
        )
      end

      -- 4) 圆形石砌树池 + 百年古榕树 (树池中心 tx=49.5, ty=9.8；树干脚底 Y-Sort，大树冠进 L4 压过屋檐并局部淡出！)
      local txB, tyB = math.floor(49.5 * T + 0.5), (65 - 10.6) * T
      local spPit = makeSpriteScale("assets/sw/buildings_r4/r4_banyan_pit.png", txB, tyB + 10, 1.0, 0.5, 0.5, 6)
      if spPit then self.groundNode:addChild(spPit) end
      local spTrunk = makeSpriteScale("assets/sw/buildings_r4/r4_banyan_trunk.png", txB, tyB - 6, 1.0, 0.5, 0.06, math.floor(10000 - (tyB + 4)))
      if spTrunk then self:addSceneObj(spTrunk) end
      if self.layered then
        self.layered:addOverhangSprite(
          "assets/sw/buildings_r4/r4_banyan_canopy.png",
          txB, tyB - 6, nil, 0.06,
          { x1 = 46.0 * T, y1 = (65 - 11.2) * T, x2 = 53.2 * T, y2 = (65 - 5.5) * T, fade = 0.36 }
        )
      end
    elseif hasR3Buildings then
      -- 1) 祖宅正屋 (tx=40..45, ty=5..9；门洞对齐 gx=43, gy=56 / 门前入点 gx=43, gy=55)
      local door = SwData.houseDoor
      local hx = (door.gx - 0.5) * T
      local hy = (door.gy - 1) * T - 2
      local spHouse = makeSpriteScale("assets/sw/buildings/ancestral_house.png", hx, hy, 1.22, 0.54, 0.03, math.floor(10000 - hy))
      if spHouse then self:addSceneObj(spHouse) end

      -- 2) 侧仓 (tx=47..49, ty=11..12；西侧紧邻取货仓箱 gx=47, gy=54)
      local bx, by = math.floor(48.5 * T + 0.5), (65 - 13) * T - 2
      local spBarn = makeSpriteScale("assets/sw/buildings/side_barn.png", bx, by, 1.18, 0.5, 0.04, math.floor(10000 - by))
      if spBarn then self:addSceneObj(spBarn) end

      -- 3) 棚宽覆盖瓯窑及两个预留机位，棚顶和柱脚使用同一比例。
      local shed = SwData.craftShedRect
      local sx = (shed.gx1 + shed.gx2 - 1) * T / 2
      local sy = (shed.gy1 - 1) * T + 8
      local shedWidth = (shed.gx2 - shed.gx1 + 1) * T
      local shedHeightScale = 1.12
      local spShedBase = makeSpriteScale("assets/sw/buildings/workshop_shed_base.png", sx, sy, 1, 0.5, 0.04, 6)
      if spShedBase then
        spShedBase.scaleX = shedWidth / spShedBase.width
        spShedBase.scaleY = shedHeightScale
      end
      if spShedBase then self.groundNode:addChild(spShedBase) end
      if self.layered then
        local roof = self.layered:addOverhangSprite(
          "assets/sw/buildings/workshop_shed_roof.png",
          sx, sy, shedWidth, 0.04,
          { x1 = (shed.gx1 - 1) * T, y1 = (shed.gy1 - 1) * T,
            x2 = shed.gx2 * T, y2 = shed.gy2 * T }
        )
        if roof then roof.scaleY = shedHeightScale end
      end
    else
      local houseBaseMap = makeTileNode("assets/sw/maps/home.tmx", "House_Base", 5, 2)
      if houseBaseMap then self.groundNode:addChild(houseBaseMap) end
      local roofMap = makeTileNode("assets/sw/maps/home.tmx", "House_Roof", 5, 2)
      if roofMap then self.overhangNode:addChild(roofMap) end
    end

    -- 4. L5 温暖灯笼光晕（随正屋后移同步对齐正屋门前双红灯笼！）
    if self.layered then
      if isR5Solo then
        local lx1, ly1 = World.tileCenter(42.85, 60.4)
        local lx2, ly2 = World.tileCenter(45.15, 60.4)
        self.layered:addWarmGlow(lx1, ly1, 22, 32)
        self.layered:addWarmGlow(lx2, ly2, 22, 32)
      elseif SwData.warmGlows then
        for _, g in ipairs(SwData.warmGlows) do
          local gx, gy = World.tileCenter(g.gx, g.gy)
          self.layered:addWarmGlow(gx, gy + (g.dy or 4), g.r1 or 22, g.r2 or 34)
        end
      else
        local gx1, gy1 = World.tileCenter(18, 25)
        local gx2, gy2 = World.tileCenter(21, 25)
        self.layered:addWarmGlow(gx1, gy1 + 4, 22, 34)
        self.layered:addWarmGlow(gx2, gy2 + 4, 22, 34)
        local lx, ly = World.tileCenter(37, 19)
        self.layered:addWarmGlow(lx, ly + 90, 38, 46)
      end
    end

  elseif z.id == "temple_interior" then
    local room = makeSpriteScale("assets/sw/interiors/temple_interior.png", z.w * T * 0.5, z.h * T * 0.5, 1, 0.5, 0.5, 1)
    if room then self.groundNode:addChild(room) end
    return

  elseif z.id == "house_interior" then
    if Dora.Content:exist("assets/sw/interiors/house_interior_r4.png") then
      local spIn = makeSpriteScale("assets/sw/interiors/house_interior_r4.png", z.w * T * 0.5, z.h * T * 0.5, 1.0, 0.5, 0.5, 1)
      if spIn then self.groundNode:addChild(spIn) end
      if self.layered then
        local lx, ly = World.tileCenter(6, 8)
        self.layered:addWarmGlow(lx, ly + 4, 52, 42)
        local kx, ky = World.tileCenter(9, 7)
        self.layered:addWarmGlow(kx, ky, 34, 48)
      end
      return
    elseif Dora.Content:exist("assets/sw/maps/house_interior.tmx") then
      local intMap = makeTileNode("assets/sw/maps/house_interior.tmx", { "Floor", "Walls", "Furniture" }, 1)
      if intMap then self.groundNode:addChild(intMap) end
      if self.layered then
        local lx, ly = World.tileCenter(5, 9)
        self.layered:addWarmGlow(lx, ly + 8, 46, 48)
      end
      return
    end

  elseif z.id == "barn_interior" then
    if Dora.Content:exist("assets/sw/interiors/barn_interior_r4.png") then
      local spBarnIn = makeSpriteScale("assets/sw/interiors/barn_interior_r4.png", z.w * T * 0.5, z.h * T * 0.5, 1.0, 0.5, 0.5, 1)
      if spBarnIn then self.groundNode:addChild(spBarnIn) end
      if self.layered then
        local lx1, ly1 = World.tileCenter(4, 9)
        local lx2, ly2 = World.tileCenter(9, 9)
        self.layered:addWarmGlow(lx1, ly1, 36, 38)
        self.layered:addWarmGlow(lx2, ly2, 36, 38)
      end
      return
    end

  elseif Exterior.zones[z.id] then
    addExterior(self, z, world)
  end

  -- 5. 16 邻域自动拼接耕地 + 4 阶段星露谷手绘农作物 + 全套精修零白洞带阴影物件（严格 2x 原生像素密度！）
  local propSpecs = {
    tree_banyan = { "assets/sw/wenzhou_props/banyan_tree.png", 2.0, 0.0 },
    tree_ougan  = { "assets/sw/wenzhou_props/ougan_tree.png",  2.0, 0.0 },
    well        = { "assets/sw/wenzhou_props/stone_well.png",  1.0, 0.0 },
    ou_kiln     = { "assets/sw/wenzhou_props/ou_kiln.png",     1.0, 0.0 },
    dye_vat     = { "assets/sw/wenzhou_props/dye_vat.png",     1.0, 0.0 },
    lighthouse  = { "assets/sw/wenzhou_props/lighthouse.png",  2.0, 0.0 },
    sw_tree     = { "assets/sw/objects/tree.png",              2.0, 0.06 },
    sw_tree_sm  = { "assets/sw/objects/tree_small.png",        2.0, 0.06 },
    tree_pine   = { "assets/sw/objects/tree.png",              2.0, 0.06 },
    rock_node   = { "assets/sw/objects/rock.png",              2.0, 0.10 },
    clay_node   = { "assets/sw/objects/rock_small.png",        2.0, 0.10 },
    bamboo      = { "assets/sw/objects/tree_small.png",        2.0, 0.06 },
  }

  for gy = 1, z.h do
    for gx = 1, z.w do
      local c = z.grid[gy][gx]
      local cx, cy = World.tileCenter(gx, gy)

      if c.ground == "tilled" then
        if Dora.Content:exist("assets/sw/village/flora/wenzhou_plowed_soil_32.png") then
          local spSoil = makeSpriteScale("assets/sw/village/flora/wenzhou_plowed_soil_32.png", cx, cy, 1.0, 0.5, 0.5, 7)
          if spSoil then self.groundNode:addChild(spSoil) end
        else
          local key = pickSoilKey(z, gx, gy)
          local soilPath = "assets/sw/soil/" .. key .. ".png"
          local spSoil = makeSpriteScale(soilPath, cx, cy, 2.0, 0.5, 0.5, 7, 0xb8926a)
          if spSoil then self.groundNode:addChild(spSoil) end
        end
        if c.crop and c.crop.watered then
          local widx = (gx + gy) % 3
          local spWet = makeSpriteScale("assets/sw/soil_water/" .. widx .. ".png", cx, cy, 2.0, 0.5, 0.5, 8)
          if spWet then self.groundNode:addChild(spWet) end
        end
        if c.crop then
          local def = Items.CROPS[c.crop.id]
          if def then
            local ratio = math.min(1, c.crop.age / math.max(1, def.days))
            local stage = ratio >= 1 and 3 or (ratio >= 0.65 and 2 or (ratio >= 0.3 and 1 or 0))
            local plantDir = (c.crop.id == "ougan") and "tomato" or "corn"
            local tint = (c.crop.id == "ougan") and 0xffd27a or ((c.crop.id == "indigo") and 0x8cb8ff or 0xd8ffd0)
            local spCrop = makeSpriteScale(
              "assets/sw/plants/" .. plantDir .. "/" .. stage .. ".png",
              cx, cy - 8, 2.0, 0.5, 0.05, math.floor(10000 - cy), tint
            )
            if spCrop then self:addSceneObj(spCrop) end
          end
        end
      end

      if c.obj then
        local exterior = Exterior.zones[z.id]
        local art = exterior and (Exterior.objectArt[c.obj.id]
          or (c.obj.sceneLandmark and Exterior.objectArt.tide_board))
        local spec = propSpecs[c.obj.id]
        if art then
          local zOrder = math.floor(10000 - cy)
          for _, path in ipairs(art) do
            local artPath = c.obj.id == "wave_wall"
              and (Exterior.ground .. "seawall_" .. (c.obj.level or 1) .. ".png") or path
            local sprite = self:addSceneObj(makeSpriteScale(artPath, cx, cy - 10, 1, 0.5, 0, zOrder, exterior.propTint))
            if sprite and self.layered and c.obj.id == "lighthouse" then
              local base = Exterior.footprints.lighthouse
              self.layered:registerOverhangNode(sprite, {
                x1 = cx - base[1], x2 = cx + base[1],
                y1 = cy + base[3], y2 = cy - 10 + sprite.height - 6,
                fade = 0.32,
              })
            end
          end
        elseif spec then
          local zOrder = math.floor(10000 - cy)
          local sp = makeSpriteScale(spec[1], cx, cy - 10, spec[2], 0.5, spec[3], zOrder)
          if sp then self:addSceneObj(sp) end
        end
      end
    end
  end

  -- 6. 温州 NPC（16帧自然走路散步，靠近主角主动转身挥手冒可爱像素表情！）
  local NPC_EMOTES = {
    su_shop = "happy", lin_dyer = "sparkle", chen_ferry = "music",
    chen_farmer = "happy", ahai_fisher = "fish", wang_smith = "sparkle",
    mei_herder = "heart", alan = "exclaim", fort_watch = "happy",
    fort_resident = "music", zhou = "lantern", yu_dyer = "heart",
  }
  for idx, npc in ipairs(z.npcs or {}) do
    local nx, ny = World.tileCenter(npc.gx, npc.gy)
    local actor = PixelCharacter.new(self.objNode, npc.app and npc.app.shirtColor or 2, z.id == "harbor" and npc.id or nil)
    self.sceneNodes[#self.sceneNodes + 1] = actor.root
    self.npcActors[#self.npcActors + 1] = {
      actor = actor, npc = npc, homeX = nx, homeY = ny, x = nx, y = ny,
      dir = "down", phase = idx * 1.7, moveTimer = 2.0 + idx * 0.7, walking = false,
      targetX = nx, greetCd = 0, hopTimer = 0,
      emoteKind = npc.emote or NPC_EMOTES[npc.id] or "happy",
      idleEmoteTimer = 5.0 + idx * 2.3,
    }
  end
end

function SpriteLayer:showEmote(target, kind, dur, offsetY)
  if self.emotes then
    self.emotes:show(target, kind, dur, offsetY)
  end
end

function SpriteLayer:greetNearbyNpcs(playerX, playerY, radius)
  local r2 = (radius or 160) ^ 2
  local greeted = 0
  local replyEmotes = { "heart", "happy", "music", "sparkle" }
  for i, entry in ipairs(self.npcActors) do
    local dx, dy = playerX - entry.x, playerY - entry.y
    if dx * dx + dy * dy <= r2 then
      entry.walking = false
      entry.moveTimer = 2.2
      entry.hopTimer = 0.36
      entry.greetCd = 6.0
      if math.abs(dx) > math.abs(dy) then
        entry.dir = dx >= 0 and "right" or "left"
      else
        entry.dir = dy >= 0 and "up" or "down"
      end
      if self.emotes then
        self.emotes:show(entry, replyEmotes[(i % #replyEmotes) + 1], 2.2, 42)
      end
      greeted = greeted + 1
    end
  end
  return greeted
end

function SpriteLayer:reactNpc(npcId, emoteKind)
  for _, entry in ipairs(self.npcActors) do
    if entry.npc and entry.npc.id == npcId then
      entry.hopTimer = 0.34
      if self.emotes then
        self.emotes:show(entry, emoteKind or entry.emoteKind or "happy", 2.2, 42)
      end
      return
    end
  end
end

function SpriteLayer:cycleSeason()
  if not self.wind then return nil end
  local s = self.wind:cycleSeason()
  if s and self.flora then
    self.flora:setSeason(s.id)
  end
  return s
end

function SpriteLayer:update(dt, windMult, playerX, playerY)
  self.clock = self.clock + dt
  if self.mountainWater then self.mountainWater:update(dt) end
  if self.v22Waterfalls and #self.v22Waterfalls > 0 then
    self.v22WfClock = (self.v22WfClock or 0) + dt
    if self.v22WfClock >= 0.28 then
      self.v22WfClock = self.v22WfClock - 0.28
      self.v22WfIdx = (self.v22WfIdx == 1) and 2 or 1
      for _, wf in ipairs(self.v22Waterfalls) do
        if #wf.sprites >= 2 then
          wf.sprites[1].visible = (self.v22WfIdx == 1)
          wf.sprites[2].visible = (self.v22WfIdx == 2)
        end
      end
    end
    for _, wf in ipairs(self.v22Waterfalls) do
      if wf.pulse and wf.sprites[1] then
        local sp = wf.sprites[1]
        local beat = self.clock * 3.4 + wf.phase
        sp.opacity = 0.72 + math.sin(beat) * 0.22
        sp.position = V(sp.position.x, math.floor(wf.baseY + math.sin(beat * 0.8) * 1.6 + 0.5))
      end
    end
  end
  if self.wind then
    self.wind:update(dt, windMult or 1.0, playerX, playerY)
  end
  if self.flora then
    self.flora:update(dt, playerX, playerY, windMult or 1.0, self.npcActors)
  end
  if self.livestock then
    self.livestock:update(dt)
  end
  if self.emotes then
    self.emotes:update(dt)
  end
  -- 南岸永昌古渡大乌篷舟 & 溪畔渔家小舴艋舟随水波温柔轻晃（整数像素防闪烁）
  if self.boatSprite and self.boatBaseY then
    local bob = math.floor(math.sin(self.clock * 2.1) * 1.6 + 0.5)
    self.boatSprite.position = V(self.boatSprite.position.x, self.boatBaseY + bob)
  end
  if self.sampanSprite and self.sampanBaseY then
    local bob2 = math.floor(math.sin(self.clock * 2.4 + 1.2) * 1.4 + 0.5)
    self.sampanSprite.position = V(self.sampanSprite.position.x, self.sampanBaseY + bob2)
  end
  for _, hb in ipairs(self.harborBoats or {}) do
    if hb.sp and hb.baseY then
      local bobH = math.floor(math.sin(self.clock * 2.1 + (hb.phase or 0)) * 1.5 + 0.5)
      hb.sp.position = V(hb.sp.position.x, hb.baseY + bobH)
    end
  end
  -- 8 帧星露谷风格静谧缓慢小溪波光动画（0.42s/帧，温柔舒缓流动，如真正江南小河！）
  self.waterClock = self.waterClock + dt
  local wfCount = #self.waterFrames
  local stepDur = (wfCount >= 8) and 0.42 or 0.45
  if self.waterClock >= stepDur and wfCount >= 2 then
    self.waterClock = self.waterClock - stepDur
    self.waterFrames[self.waterIdx].visible = false
    if self.foamFrames[self.waterIdx] then self.foamFrames[self.waterIdx].visible = false end
    self.waterIdx = (self.waterIdx % wfCount) + 1
    self.waterFrames[self.waterIdx].visible = true
    if self.foamFrames[self.waterIdx] then self.foamFrames[self.waterIdx].visible = true end
  end

  for _, entry in ipairs(self.npcActors) do
    entry.greetCd = math.max(0, (entry.greetCd or 0) - dt)
    entry.hopTimer = math.max(0, (entry.hopTimer or 0) - dt)
    entry.idleEmoteTimer = (entry.idleEmoteTimer or 8) - dt

    -- 主角走近 NPC 时，NPC 停下转身、欢快小跳并冒出可爱打招呼气泡！
    local nearPlayer = false
    if playerX and playerY then
      local pdx, pdy = playerX - entry.x, playerY - entry.y
      if pdx * pdx + pdy * pdy < 86 * 86 then
        nearPlayer = true
        entry.walking = false
        if math.abs(pdx) > math.abs(pdy) then
          entry.dir = pdx >= 0 and "right" or "left"
        else
          entry.dir = pdy >= 0 and "up" or "down"
        end
        if entry.greetCd <= 0 then
          entry.greetCd = 11.0
          entry.hopTimer = 0.34
          if self.emotes then
            self.emotes:show(entry, entry.emoteKind or "happy", 2.1, 42)
          end
        end
      end
    end

    if not nearPlayer then
      if entry.idleEmoteTimer <= 0 then
        entry.idleEmoteTimer = 14.0 + (entry.phase % 6)
        if self.emotes and playerX and playerY then
          local ddx, ddy = playerX - entry.x, playerY - entry.y
          if ddx * ddx + ddy * ddy < 360 * 360 then
            self.emotes:show(entry, entry.emoteKind or "music", 1.9, 42)
          end
        end
      end
      entry.moveTimer = entry.moveTimer - dt
      if entry.moveTimer <= 0 then
        entry.walking = not entry.walking
        if entry.walking then
          local span = entry.npc.patrolSpan or 44
          entry.targetX = entry.homeX + (entry.x > entry.homeX and -span or span)
          entry.dir = entry.targetX > entry.x and "right" or "left"
          entry.moveTimer = 2.2
        else
          entry.dir = "down"
          entry.moveTimer = 2.8 + (entry.phase % 2)
        end
      end
    end
    local moving = false
    if entry.walking and not nearPlayer then
      local dx = entry.targetX - entry.x
      if math.abs(dx) > 2 then
        local nextX = entry.x + (dx > 0 and 1 or -1) * math.min(math.abs(dx), 26 * dt)
        if self.world:isWalkable(nextX, entry.y) then
          entry.x = nextX
          moving = true
        else
          entry.walking = false
          entry.dir = "down"
        end
      else
        entry.walking = false
        entry.dir = "down"
      end
    end
    local hopY = entry.hopTimer > 0 and math.floor(math.sin((entry.hopTimer / 0.36) * math.pi) * 6 + 0.5) or 0
    entry.actor:update(dt, entry.x, entry.y + hopY, entry.dir, moving, 0, nil, nil, entry.y)
  end
end

return SpriteLayer
