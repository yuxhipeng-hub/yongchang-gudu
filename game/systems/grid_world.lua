-- 温州文化大主家园（54x40 标准 Tiled 星露谷网格 + 独立可进入祖宅室内房间）+ 三大温州传送外区
local Items = require("data.items")
local Recipes = require("data.recipes")
local SwData = require("data.sw_world_data")
local Coast = require("data.coastal_layout")
local Terrain = require("data.exterior_terrain")
local Landmarks = require("data.exterior_landmarks")
local Exterior = require("data.exterior_scenery")
local okR4, R4Data = pcall(require, "data.r4_courtyard_data")
if not okR4 or type(R4Data) ~= "table" or not R4Data.enabled then R4Data = nil end
local okVil, VillageLayout = pcall(require, "data.village_layout")
if not okVil or type(VillageLayout) ~= "table" or not VillageLayout.enabled then VillageLayout = nil end

local World = {}
World.__index = World

World.TILE = SwData.tile or 32

World.ZONES = {
  home = { id = "home", name = "永昌古渡 · 宋韵水乡古村", w = SwData.w, h = SwData.h, buildable = true },
  house_interior = {
    id = "house_interior", name = "永昌祖宅 · 正屋室内",
    w = (R4Data and R4Data.houseInterior.w) or SwData.interior.w,
    h = (R4Data and R4Data.houseInterior.h) or SwData.interior.h,
    buildable = false,
  },
  barn_interior = {
    id = "barn_interior", name = "永昌祖宅 · 侧仓室内",
    w = (R4Data and R4Data.barnInterior.w) or 12,
    h = (R4Data and R4Data.barnInterior.h) or 12,
    buildable = false,
  },
  mountain = { id = "mountain", name = "瑶溪 · 玉石清流", w = #Terrain.mountain[1], h = #Terrain.mountain, buildable = false },
  beach = { id = "beach", name = "永昌堡 · 东海防潮岸线", w = #Terrain.beach[1], h = #Terrain.beach, buildable = false },
  temple_interior = { id = "temple_interior", name = "大雄宝殿", w = 24, h = 18, buildable = false },
  harbor = { id = "harbor", name = "寺前街 · 宋元枕河古街", w = #Terrain.harbor[1], h = #Terrain.harbor, buildable = false },
}

local templeDoor = { 39.8, 55.1 }

local function makeGrid(w, h, fill)
  local g = {}
  for gy = 1, h do
    g[gy] = {}
    for gx = 1, w do
      g[gy][gx] = { ground = fill }
    end
  end
  return g
end

local terrainTypes = {
  g = "grass", s = "sand", w = "water", c = "cliff", r = "stone_road", b = "bridge",
}

local function exteriorGrid(meta)
  local tiles = Terrain[meta.id]
  local grid = {}
  for gy = 1, meta.h do
    local row = tiles[meta.h - gy + 1]
    local cells = {}
    for gx = 1, meta.w do
      cells[gx] = { ground = terrainTypes[row:sub(gx, gx)] }
    end
    grid[gy] = cells
  end
  for _, landmark in ipairs(Landmarks[meta.id]) do
    local gx, gy, id = landmark[1], landmark[2], landmark[3]
    local cells = grid[gy]
    cells[gx].obj = { id = id, fixed = true, sceneLandmark = true }
  end
  return grid
end

function World.new()
  local self = setmetatable({
    zones = {},
    zoneId = "home",
    day = 1,
    money = 150,
    hp = 100,
    maxHp = 100,
    stamina = 100,
    maxStamina = 100,
    waterCan = 24,
    maxWaterCan = 24,
    prosperity = 0,
    shelterLevel = 1,     -- COC 庇护所/祖宅等级 (1..4)
    lighthouseLevel = 1,  -- COC 守望航灯楼等级 (1..3)
    bossDefeats = 0,
    coastStorm = {},
    coastHarvest = {},
    story = {},
    codex = {},
    storage = {},
    npcs = {},
    portals = {},
    landmarks = {},
  }, World)
  self:buildAllZones()
  return self
end

function World:current()
  return self.zones[self.zoneId]
end

function World:inBounds(z, gx, gy)
  return gx >= 1 and gx <= z.w and gy >= 1 and gy <= z.h
end

function World:cell(z, gx, gy)
  if not self:inBounds(z, gx, gy) then return nil end
  return z.grid[gy][gx]
end

-- 将网格坐标 (gx, gy) 转为世界中心坐标 (wx, wy)
function World.tileCenter(gx, gy)
  return (gx - 0.5) * World.TILE, (gy - 0.5) * World.TILE
end

function World.worldToTile(wx, wy)
  return math.floor(wx / World.TILE) + 1, math.floor(wy / World.TILE) + 1
end

function World:buildAllZones()
  self:buildHomeZone()
  self:buildInteriorZone()
  self:buildBarnInteriorZone()
  self:buildMountainZone()
  self:buildBeachZone()
  self:buildHarborZone()
  self:buildTempleInteriorZone()
  for id, scenery in pairs(Exterior.zones) do
    local z = self.zones[id]
    z.buildingBounds = {}
    local function blockBase(name, gx, gy)
      local shape = assert(Exterior.footprints[name], "Missing exterior collision: " .. name)
      local x, y = World.tileCenter(gx, gy)
      table.insert(z.buildingBounds, { x-shape[1], y+shape[2], x+shape[1], y+shape[3] })
    end
    for _, building in ipairs(scenery.buildings or {}) do blockBase(building[1], building[2], building[3]) end
    if id == "beach" then blockBase("lighthouse", Coast.lighthouse[1], Coast.lighthouse[2]) end
    z.trunkColliders = {}
    for _, grove in ipairs(scenery.trees or {}) do
      for i = 2, #grove do
        local x, y = World.tileCenter(grove[i][1], grove[i][2])
        z.trunkColliders[#z.trunkColliders + 1] = { x = x, y = y + 6, rx = 7, ry = 4 }
      end
    end
    for _, st in ipairs(scenery.structures or {}) do
      local x, y = World.tileCenter(st.gx, st.gy)
      for _, b in ipairs(st.bounds or {}) do
        table.insert(z.buildingBounds, { x + b[1], y + b[2], x + b[3], y + b[4] })
      end
      for _, pxOff in ipairs(st.pillars or {}) do
        z.trunkColliders[#z.trunkColliders + 1] = { x = x + pxOff, y = y + 10, rx = 8, ry = 5 }
      end
    end
    for _, pr in ipairs(scenery.props or {}) do
      local x, y = World.tileCenter(pr[2], pr[3])
      if pr.bound then
        local b = pr.bound
        table.insert(z.buildingBounds, { x + b[1], y + b[2], x + b[3], y + b[4] })
      end
      if pr.collider then
        z.trunkColliders[#z.trunkColliders + 1] = { x = x, y = y + 8, rx = pr.collider[1], ry = pr.collider[2] }
      end
    end
    for _, bn in ipairs(scenery.banyans or {}) do
      local x, y = World.tileCenter(bn.gx, bn.gy)
      local c = bn.collider or { 24, 10 }
      z.trunkColliders[#z.trunkColliders + 1] = { x = x, y = y + 10, rx = c[1], ry = c[2] }
    end
  end
end

-- 1. 大主家园：80x65 五区灰盒布局（北部祖宅高台 / 中央偏西 48x28 主农田 / 中央偏东工坊与仓储 / 西南鱼塘与扩建地 / 东南守望岸线与双目的地渡口）
function World:buildHomeZone()
  local meta = World.ZONES.home
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = true,
    grid = makeGrid(meta.w, meta.h, "grass"),
    spawn = { SwData.spawn[1], SwData.spawn[2] },
    house = {
      gx = SwData.houseDoor.gx - 2, gy = SwData.houseDoor.gy, w = 6, h = 5,
      doorX = SwData.houseDoor.gx,
      doorY = SwData.houseDoor.gy,
      entryGx = SwData.houseDoor.entryGx,
      entryGy = SwData.houseDoor.entryGy,
    },
    portals = {},
    npcs = {},
    decor = {},
  }
  local G = z.grid

  -- 100% 同步新版温州水乡古村落（取消右侧大海与旧实验区！）；若无 village_layout 则回退旧 SwData
  if VillageLayout then
    for gy = 1, z.h do
      for gx = 1, z.w do
        local key = gy * 100 + gx
        local cell = G[gy][gx]
        if VillageLayout.water[key] then
          cell.ground = "water"
        elseif VillageLayout.road[key] then
          cell.ground = "stone_road"
          cell.fixedRoad = true
        else
          cell.ground = "grass"
          cell.buildable = true
        end
        if VillageLayout.farmable[key] then
          cell.farmable = true
          cell.buildable = true
        end
        -- 地图最外圈边界封闭（留出北山道 gx=22,gy=63..65 与东村出村道 gx=78..80,gy=41..43 畅通！）
        local isNorthExit = (gy >= 63 and gx >= 21 and gx <= 23)
        local isEastExit  = (gx >= 78 and gy >= 41 and gy <= 43)
        if (gx <= 2 or gx >= z.w or gy <= 2 or gy >= z.h) and not isNorthExit and not isEastExit then
          cell.houseBlock = true
        end
      end
    end
    -- 4 栋温州村舍实体碰撞
    for _, vb in ipairs(VillageLayout.buildings or {}) do
      local b = vb.block
      if b then
        for gy = b[2], b[4] do
          for gx = b[1], b[3] do
            if G[gy] and G[gy][gx] then G[gy][gx].houseBlock = true end
          end
        end
      end
    end
    -- 精准像素级圆角树干/小品碰撞 + 严格 2.5D 拱桥走廊与栏杆/桥腹实墙碰撞！
    z.trunkColliders = {}
    z.bridgeWalkZones = {}
    z.bridgeBlockZones = {}
    for _, br in ipairs(VillageLayout.bridges or {}) do
      local bx = br.cx * World.TILE
      local by = (z.h - br.cy) * World.TILE
      -- 1) 精确桥面可通行走廊（严格夹在南北雕花莲花栏杆之间；配合 LayeredWorld.arches 自动爬升 +10px 拱高！）
      z.bridgeWalkZones[#z.bridgeWalkZones + 1] = {
        x1 = bx - 108, x2 = bx + 108,
        y1 = by - 14,  y2 = by + 18,
      }
      -- 2) 整座桥的外围护栏 + 南侧桥腹石墙与拱洞全面封禁（彻底禁止从桥外/桥洞下站进桥体或河中！）
      z.bridgeBlockZones[#z.bridgeBlockZones + 1] = {
        x1 = bx - 104, x2 = bx + 104,
        y1 = by - 54,  y2 = by + 34,
      }
    end
    -- 永昌古渡大码头木栈桥甲板可通行区（悬挑在深蓝江面上，玩家可沿木栈桥走到尽头登乌篷船！）
    if VillageLayout.ferry_dock then
      local dtx = VillageLayout.ferry_dock.tx * World.TILE
      local dty = (z.h - VillageLayout.ferry_dock.ty) * World.TILE
      z.bridgeWalkZones[#z.bridgeWalkZones + 1] = {
        x1 = dtx - 50, x2 = dtx + 50,
        y1 = dty - 76, y2 = dty + 12,
      }
    end
    for _, tr in ipairs(VillageLayout.trees or {}) do
      local txP = tr.tx * World.TILE
      local tyP = (z.h - tr.ty) * World.TILE + 7
      local isSmall = (tr.kind == "ougan")
      z.trunkColliders[#z.trunkColliders + 1] = {
        x = txP, y = tyP,
        rx = isSmall and 6.0 or 7.5,
        ry = isSmall and 4.0 or 5.0,
      }
    end
    -- 青石路灯 / 木路牌改用紧致圆形底座碰撞；竹篱笆仍按紧致条段阻挡（花草丛完全无碰撞可踩踏！）
    local okFl, VillageFlora = pcall(require, "data.village_flora")
    if okFl and type(VillageFlora) == "table" then
      for _, pr in ipairs(VillageFlora.props or {}) do
        if pr.flat then
          -- 晒谷竹席等地面平铺道具完全可踩踏通行！
        elseif pr.kind == "fence" then
          local pgx = math.floor(pr.tx) + 1
          local pgy = z.h - math.floor(pr.ty)
          if G[pgy] and G[pgy][pgx] and not G[pgy][pgx].fixedRoad then
            G[pgy][pgx].houseBlock = true
          end
        else
          local rx, ry = 6.0, 4.2
          if pr.kind == "indigo_rack" or pr.kind == "fish_rack" then
            rx, ry = 22.0, 7.0
          elseif pr.kind == "village_well" or pr.kind == "woodpile" or pr.kind == "livestock_trough" or pr.kind == "village_board" then
            rx, ry = 16.0, 8.0
          end
          z.trunkColliders[#z.trunkColliders + 1] = {
            x = pr.tx * World.TILE,
            y = (z.h - pr.ty) * World.TILE + 8,
            rx = rx,
            ry = ry,
          }
        end
      end
    end
    -- 西侧良田起手预开垦一小块演示田 (gx=28..33, gy=37..39)
    for gy = 37, 39 do
      for gx = 28, 33 do
        local c = G[gy] and G[gy][gx]
        if c and c.farmable and not c.houseBlock and not c.obj then
          c.ground = "tilled"
        end
      end
    end
  else
    for gy = 1, z.h do
      for gx = 1, z.w do
        local key = gy * 100 + gx
        local cell = G[gy][gx]
        if SwData.water[key] then
          cell.ground = "water"
        elseif SwData.sand and SwData.sand[key] then
          cell.ground = "sand"
        end
        if SwData.blocked[key] then
          cell.houseBlock = true
          if SwData.seawall and SwData.seawall[key] then
            cell.seawall = true
          end
        end
        if SwData.fixedRoad and SwData.fixedRoad[key] then
          cell.fixedRoad = true
          if cell.ground == "grass" then cell.ground = "stone_road" end
        end
        if SwData.seawallSlots and SwData.seawallSlots[key] then
          cell.seawallSlot = true
        end
        if SwData.typhoonZone and SwData.typhoonZone[key] then
          cell.typhoonZone = true
        end
        if SwData.protectedLowland and SwData.protectedLowland[key] then
          cell.protectedLowland = true
        end
        if SwData.farmable and SwData.farmable[key] then
          cell.farmable = true
        end
        if SwData.buildable and SwData.buildable[key] then
          cell.buildable = true
        end
      end
    end

    for _, st in ipairs(SwData.starterTilled or {}) do
      local c = G[st.gy] and G[st.gy][st.gx]
      if c and c.farmable and not c.houseBlock and not c.obj then
        c.ground = "tilled"
      end
    end

    for _, p in ipairs(SwData.props or {}) do
      local skip = false
      if R4Data and R4Data.clearZone then
        local cz = R4Data.clearZone
        if p.gx >= cz.gx1 and p.gx <= cz.gx2 and p.gy >= cz.gy1 and p.gy <= cz.gy2 then
          skip = true
        end
      end
      if not skip and G[p.gy] and G[p.gy][p.gx] then
        local obj = { id = p.id, fixed = p.fixed }
        if p.id == "tree_ougan" then obj.fruit = true end
        if p.id == "ou_kiln" or p.id == "dye_vat" or p.id == "fishball_pot" then obj.hp = 3 end
        G[p.gy][p.gx].obj = obj
      end
    end
  end

  -- r4 扩院碰撞、双门洞与院内功能摆件覆盖（仅作用于扩院与台地，100% 保留 48x28 主农田与全岛其余区域！）
  if R4Data then
    z.spawn = { R4Data.spawn[1], R4Data.spawn[2] }
    z.house = {
      gx = R4Data.houseDoor.gx - 3, gy = R4Data.houseDoor.gy, w = 7, h = 5,
      doorX = R4Data.houseDoor.gx,
      doorY = R4Data.houseDoor.gy,
      entryGx = R4Data.houseDoor.entryGx,
      entryGy = R4Data.houseDoor.entryGy,
    }
    if R4Data.barnDoor then
      z.barn = {
        doorX = R4Data.barnDoor.gx,
        doorY = R4Data.barnDoor.gy,
        entryGx = R4Data.barnDoor.entryGx,
        entryGy = R4Data.barnDoor.entryGy,
      }
    else
      z.barn = nil
    end
    local cz = R4Data.clearZone
    for gy = cz.gy1, cz.gy2 do
      for gx = cz.gx1, cz.gx2 do
        local cell = G[gy] and G[gy][gx]
        if cell then
          local key = gy * 100 + gx
          cell.houseBlock = R4Data.blocked[key] and true or false
        end
      end
    end
    for _, p in ipairs(R4Data.courtyardProps or {}) do
      if G[p.gy] and G[p.gy][p.gx] then
        local obj = { id = p.id, fixed = p.fixed }
        if p.id == "tree_ougan" then obj.fruit = true end
        if p.id == "ou_kiln" then obj.hp = 3 end
        G[p.gy][p.gx].obj = obj
      end
    end
  end

  -- 传送入口：水路（南岸乌篷船出河口）+ 陆路（东村青石道 / 北山竹道）双通外部防潮生存区与景点！
  if VillageLayout and VillageLayout.portals then
    z.portals = VillageLayout.portals
  else
    local harborP = SwData.harborPortal or { gx = SwData.dockPortal.gx - 3, gy = SwData.dockPortal.gy - 1 }
    z.portals = {
      { gx = SwData.northPortal.gx, gy = SwData.northPortal.gy, r = 1.9, to = "mountain", label = "北登青石阶 · 前往瑶溪玉石清流" },
      { gx = SwData.dockPortal.gx, gy = SwData.dockPortal.gy, r = 2.0, ferry = true },
      { gx = harborP.gx, gy = harborP.gy, r = 2.0, ferry = true },
    }
  end

  -- 温州水乡古村落 7 位烟火邻居 NPC（茶肆掌柜 / 蓝染匠人 / 古渡船工 / 老农师 / 渔户阿海 / 王铁匠 / 牧场阿梅婶！）
  z.npcs = {}
  if VillageLayout then
    z.npcs[#z.npcs + 1] = {
      id = "su_shop", name = "苏阿婆", role = "永昌茶肆掌柜（东岸古街）", gx = 70, gy = 42, shop = true,
      app = { hairStyle = 4, hairColor = 5, skinColor = 2, shirtColor = 4, pantsColor = 1 },
      say = "欢迎光临永昌茶肆！种子、农货、还有西村牧场收来的土鸡蛋、麻鸭蛋、鲜羊奶，阿婆这儿全按市价收！",
    }
    z.npcs[#z.npcs + 1] = {
      id = "lin_dyer", name = "林师傅", role = "蓝夹缬非遗匠人（南桥东）", gx = 64, gy = 20,
      app = { hairStyle = 5, hairColor = 5, skinColor = 3, shirtColor = 6, pantsColor = 4 },
      say = "刚漂洗好的蓝夹缬花布都晾在高架上了！塘河水清，染出来的温州靛蓝最正！",
    }
    z.npcs[#z.npcs + 1] = {
      id = "chen_ferry", name = "陈伯", role = "永昌古渡老船工（南岸大码头）", gx = 46, gy = 16,
      app = { hairStyle = 3, hairColor = 5, skinColor = 4, shirtColor = 5, pantsColor = 2 },
      getSay = function(world)
        return "今日" .. world:weatherText() .. "。到栈桥边找乌篷船，按 E 可选东海防潮岸线或寺前街。修堤物资可到守望营地问阿澜。"
      end,
    }
    z.npcs[#z.npcs + 1] = {
      id = "chen_farmer", name = "老陈叔", role = "中溪老农师（晒谷场院落）", gx = 50, gy = 33,
      app = { hairStyle = 2, hairColor = 5, skinColor = 3, shirtColor = 3, pantsColor = 1 },
      say = "好日头正适合晒稻谷！咱们温州田园讲究春种早茶、秋收瓯柑，西边牧场还养了永强麻鸭和耕田水牛，记得常去照看！",
    }
    z.npcs[#z.npcs + 1] = {
      id = "ahai_fisher", name = "阿海哥", role = "枕河渔户（晒鲞竹架旁）", gx = 72, gy = 28,
      app = { hairStyle = 1, hairColor = 1, skinColor = 4, shirtColor = 2, pantsColor = 2 },
      say = "今天塘河退潮摸了不少鲜鱼，全剖开晾在门口的晒鲞架上了！小舴艋舟就停在西边河湾里呢。",
    }
    z.npcs[#z.npcs + 1] = {
      id = "wang_smith", name = "王铁匠", role = "永昌铁木匠铺（东岸中街）", gx = 73, gy = 35,
      app = { hairStyle = 3, hairColor = 1, skinColor = 3, shirtColor = 1, pantsColor = 3 },
      say = "去瑶溪备好青石和原木，再到海塘修堤。每补齐六段就能护住一处盐池。修好后还能按 E 就地加固。",
    }
    z.npcs[#z.npcs + 1] = {
      id = "mei_herder", name = "阿梅婶", role = "西村牧场照看人（牛羊鸡鸭舍）", gx = 16, gy = 33,
      app = { hairStyle = 4, hairColor = 2, skinColor = 2, shirtColor = 3, pantsColor = 4 },
      say = "咱们西村养着永强麻鸭、三黄土鸡、浙南山羊和耕田老水牛！走近它们按【E】就能抚摸投喂，每天都能收新鲜鸡蛋、青壳鸭蛋和羊奶！",
    }
  elseif not (R4Data and R4Data.hideCourtyardNpcs) then
    z.npcs[#z.npcs + 1] = {
      id = "su_home", name = "苏阿婆", role = "老宅照看人（院口）", gx = 41, gy = 54,
      app = { hairStyle = 4, hairColor = 5, skinColor = 2, shirtColor = 1, pantsColor = 1 },
      say = "欢迎回院！东边榕树旁是双开间仓房，西边古井旁是三开间作坊；往正屋左侧砖道还能绕进后院！",
    }
  end

  self.zones.home = z
end

-- 1.5 独立可进入的永昌祖宅正屋室内 (r4: 12x12，对应 house_interior_r4.png，有床/供桌/方桌/灶炉)
function World:buildInteriorZone()
  local meta = World.ZONES.house_interior
  local inn = (R4Data and R4Data.houseInterior) or SwData.interior
  local hd = (R4Data and R4Data.houseDoor) or SwData.houseDoor
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    grid = makeGrid(meta.w, meta.h, "stone_road"),
    spawn = { inn.spawnGx, inn.spawnGy },
    bed = { gx = inn.bedGx, gy = inn.bedGy },
    exitDoor = { gx = inn.exitGx, gy = inn.exitGy, gx2 = inn.exitGx2 },
    portals = {
      {
        gx = inn.exitGx, gy = inn.exitGy, r = 1.3, to = "home", room = true,
        spawn = { hd.entryGx, hd.entryGy },
        label = "推门走出永昌祖宅 · 返回前院",
      },
    },
    npcs = {},
    decor = {},
  }
  local G = z.grid
  if R4Data then
    -- r4 12x12 正屋室内：地板可通行 gx=3..10, gy=3..8，门口门槛 (6,2) & (7,2)
    for gy = 1, z.h do
      for gx = 1, z.w do
        local isDoor = (gy == 2 and (gx == 6 or gx == 7))
        local inside = (gx >= 3 and gx <= 10 and gy >= 3 and gy <= 8) or isDoor
        if not inside then
          G[gy][gx].houseBlock = true
        end
      end
    end
    -- 家具碰撞：架子床(3,7..8)、方桌(3..4,4..5)、灶炉(9..10,6..7)、右小桌(9..10,4)
    G[8][3].houseBlock = true; G[7][3].houseBlock = true
    G[5][3].houseBlock = true; G[4][3].houseBlock = true
    G[7][10].houseBlock = true; G[6][10].houseBlock = true
    G[4][10].houseBlock = true
  else
    for gy = 1, z.h do
      for gx = 1, z.w do
        local inside = (gx >= 4 and gx <= 11 and gy >= 4 and gy <= 9) or (gx == inn.exitGx and gy == inn.exitGy)
        if not inside then G[gy][gx].houseBlock = true end
      end
    end
    G[9][4].houseBlock = true; G[8][4].houseBlock = true
    G[9][10].houseBlock = true; G[7][9].houseBlock = true
  end
  self.zones.house_interior = z
end

-- 1.6 新增独立可进入的侧仓室内 (12x12，对应 barn_interior_r4.png，两侧货架 + 中间宽敞过道)
function World:buildBarnInteriorZone()
  local meta = World.ZONES.barn_interior
  local inn = (R4Data and R4Data.barnInterior) or { w = 12, h = 12, spawnGx = 6, spawnGy = 3, exitGx = 6, exitGy = 2, exitGx2 = 7 }
  local bd = (R4Data and R4Data.barnDoor) or { entryGx = 54, entryGy = 56 }
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    grid = makeGrid(meta.w, meta.h, "stone_road"),
    spawn = { inn.spawnGx, inn.spawnGy },
    exitDoor = { gx = inn.exitGx, gy = inn.exitGy, gx2 = inn.exitGx2 },
    portals = {
      {
        gx = inn.exitGx, gy = inn.exitGy, r = 1.3, to = "home", room = true,
        spawn = { bd.entryGx, bd.entryGy },
        label = "走出侧仓 · 返回祖宅院落",
      },
    },
    npcs = {},
    decor = {},
  }
  local G = z.grid
  -- 两侧货架封死 (gx=1..4 和 gx=9..12)，中间宽敞木板过道 gx=5..8, gy=3..8 + 门槛 (6,2)/(7,2)
  for gy = 1, z.h do
    for gx = 1, z.w do
      local isDoor = (gy == 2 and (gx == 6 or gx == 7))
      local aisle = (gx >= 5 and gx <= 8 and gy >= 3 and gy <= 8) or isDoor
      if not aisle then
        G[gy][gx].houseBlock = true
      end
    end
  end
  self.zones.barn_interior = z
end

local function addStoneBridgeCrossings(z, scenery)
  z.bridgeWalkZones, z.bridgeBlockZones = {}, {}
  for _, br in ipairs(scenery.bridges) do
    local bx, by = World.tileCenter(br[1], br[2])
    z.bridgeWalkZones[#z.bridgeWalkZones + 1] = {
      x1 = bx - 112, x2 = bx + 112,
      y1 = by - 22, y2 = by + 26,
    }
    for _, side in ipairs({ -1, 1 }) do
      local mouthX = bx + side * 106
      z.bridgeWalkZones[#z.bridgeWalkZones + 1] = {
        x1 = mouthX - 38, x2 = mouthX + 38,
        y1 = by - 30, y2 = by + 36,
      }
    end
    z.bridgeBlockZones[#z.bridgeBlockZones + 1] = {
      x1 = bx - 104, x2 = bx + 104,
      y1 = by - 54, y2 = by + 34,
    }
  end
end

-- 瑶溪竹径、北山青石矿、东岸瓯窑工棚与山亭。
function World:buildMountainZone()
  local meta = World.ZONES.mountain
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    grid = exteriorGrid(meta),
    spawn = { 40, 8 },
    portals = {
      { gx = 40, gy = 5, r = 1.8, to = "home", spawn = { 22, 61 }, label = "沿瑶溪土径下山 · 返回永昌古渡" },
    },
    npcs = {
      {
        id = "lin_kiln", name = "林窑师", role = "瑶溪瓯窑龙窑匠人", gx = 68, gy = 26,
        emote = "sparkle", patrolSpan = 22,
        app = { hairStyle = 5, hairColor = 5, skinColor = 3, shirtColor = 2, pantsColor = 1 },
        say = "东岸这座依坡而建的瓯窑古龙窑，烧的正是温州缥瓷青釉！旁边的黄土坡盛产细腻瓷土，窑火正旺着呢！",
      },
      {
        id = "zhu_woodman", name = "阿竹", role = "瑶溪山樵", gx = 44, gy = 17,
        emote = "music", patrolSpan = 34,
        app = { hairStyle = 1, hairColor = 1, skinColor = 3, shirtColor = 3, pantsColor = 2 },
        say = "听见山风吹过竹梢和瀑布水声了吗？往西北是青石采场，过溪沿古石阶上去就是千佛石塔和观瀑凉亭！",
      },
    },
  }
  for _, row in ipairs(z.grid) do
    for _, cell in ipairs(row) do
      -- 底图的跨溪标记只代表桥的位置，以桥面走廊决定能否过水。
      if cell.ground == "bridge" then cell.ground = "water" end
    end
  end
  addStoneBridgeCrossings(z, Exterior.zones.mountain)
  self.zones.mountain = z
end


-- 3. 永昌堡东海岸线与灵昆岛潮间带
function World:buildBeachZone()
  local meta = World.ZONES.beach
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    visualWest = Coast.map.visualWest,
    grid = exteriorGrid(meta),
    spawn = Coast.arrivalByBoat,
    portals = {
      { gx = Coast.returnByBoat[1], gy = Coast.returnByBoat[2], r = 1.8, to = "home", spawn = { 44, 15 }, label = "乘乌篷船 · 返回永昌古渡" },
      { gx = Coast.returnByRoad[1], gy = Coast.returnByRoad[2], r = 1.5, to = "home", spawn = { 76, 42 }, label = "沿西岸官道 · 返回东村青石道" },
    },
    npcs = {
      {
        id = "alan", name = "阿澜", role = "守望灯楼记录员", gx = 54, gy = 49,
        app = { hairStyle = 4, hairColor = 3, skinColor = 2, shirtColor = 4, pantsColor = 3 },
        getSay = function(world)
          local repaired, total = world:seawallProgress()
          return "今日" .. world:weatherText() .. "。海塘已修 " .. repaired .. "/" .. total ..
            " 段。第 5 日可去东侧远礁赶海。守堤前先去瑶溪备青石和原木。"
        end,
      },
      {
        id = "fort_watch", name = "阿衡", role = "迎川门值守", gx = 34, gy = 16,
        app = { hairStyle = 2, hairColor = 2, skinColor = 2, shirtColor = 5, pantsColor = 2 },
        say = "从南桥进来便是大街。左边沿上河去右司马第，往北可到宗祠，过右边石桥就是下河。",
      },
      {
        id = "fort_resident", name = "王婶", role = "下河居民", gx = 43, gy = 32,
        app = { hairStyle = 4, hairColor = 2, skinColor = 2, shirtColor = 3, pantsColor = 1 },
        say = "下河这边往北是东昌桥，往东穿过环海门和护城河，便能到沙滩看涨潮。",
      },
    },
  }
  local G = z.grid
  local fort = Coast.map.fort
  local doorways = {}
  for _, gate in ipairs(Coast.map.gates) do
    doorways[gate.y * 100 + gate.x] = true
  end
  for gy = fort.south, fort.north do
    for gx = fort.west, fort.east do
      local wall = gy == fort.south or gy == fort.north or gx == fort.west or gx == fort.east
      if wall and not doorways[gy * 100 + gx] and G[gy][gx].ground ~= "water" then
        G[gy][gx].houseBlock = true
      end
    end
  end
  for gy = Coast.seawall.south, Coast.seawall.north do
    G[gy][Coast.seawall.x].seawallSlot = true
    local group = math.floor((gy - Coast.seawall.south) / 6) + 1
    for gx = Coast.seawall.lowlandWest, Coast.seawall.lowlandEast do
      G[gy][gx].protectedLowland = group
    end
  end
  G[Coast.lighthouse[2]][Coast.lighthouse[1]].obj = { id = "lighthouse", fixed = true }
  G[Coast.altar[2]][Coast.altar[1]].obj = { id = "boss_altar", fixed = true }
  self.zones.beach = z
  self:populateBeachNodes()
end

function World:isLowTide()
  return self.day % 7 == 5
end

local function coastCellKey(gx, gy)
  return tostring(gy * 100 + gx)
end

function World:populateBeachNodes()
  local G = self.zones.beach.grid
  local low = self:isLowTide()
  for index, ebbRow in ipairs(Terrain.beach_ebb) do
    local normalRow = Terrain.beach[index]
    if normalRow ~= ebbRow then
      local row = G[#Terrain.beach - index + 1]
      for gx = 1, #ebbRow do
        local normalTile, ebbTile = normalRow:sub(gx, gx), ebbRow:sub(gx, gx)
        if normalTile ~= ebbTile then
          local cell = row[gx]
          cell.ground = terrainTypes[low and ebbTile or normalTile]
          if cell.ground == "water" then cell.obj = nil end
        end
      end
    end
  end
  local function populate(spots)
    for _, spot in ipairs(spots) do
      local gx, gy = spot[1], spot[2]
      local c = G[gy][gx]
      if self.coastHarvest[coastCellKey(gx, gy)] then
        c.obj = nil
      elseif not c.obj and c.ground ~= "water" then
        c.obj = { id = spot[3], hp = 1 }
      end
    end
  end
  populate(Coast.nearshore)
  if low then populate(Coast.atLowTide) end
  for i, slot in ipairs(Coast.saltBeds) do
    local available = not self.coastStorm.day or self.day > self.coastStorm.day + 1 or self.coastStorm.safe[i]
    local cell = G[slot[2]][slot[1]]
    if available and not self.coastHarvest[coastCellKey(slot[1], slot[2])] then
      if not cell.obj then cell.obj = { id = "salt_pile", hp = 1 } end
    else
      cell.obj = nil
    end
  end
end

function World:serializeCoast()
  local walls = {}
  for gy = Coast.seawall.south, Coast.seawall.north do
    local obj = self.zones.beach.grid[gy][Coast.seawall.x].obj
    if obj then walls[#walls + 1] = { y = gy, level = obj.level or 1 } end
  end
  return { walls = walls, storm = self.coastStorm, harvest = self.coastHarvest, layout = 2 }
end

function World:loadCoast(data)
  if type(data) ~= "table" then
    self:populateBeachNodes()
    return
  end
  local grid = self.zones.beach.grid
  for _, entry in ipairs(type(data.walls) == "table" and data.walls or {}) do
    if type(entry) == "table" and type(entry.y) == "number" and entry.y == math.floor(entry.y)
      and entry.y >= Coast.seawall.south and entry.y <= Coast.seawall.north then
      local level = math.max(1, math.min(3, math.floor(tonumber(entry.level) or 1)))
      grid[entry.y][Coast.seawall.x].obj = { id = "wave_wall", level = level, hp = ({ 3, 5, 10 })[level] }
    end
  end
  if type(data.storm) == "table" and type(data.storm.day) == "number" and type(data.storm.safe) == "table" then
    self.coastStorm = data.storm
  end
  if type(data.harvest) == "table" then
    if data.layout == 2 then
      self.coastHarvest = data.harvest
    else
      for group, oldKeys in pairs(Coast.legacyHarvest) do
        for index, key in ipairs(oldKeys) do
          if data.harvest[tostring(key)] then
            local spot = Coast[group][index]
            self.coastHarvest[coastCellKey(spot[1], spot[2])] = true
          end
        end
      end
    end
  end
  self:populateBeachNodes()
end

-- 寺前街第二阶段：核心地标与跨水结构（北部寺庙群、街口牌坊、南部木栈桥码头与双乌篷船、上下两座跨河石桥）
function World:buildTempleInteriorZone()
  local meta = World.ZONES.temple_interior
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    grid = makeGrid(meta.w, meta.h, "stone_road"),
    spawn = { 12.5, 3 },
    portals = {
      { gx = 12.5, gy = 1.55, r = 1.5, to = "harbor", spawn = { templeDoor[1], 54 }, room = true, walkWidth = 72, walkDirection = -1, label = "走出大雄宝殿 · 返回寺院" },
    },
    prayerCushions = {
      { 7.55, 7.92 }, { 17.43, 7.92 },
      { 7.42, 6.55 }, { 17.58, 6.55 },
      { 7.24, 5.10 }, { 17.73, 5.10 },
    },
  }
  -- Match the stone floor, south threshold, and altar footprint in the room artwork.
  for gy = 1, z.h do
    for gx = 1, z.w do
      local aisle = gx >= 10 and gx <= 15 and gy <= 2
      local floor = gx >= 3 and gx <= 22 and gy >= 3 and gy <= 8
      local side = (gx <= 9 or gx >= 16) and gy >= 9 and gy <= 10
        and gx >= 3 and gx <= 22
      z.grid[gy][gx].houseBlock = not (aisle or floor or side)
    end
  end
  self.zones.temple_interior = z
end

function World:buildHarborZone()
  local meta = World.ZONES.harbor
  local z = {
    id = meta.id, name = meta.name, w = meta.w, h = meta.h, buildable = false,
    grid = exteriorGrid(meta),
    spawn = { 40, 18 },
    portals = {
      { gx = templeDoor[1], gy = templeDoor[2], r = 1.65, to = "temple_interior", room = true, walkWidth = 23, walkDirection = 1, label = "进入大雄宝殿" },
      { gx = 40, gy = 6, r = 2.0, to = "home", spawn = { 47, 17 }, label = "由木栈桥登乌篷船 · 返回永昌古渡" },
    },
    npcs = {
      {
        id = "zhou", name = "周掌柜", role = "寺前街海丝行商",
        gx = 45, gy = 26, shop = true, patrolSpan = 12,
        app = { hairStyle = 5, hairColor = 2, skinColor = 2, shirtColor = 4, pantsColor = 4 },
      },
      {
        id = "yu_dyer", name = "于阿婆", role = "蓝夹缬非遗染坊",
        gx = 59, gy = 33, patrolSpan = 12,
        app = { hairStyle = 4, hairColor = 5, skinColor = 2, shirtColor = 1, pantsColor = 1 },
        say = "原白土布加靛蓝草能印花布。要交蓝夹缬花布委托，就去南岸码头前的海丝商行告示板。",
      },
    },
  }
  addStoneBridgeCrossings(z, Exterior.zones.harbor)
  -- 南部木质栈桥码头甲板可通行走廊（x=1258±46, y=148..480）
  local px, _ = World.tileCenter(39.8, 10)
  z.bridgeWalkZones[#z.bridgeWalkZones + 1] = {
    x1 = px - 44, x2 = px + 44,
    y1 = 150,     y2 = 480,
  }
  self.zones.harbor = z
end

-- 判断世界像素点是否可行走（桥面走廊无空气墙 + 树干/路灯精准贴根椭圆形碰撞，彻底消除方形多余空气墙！）
function World:isWalkable(wx, wy, radius)
  local z = self:current()
  local r = radius or 6

  for _, bounds in ipairs(z.buildingBounds or {}) do
    if wx+r >= bounds[1] and wx-r <= bounds[3] and wy+r*.55 >= bounds[2] and wy-r*.55 <= bounds[4] then
      return false
    end
  end

  -- 1. 严格 2.5D 拱桥碰撞：
  --    - 桥面双栏之间走廊 (bridgeWalkZones) 无阻通行（跨水免检）；
  --    - 桥身其余外围 (南侧护栏/桥腹拱墙/北侧护栏 bridgeBlockZones) 100% 实墙阻挡，绝不可站到桥外或桥洞上！
  if z.bridgeWalkZones then
    for _, bz in ipairs(z.bridgeWalkZones) do
      if wx >= bz.x1 and wx <= bz.x2 and wy >= bz.y1 and wy <= bz.y2 then
        return true
      end
    end
  end
  if z.bridgeBlockZones then
    for _, bb in ipairs(z.bridgeBlockZones) do
      if (wx + r * 0.6) >= bb.x1 and (wx - r * 0.6) <= bb.x2 and (wy + r * 0.5) >= bb.y1 and (wy - r * 0.5) <= bb.y2 then
        return false
      end
    end
  end

  -- 2. 检测树干根部 / 石灯笼 / 路牌的精准小椭圆碰撞（完全可走到树根旁，零大块方形空气墙！）
  if z.trunkColliders then
    for _, tc in ipairs(z.trunkColliders) do
      local dx = (wx - tc.x) / (tc.rx + r * 0.72)
      local dy = (wy - tc.y) / (tc.ry + r * 0.55)
      if dx * dx + dy * dy < 1.0 then
        return false
      end
    end
  end

  -- 3. 基础地形（河水/悬崖/建筑实体/竹篱笆）网格碰撞
  local pts = {
    { wx - r, wy - r * 0.55 }, { wx + r, wy - r * 0.55 },
    { wx - r, wy + r * 0.55 }, { wx + r, wy + r * 0.55 },
  }
  for _, p in ipairs(pts) do
    local gx, gy = World.worldToTile(p[1], p[2])
    local c = self:cell(z, gx, gy)
    if not c then return false end
    if c.ground == "water" or c.ground == "cliff" or c.houseBlock then
      return false
    end
    if c.obj then
      local id = c.obj.id
      if id ~= "clam_spot" and id ~= "mudskipper_spot" then
        return false
      end
    end
  end
  return true
end

-- 当前脚下速度倍率（青石板路 +25%）
function World:speedFactorAt(wx, wy)
  local z = self:current()
  local gx, gy = World.worldToTile(wx, wy)
  local c = self:cell(z, gx, gy)
  if c and c.ground == "stone_road" then return 1.25 end
  return 1.0
end

function World:isTyphoonWarning()
  return (self.day % 7) == 6
end

function World:isTyphoonDay()
  return (self.day % 7) == 0
end

function World:seawallProgress()
  local repaired, strong = 0, 0
  local grid = self.zones.beach.grid
  for gy = Coast.seawall.south, Coast.seawall.north do
    local obj = grid[gy][Coast.seawall.x].obj
    if obj and obj.id == "wave_wall" then
      repaired = repaired + 1
      if (obj.level or 1) >= 2 then strong = strong + 1 end
    end
  end
  return repaired, Coast.seawall.north - Coast.seawall.south + 1, strong
end

function World:coastProtection()
  local safe, protected = {}, 0
  local grid = self.zones.beach.grid
  for group = 1, #Coast.saltBeds do
    local first = Coast.seawall.south + (group - 1) * 6
    safe[group] = true
    for gy = first, first + 5 do
      local obj = grid[gy][Coast.seawall.x].obj
      if not obj or obj.id ~= "wave_wall" then safe[group] = false end
    end
    if safe[group] then protected = protected + 1 end
  end
  return safe, protected
end

function World:weatherText()
  if self:isTyphoonDay() then return "台风大潮夜（注意东岸防浪堤！）" end
  if self:isTyphoonWarning() then return "台风预警 · 风浪渐起" end
  if (self.day % 7) == 5 then return "大退潮日 · 赶海绝佳" end
  return "瓯江晴好"
end

-- 校验网格建造/放置是否合法
function World:canPlace(itemDef, gx, gy, playerGx, playerGy, playerX, playerY)
  local z = self:current()
  if not itemDef or not itemDef.placeable or (not z.buildable and z.id ~= "beach") then return false end
  local c = self:cell(z, gx, gy)
  if not c or c.houseBlock or c.ground == "cliff" then return false end
  if math.abs(gx - playerGx) > 3 or math.abs(gy - playerGy) > 3 then return false end

  if itemDef.kind == "building" then
    local px, py = World.tileCenter(playerGx, playerGy)
    px, py = playerX or px, playerY or py
    local cx, cy = World.tileCenter(gx, gy)
    if math.abs(cx-px) <= World.TILE/2+6 and math.abs(cy-py) <= World.TILE/2+3.3 then return false end
    if not c.obj then
      -- Test exits against the proposed solid tile, including nearby terrain and walls.
      c.obj = { id = itemDef.buildingId }
      local exits = false
      for _, d in ipairs({ {1,0}, {-1,0}, {0,1}, {0,-1} }) do
        local open = true
        for distance = 4, World.TILE, 4 do
          if not self:isWalkable(px+d[1]*distance, py+d[2]*distance) then open = false; break end
        end
        if open then exits = true; break end
      end
      c.obj = nil
      if not exits then return false end
    end
  end

  if z.id == "beach" then
    return itemDef.buildingId == "wave_wall" and c.seawallSlot == true and not c.obj
      and (gx ~= playerGx or gy ~= playerGy)
  end

  if itemDef.kind == "tile_place" then
    if itemDef.groundType == "bridge" then
      return c.ground == "water" and not c.obj
    else
      if c.fixedRoad or c.seawallSlot then return false end
      if c.buildable == false then return false end
      return (c.ground == "grass" or c.ground == "sand" or c.ground == "tilled") and not c.obj and not c.crop
    end
  elseif itemDef.kind == "building" then
    if gx == playerGx and gy == playerGy then return false end
    if c.ground == "water" or c.obj or c.crop or c.fixedRoad then return false end
    if itemDef.buildingId == "wave_wall" then
      return (c.seawallSlot or c.buildable) and true or false
    end
    if c.seawallSlot then return false end
    if SwData.buildable and not c.buildable then return false end
    return true
  end
  return false
end

-- 执行左键操作（工具 / 播种 / 放置方块或工坊）
local recoveredItems = {
  fence = "blk_fence", wave_wall = "blk_wave_wall", lantern = "blk_lantern",
  ou_kiln = "ws_ou_kiln", dye_vat = "ws_dye_vat", fishball_pot = "ws_fishball_pot",
  storage_box = "blk_storage_box",
}

function World:recoverBuilding(inv, gx, gy, playerGx, playerGy)
  local z = self:current()
  local c = self:cell(z, gx, gy)
  if not c or not c.obj or c.obj.fixed then return end
  if not z.buildable and not (z.id == "beach" and c.seawallSlot and c.obj.id == "wave_wall") then return end
  if math.abs(gx-playerGx)>3 or math.abs(gy-playerGy)>3 then return "太远了，走近一点再回收。" end
  local id = recoveredItems[c.obj.id]
  if not id then return end
  if c.obj.id == "wave_wall" and (c.obj.level or 1)>1 then id = id .. "_" .. c.obj.level end
  if not inv:canAdd(id,1) then return "背包已满，腾出一格再回收。" end
  inv:add(id,1)
  c.obj = nil
  self:recalcProsperity()
  return "已回收" .. Items.get(id).name, true
end

function World:useSelectedAt(inv, gx, gy, playerGx, playerGy, playerX, playerY)
  local z = self:current()
  local c = self:cell(z, gx, gy)
  if not c then return nil end
  if math.abs(gx - playerGx) > 2.8 or math.abs(gy - playerGy) > 2.8 then
    return "太远了，走近一点再操作。"
  end

  local slot = inv:selectedSlot()
  if not slot then return nil end
  local item = Items.get(slot.id)
  if not item then return nil end

  -- A. 方块/建筑放置
  if item.placeable then
    if not self:canPlace(item, gx, gy, playerGx, playerGy, playerX, playerY) then
      if z.id == "beach" then return "岸线可在海塘缺口放置防浪石堤。" end
      return z.buildable and "这个网格位置无法放置。" or "请回永昌古渡家园建造。"
    end
    if item.kind == "tile_place" then
      c.ground = item.groundType
      c.reed = nil
    else
      c.obj = { id = item.buildingId, level = item.wallLevel, hp = ({3,5,10})[item.wallLevel or 1] }
      c.reed = nil
    end
    inv:removeFromSlot(inv.selected, 1)
    self:recalcProsperity()
    return "已建成：" .. item.name
  end

  -- B. 播种温州作物
  if item.kind == "seed" then
    if not z.buildable then return "请回白苇渡家园耕地播种。" end
    if c.ground ~= "tilled" or c.crop or c.obj then
      return "请先用【1 旧铁锄】把草地开垦为耕地。"
    end
    c.crop = { id = item.crop, age = 0, watered = false }
    inv:removeFromSlot(inv.selected, 1)
    return "已播下 " .. item.name .. "，记得用【2 木水壶】浇水！"
  end

  -- C. 五大工具交互（恢复旧铁锄开垦功能，严格遵循可耕格校验）
  if item.tool == "hoe" then
    if not z.buildable then return "请回永昌堡家园的可耕平地开垦。" end
    if c.houseBlock or c.obj or c.ground == "water" or c.ground == "cliff" then
      return "这里有建筑或障碍，无法开垦。"
    end
    if c.fixedRoad then
      return "固定主路与通道不可开垦。"
    end
    if c.seawallSlot then
      return "此处为东南待修海堤专用格，请用防浪石堤修补。"
    end
    if SwData.farmable and not c.farmable then
      return "此处属于工坊/浅滩区，非可耕农田（可自由建造设施）。"
    end
    if c.ground == "tilled" then
      return "这块地已经开垦好了，直接选种子播种即可！"
    end
    if c.ground == "grass" then
      c.ground = "tilled"
      self.stamina = math.max(0, self.stamina - 2)
      return "已开垦为温州良田！选【6 瓯柑幼苗】或早茶/靛蓝草即可播种。"
    end
    return "此处地面无法开垦。"
  elseif item.tool == "can" then
    if c.ground == "water" or (c.obj and c.obj.id == "well") then
      self.waterCan = self.maxWaterCan
      return "木水壶已打满清冽井水！（" .. self.waterCan .. "/" .. self.maxWaterCan .. "）"
    end
    if c.crop then
      if c.crop.watered then return "这株作物今天已经浇过水。" end
      if self.waterCan <= 0 then return "水壶空了，去祖宅古水井或鱼塘打水吧！" end
      c.crop.watered = true
      self.waterCan = self.waterCan - 1
      return "已浇水，睡一觉明早就会长大！（余水 " .. self.waterCan .. "）"
    end
    return nil
  elseif item.tool == "axe" then
    if c.obj and (c.obj.id == "bamboo" or c.obj.id == "tree_pine" or c.obj.id == "driftwood") then
      c.obj.hp = (c.obj.hp or 1) - 1
      self.stamina = math.max(0, self.stamina - 3)
      if c.obj.hp <= 0 then
        local drop = c.obj.id == "bamboo" and "mat_bamboo" or "mat_wood"
        local qty = c.obj.id == "bamboo" and 3 or 4
        c.obj = nil
        inv:add(drop, qty)
        return "获得 " .. Items.get(drop).name .. " ×" .. qty
      end
      return "砍伐中..."
    end
    return nil
  elseif item.tool == "hammer" then
    -- 采矿：青石 / 瓯窑瓷土
    if c.obj and (c.obj.id == "rock_node" or c.obj.id == "clay_node") then
      c.obj.hp = (c.obj.hp or 1) - 1
      self.stamina = math.max(0, self.stamina - 3)
      if c.obj.hp <= 0 then
        local drop = c.obj.id == "clay_node" and "mat_clay" or "mat_stone"
        local qty = 3
        c.obj = nil
        inv:add(drop, qty)
        return "采得 " .. Items.get(drop).name .. " ×" .. qty
      end
      return "敲击矿石..."
    end
    if c.obj then return self:recoverBuilding(inv, gx, gy, playerGx, playerGy) end
    if z.buildable and not c.houseBlock and (c.ground == "stone_road" or c.ground == "bridge") and gy < 24 and (gx < 20 or gx > 23) then
      local backId = c.ground == "bridge" and "blk_wood_bridge" or "blk_stone_road"
      c.ground = c.ground == "bridge" and "water" or "grass"
      inv:add(backId, 1)
      return "已撬起回收：" .. Items.get(backId).name
    end
    return nil
  elseif item.tool == "rake" then
    if c.obj then
      local dropMap = {
        clam_spot = { "sea_clam", 2 },
        mudskipper_spot = { "sea_mudskipper", 1 },
        laver_rock = { "sea_laver", 2 },
        salt_pile = { "sea_salt", 2 },
        driftwood = { "mat_wood", 2 },
        herb_node = { "mat_herb", 1 },
      }
      local pair = dropMap[c.obj.id]
      if not pair then return nil end
      if z.id == "beach" then
        if not inv:canAdd(pair[1], pair[2]) then return "背包装不下这份渔获，清出位置后再采。" end
        self.coastHarvest[coastCellKey(gx, gy)] = true
      end
      c.obj = nil
      inv:add(pair[1], pair[2])
      self.stamina = math.max(0, self.stamina - 2)
      return "赶海收获：" .. Items.get(pair[1]).name .. " ×" .. pair[2], z.id == "beach"
    end
    return nil
  elseif item.stamina and item.stamina > 0 then
    -- 吃温州食物同时恢复体力与生命（轻度生存补给闭环！）
    if self.stamina < self.maxStamina or self.hp < self.maxHp then
      self.stamina = math.min(self.maxStamina, self.stamina + item.stamina)
      self.hp = math.min(self.maxHp, self.hp + math.floor(item.stamina * 0.8))
      inv:removeFromSlot(inv.selected, 1)
      return "品尝" .. item.name .. "，恢复体力 +" .. item.stamina .. "、生命 +" .. math.floor(item.stamina * 0.8) .. "！"
    end
  end
  return nil
end

-- 工坊实时计时推进
function World:updateWorkshops(dt)
  local z = self.zones.home
  for gy = 1, z.h do
    for gx = 1, z.w do
      local obj = z.grid[gy][gx].obj
      if obj and obj.timer and obj.timer > 0 then
        obj.timer = math.max(0, obj.timer - dt)
      end
    end
  end
end

function World:nearSceneLandmark(gx, gy)
  for _, site in ipairs(Landmarks[self.zoneId] or {}) do
    if math.abs(site[1] - gx) <= 1 and math.abs(site[2] - gy) <= 1 then
      return Landmarks.hints[site[3]]
    end
  end
end

function World:interactLandmark(id, inv)
  if Landmarks.readings[id] then return Landmarks.readings[id] end
  local story = self.story
  if id == "mountain_trail" then
    return "【瑶溪山径】西坡竹林取木竹，北山采青石，过桥到东岸采瓷土。沿上游石桥可到千佛塔山亭。"
  elseif id == "quarry_board" then
    return "【青石矿场】选匠作锤敲青石。用 3 块青石与 1 根原木可合成一段防浪石堤。"
  elseif id == "temple_order" then
    if story.templeDay == self.day then return "【山亭备料】今日的瓷土已入箱，明日再来。" end
    local cost = { { id = "mat_clay", count = 3 } }
    if not inv:consumeAll(cost) then return "【山亭备料】带来 3 份瓯窑瓷土，报酬 48 文。" end
    story.templeDay = self.day
    self.money = self.money + 48
    return "已交给山亭瓯窑瓷土×3，获得 48 文。", true
  elseif id == "tide_board" then
    return "【潮汐牌】" .. self:weatherText() .. "。近滩每日可采。每轮第 5 日可到远礁，第 6 日涨潮。"
  elseif id == "coast_supply" then
    if story.coastSupplies then return "【守望营地】首批修堤物资已领。青石和原木可由瑶溪补充。" end
    if not inv:canAdd("blk_wave_wall", 2) then return "背包需要留出位置，才能领取两段防浪石堤。" end
    inv:add("blk_wave_wall", 2)
    story.coastSupplies = true
    return "领到防浪石堤×2。选中石堤，点海塘基座上的橙框修补。", true
  elseif id == "seawall_board" then
    local repaired, total = self:seawallProgress()
    local _, protected = self:coastProtection()
    return "【海塘告示】已修 " .. repaired .. "/" .. total .. " 段，保护 " .. protected
      .. "/3 处盐池。每补齐相邻 6 格就能护住一池。"
  elseif id == "guild_board" then
    if story.orderDay == self.day then return "【海丝商行】今日委托已交付，明日再来。" end
    local completed = story.orders or 0
    local order = Landmarks.commissions[completed % #Landmarks.commissions + 1]
    if not inv:consumeAll({ { id = order.item, count = order.count } }) then
      return "【" .. order.name .. "】需要 " .. Items.get(order.item).name .. "×" .. order.count
        .. "，报酬 " .. order.pay .. " 文。"
    end
    self.money = self.money + order.pay
    story.orders, story.orderDay = completed + 1, self.day
    return "已交付「" .. order.name .. "」，获得 " .. order.pay .. " 文。累计完成 " .. story.orders .. " 笔委托。", true
  elseif id == "festival_board" then
    if story.festival then return "【拦街福】古渡复航，寺前街的灯会继续开放。" end
    if not story.defendedCoast or (story.orders or 0) < #Landmarks.commissions then
      return "【拦街福】守住至少一处盐池，并完成商行的三项非遗委托，即可来此点亮街灯。"
    end
    story.festival = true
    return "【拦街福】灯火顺塘河亮起，寺前街迎来复航后的第一个灯会！", true
  end
end

-- 按 E 与附近格交互（采摘成熟作物/瓯柑树、操作温州工坊、出货箱卖货、古水井打水）
function World:interactNearby(inv, gx, gy)
  local z = self:current()
  for dy = -1, 1 do
    for dx = -1, 1 do
      local c = self:cell(z, gx + dx, gy + dy)
      if c then
        if c.obj and c.obj.sceneLandmark then return self:interactLandmark(c.obj.id, inv) end
        -- 1. 收获成熟作物
        if c.crop then
          local def = Items.CROPS[c.crop.id]
          if def and c.crop.age >= def.days then
            inv:add(def.yieldId, def.yieldCount)
            if def.regrow then
              c.crop.age = def.days - def.regrow
            else
              c.crop = nil
            end
            return "丰收！" .. Items.get(def.yieldId).name .. " ×" .. def.yieldCount
          end
        end
        -- 2. 采摘家园瓯柑果树
        if c.obj and c.obj.id == "tree_ougan" and c.obj.fruit then
          c.obj.fruit = false
          inv:add("crop_ougan", 2)
          return "从瓯柑树采下 温州瓯柑 ×2！"
        end
        -- 3. 采摘山崖铁皮石斛
        if c.obj and c.obj.id == "herb_node" then
          if not inv:canAdd("mat_herb", 1) then return "背包装不下铁皮石斛。" end
          c.obj = nil
          inv:add("mat_herb", 1)
          return "采得瑶溪崖壁珍品 铁皮石斛 ×1！", true
        end
        -- 4. 古水井灌满水
        if c.obj and c.obj.id == "well" then
          self.waterCan = self.maxWaterCan
          return "已从古水井灌满清水！"
        end
        -- 4.5 COC 阶梯升级：守望航灯楼 & 防浪大坝原地刷墙升级
        if c.obj and c.obj.id == "lighthouse" then
          return self:upgradeLighthouse(inv), true
        end
        if c.obj and c.obj.id == "wave_wall" then
          return self:upgradeDamObj(c.obj, inv), true
        end
        if c.obj and c.obj.id == "boss_altar" then
          return "SUMMON_BOSS", false
        end
        -- 5. 门口出货樟木箱（卖出当前手持物产换铜钱）
        if c.obj and c.obj.id == "shipping_bin" then
          local slot = inv:selectedSlot()
          local item = slot and Items.get(slot.id)
          if item and item.sell and item.kind ~= "tool" then
            local earned = item.sell * slot.count
            self.money = self.money + earned
            local name, cnt = item.name, slot.count
            inv:removeFromSlot(inv.selected, cnt)
            return "已装入出货箱卖出 " .. name .. "×" .. cnt .. "，进账 +" .. earned .. " 文！", true
          else
            return "手持农产品/渔获/温州工艺品按 E，可立刻装箱换成铜钱！"
          end
        end
        -- 5.2 院口仓房可用仓箱（手持非工具存入，空手或手持工具按 E 取出）
        if c.obj and c.obj.id == "storage_box" then
          self.storage = self.storage or {}
          local slot = inv:selectedSlot()
          local item = slot and Items.get(slot.id)
          if item and item.kind ~= "tool" then
            local cnt = slot.count
            self.storage[item.id] = (self.storage[item.id] or 0) + cnt
            inv:removeFromSlot(inv.selected, cnt)
            local total = 0
            for _, q in pairs(self.storage) do total = total + q end
            return "已存入仓房：" .. item.name .. "×" .. cnt .. "（仓内共 " .. total .. " 件）", true
          else
            for sid, q in pairs(self.storage) do
              if q and q > 0 then
                local sdef = Items.get(sid)
                inv:add(sid, q)
                self.storage[sid] = nil
                return "已从仓房取出：" .. (sdef and sdef.name or sid) .. "×" .. q, true
              end
            end
            return "仓房目前空着：手持原料/农产/种子按 E 存入，空手按 E 取出！"
          end
        end
        -- 5.3 院口告示牌 & 东南渡口牌（简洁信息交互）
        if c.obj and c.obj.id == "notice_board" then
          local repaired, total = self:seawallProgress()
          return "【院口告示】" .. self:weatherText() .. " · 东海外海塘已修 " .. repaired .. "/" .. total .. " 段 · 东侧仓房存货，西侧工坊烧窑。"
        end
        if c.obj and c.obj.id == "dock_sign" then
          return "【渡口牌】" .. self:weatherText() .. " · 大乌篷船可去东海岸线，顺塘河也可前往寺前街交易。"
        end
        if c.obj and c.obj.id == "dock_crate" then
          return "【码头小卸货台】出海归来可在此休整，沿主路回祖宅仓房存货或门前出货。"
        end
        -- 6. 温州三大工坊加工与收取
        if c.obj and Recipes.WORKSHOP[c.obj.id] then
          local ws = Recipes.WORKSHOP[c.obj.id]
          if c.obj.output then
            if (c.obj.timer or 0) <= 0 then
              local outId, outCnt = c.obj.output, c.obj.outCount or 1
              c.obj.output, c.obj.timer = nil, nil
              inv:add(outId, outCnt)
              return "工坊出炉！获得 " .. Items.get(outId).name .. " ×" .. outCnt
            else
              return ws.label .. "加工中，还剩 " .. math.ceil(c.obj.timer) .. " 秒（睡一觉也会立刻完工）"
            end
          else
            local matched = nil
            if ws.cost and inv:hasAll(ws.cost) then
              matched = ws.cost
            elseif ws.altCost then
              for _, opt in ipairs(ws.altCost) do
                if inv:hasAll(opt) then matched = opt; break end
              end
            end
            if matched then
              inv:consumeAll(matched)
              c.obj.output = ws.output
              c.obj.outCount = ws.count
              c.obj.timer = ws.duration
              return "开始" .. ws.label .. "！（约 " .. ws.duration .. " 秒或明早出炉）"
            else
              local needText = {}
              local refCost = ws.cost or ws.altCost[1]
              for _, r in ipairs(refCost) do
                needText[#needText + 1] = Items.get(r.id).name .. "×" .. r.count
              end
              return ws.label .. "原料不足，需要：" .. table.concat(needText, " + ")
            end
          end
        end
      end
    end
  end
  return nil
end

-- COC 阶梯升级系统：庇护所(1->4)、守望灯楼(1->3)、东海防浪大坝原地刷墙(1->3)
World.SHELTER_NAMES = { "Lv.1 木瓦老屋", "Lv.2 永昌马头墙民居", "Lv.3 永昌堡大院", "Lv.4 永昌宋韵坚城府" }
World.SHELTER_COSTS = {
  [2] = { money = 120, items = { { id = "mat_wood", count = 8 }, { id = "mat_stone", count = 8 } } },
  [3] = { money = 300, items = { { id = "mat_stone", count = 14 }, { id = "mat_tide_core", count = 1 } } },
  [4] = { money = 600, items = { { id = "mat_stone", count = 20 }, { id = "mat_tide_core", count = 2 } } },
}

World.LIGHTHOUSE_NAMES = { "Lv.1 旧木灯架", "Lv.2 青石望潮灯楼", "Lv.3 永昌千灯守望塔" }
World.LIGHTHOUSE_COSTS = {
  [2] = { money = 100, items = { { id = "mat_stone", count = 6 }, { id = "mat_bamboo", count = 4 } } },
  [3] = { money = 280, items = { { id = "mat_stone", count = 12 }, { id = "mat_tide_core", count = 1 } } },
}

function World:upgradeShelter(inv)
  local nextLv = self.shelterLevel + 1
  local req = World.SHELTER_COSTS[nextLv]
  if not req then return "庇护所已满级【Lv.4 永昌宋韵坚城府】，可抵御一切超级台风！" end
  if self.money < req.money or not inv:hasAll(req.items) then
    local parts = { req.money .. "文" }
    for _, c in ipairs(req.items) do parts[#parts + 1] = Items.get(c.id).name .. "×" .. c.count end
    return "升级至 " .. World.SHELTER_NAMES[nextLv] .. " 需要：" .. table.concat(parts, " + ")
  end
  self.money = self.money - req.money
  inv:consumeAll(req.items)
  self.shelterLevel = nextLv
  self.maxHp = 100 + (nextLv - 1) * 25
  self.hp = self.maxHp
  self.maxStamina = 100 + (nextLv - 1) * 20
  self.stamina = self.maxStamina
  self:recalcProsperity()
  return "庇护所升级成功！【" .. World.SHELTER_NAMES[nextLv] .. "】抗台风力与血量上限大幅提升！"
end

function World:upgradeLighthouse(inv)
  local nextLv = self.lighthouseLevel + 1
  local req = World.LIGHTHOUSE_COSTS[nextLv]
  if not req then return "守望航灯楼已满级【Lv.3 永昌千灯守望塔】，全图照破海雾！" end
  if self.money < req.money or not inv:hasAll(req.items) then
    local parts = { req.money .. "文" }
    for _, c in ipairs(req.items) do parts[#parts + 1] = Items.get(c.id).name .. "×" .. c.count end
    return "升级至 " .. World.LIGHTHOUSE_NAMES[nextLv] .. " 需要：" .. table.concat(parts, " + ")
  end
  self.money = self.money - req.money
  inv:consumeAll(req.items)
  self.lighthouseLevel = nextLv
  self:recalcProsperity()
  return "守望灯楼升级成功！【" .. World.LIGHTHOUSE_NAMES[nextLv] .. "】寺前街交易收购价提升，台风与海煞提前预警！"
end

function World:upgradeDamObj(obj, inv)
  local lv = obj.level or 1
  if lv >= 3 then return "此段防浪大坝已满级【Lv.3 镇海巨石城堞大坝（自带火盆反伤）】！" end
  if lv == 1 then
    if self.money >= 30 and inv:hasAll({ { id = "mat_stone", count = 3 } }) then
      self.money = self.money - 30
      inv:consumeAll({ { id = "mat_stone", count = 3 } })
      obj.level = 2; obj.hp = 5
      self:recalcProsperity()
      return "大坝原地升级为【Lv.2 永昌青石防浪堤】（可撞晕海煞 Boss！）"
    end
    return "升至 Lv.2 青石防浪堤需要：30文 + 温州青石×3"
  else
    if self.money >= 80 and inv:hasAll({ { id = "mat_stone", count = 5 }, { id = "mat_tide_core", count = 1 } }) then
      self.money = self.money - 80
      inv:consumeAll({ { id = "mat_stone", count = 5 }, { id = "mat_tide_core", count = 1 } })
      obj.level = 3; obj.hp = 10
      self:recalcProsperity()
      return "大坝原地升级为【Lv.3 镇海巨石城堞大坝】（免疫超级台风 + Boss撞击反伤！）"
    end
    return "升至 Lv.3 镇海城堞大坝需要：80文 + 温州青石×5 + 镇海青石核×1（击退海煞掉落）"
  end
end

function World:countDams()
  local total, _, strong = self:seawallProgress()
  return total, strong
end

function World:recalcProsperity()
  local z = self.zones.home
  local p = 0
  for gy = 1, z.h do
    for gx = 1, z.w do
      local obj = z.grid[gy][gx].obj
      if obj then
        if obj.id == "ou_kiln" or obj.id == "dye_vat" or obj.id == "fishball_pot" then p = p + 10
        elseif obj.id == "wave_wall" or obj.id == "lantern" then p = p + 4
        elseif obj.id == "fence" then p = p + 1 end
      end
      if z.grid[gy][gx].crop then p = p + 2 end
    end
  end
  self.prosperity = p
end

-- 睡木床推进到次日（作物生长、工坊立刻完工、外区资源再生、台风夜防浪结算）
function World:sleepNextDay(inv)
  local wasTyphoon = self:isTyphoonDay()
  self.day = self.day + 1
  self.stamina = self.maxStamina
  self.coastHarvest = {}

  local z = self.zones.home
  local grown, finishedWs = 0, 0
  for gy = 1, z.h do
    for gx = 1, z.w do
      local c = z.grid[gy][gx]
      if c.crop and c.crop.watered then
        c.crop.age = c.crop.age + 1
        c.crop.watered = false
        grown = grown + 1
      end
      if c.obj then
        if c.obj.id == "tree_ougan" then c.obj.fruit = true end
        if c.obj.timer and c.obj.timer > 0 then
          c.obj.timer = 0
          finishedWs = finishedWs + 1
        end
      end
    end
  end

  local stormReport
  if wasTyphoon then
    local safe, protected = self:coastProtection()
    self.coastStorm = { day = self.day, safe = safe }
    if protected > 0 then self.story.defendedCoast = true end
    local bonus = protected * 40
    self.money = self.money + bonus
    local rating = ({ "待抢修", "初守", "稳守", "全线守住" })[protected + 1]
    stormReport = "海塘结算 · " .. rating .. " · 护住 " .. protected .. "/3 处盐池"
    if bonus > 0 then stormReport = stormReport .. " · +" .. bonus .. " 文" end
    if protected < 3 then stormReport = stormReport .. " · 受损盐池停产两天" end
  end
  self:populateBeachNodes()
  self:recalcProsperity()

  local msg = "第 " .. self.day .. " 天清晨（" .. self:weatherText() .. "）"
  if grown > 0 then msg = msg .. " · " .. grown .. "格作物长大了" end
  if finishedWs > 0 then msg = msg .. " · " .. finishedWs .. "座工坊出炉" end
  if stormReport then msg = msg .. " · " .. stormReport end
  return msg
end

-- 仅序列化主家园网格差异（轻量化 JSON 存档）
function World:serializeHomeGrid()
  local z = self.zones.home
  local cells = {}
  for gy = 1, z.h do
    for gx = 1, z.w do
      local c = z.grid[gy][gx]
      if not c.houseBlock then
        local entry = nil
        if c.ground == "tilled" or c.ground == "stone_road" or c.ground == "bridge" or c.crop or c.obj then
          entry = {
            gx = gx, gy = gy, ground = c.ground,
            crop = c.crop,
            obj = c.obj,
          }
          cells[#cells + 1] = entry
        end
      end
    end
  end
  return cells
end

function World:loadHomeGrid(cells)
  if type(cells) ~= "table" then return end
  local z = self.zones.home
  -- 先清理可变的 obj/crop
  for gy = 1, z.h do
    for gx = 1, z.w do
      local c = z.grid[gy][gx]
      if not c.houseBlock then
        c.crop = nil
        if c.obj and not c.obj.fixed then c.obj = nil end
      end
    end
  end
  for _, e in ipairs(cells) do
    local c = self:cell(z, e.gx, e.gy)
    if c and not c.houseBlock and c.ground ~= "water" then
      if e.ground == "tilled" and c.farmable and not c.fixedRoad and not c.seawallSlot then
        c.ground = "tilled"
      elseif e.ground and e.ground ~= "tilled" and not c.fixedRoad then
        c.ground = e.ground
      end
      if e.crop and c.ground == "tilled" then
        c.crop = e.crop
      end
      if e.obj and not e.obj.fixed and not (c.obj and c.obj.fixed) then
        c.obj = e.obj
      end
    end
  end
  self:recalcProsperity()
end

return World
