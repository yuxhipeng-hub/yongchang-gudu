-- 《永昌古渡》最高标准 2.5D 五层立体渲染与高台高程引擎
-- 核心解决：多级台地高差(z) + 严格 Y-Sort 前后遮挡 + 门楼/树冠头顶前景遮挡(Overhang) + 柔和暖光与台风氛围
local Dora = require("Dora")
local S = require("scenery")
local V = Dora.Vec2

local LayeredWorld = {}
LayeredWorld.__index = LayeredWorld

function LayeredWorld.new(worldRoot)
  local self = setmetatable({
    root = worldRoot,
    -- 5 层 2.5D 立体渲染层级（把 2D 玩出 3D 纵深感的核心架构！）
    l1_water    = Dora.Node(), -- L1: 底层瓯江动态水波
    l2_terrain  = Dora.Node(), -- L2: Tiled .tmx 多级台地崖壁 / 青石阶梯 / 手绘过渡地皮
    l3_ysort    = Dora.Node(), -- L3: 动态 Y-Sort 实体层（主角/NPC/祖宅/连体围墙/门柱/灯楼/大坝/Boss）
    l4_overhang = Dora.Node(), -- L4: 前景屋檐与门楼顶层（人物穿过门洞/走入树荫时遮住头顶，产生强烈3D感！）
    l5_lighting = Dora.Node(), -- L5: 灯笼暖红柔光晕 / 飘浮微尘 / 台风云影
    overhangItems = {},        -- 记录支持“人物在背后自动柔和半透明”的门楼顶/树冠
    terraces = {},             -- 多级高台定义：{ x1, y1, x2, y2, z }
    stairs = {},               -- 连接高台的石阶斜坡：{ x1, y1, x2, y2, dir, zLow, zHigh }
    arches = {},               -- 2.5D 拱桥高程曲线：{ x1, y1, x2, y2, zMax }
  }, LayeredWorld)

  self.l1_water.order    = 0
  self.l2_terrain.order  = 10
  self.l3_ysort.order    = 20
  self.l4_overhang.order = 30
  self.l5_lighting.order = 40

  worldRoot:addChild(self.l1_water)
  worldRoot:addChild(self.l2_terrain)
  worldRoot:addChild(self.l3_ysort)
  worldRoot:addChild(self.l4_overhang)
  worldRoot:addChild(self.l5_lighting)
  return self
end

function LayeredWorld:clear()
  self.l1_water:removeAllChildren()
  self.l2_terrain:removeAllChildren()
  self.l3_ysort:removeAllChildren()
  self.l4_overhang:removeAllChildren()
  self.l5_lighting:removeAllChildren()
  self.overhangItems = {}
end

-- 配置永昌堡多级高台、青石阶梯与 2.5D 拱桥拱高曲线（单位：世界像素）
function LayeredWorld:setElevationZones(terraces, stairs, arches)
  self.terraces = terraces or {}
  self.stairs = stairs or {}
  self.arches = arches or {}
end

-- 查询任意世界坐标 (wx, wy) 的 2.5D 高程 z（登石阶抬升 + 过青石拱桥顺弧爬坡！）
function LayeredWorld:elevationAt(wx, wy)
  for _, ar in ipairs(self.arches or {}) do
    if wx >= ar.x1 and wx <= ar.x2 and wy >= ar.y1 and wy <= ar.y2 then
      local cx = (ar.x1 + ar.x2) * 0.5
      local half = math.max(1, (ar.x2 - ar.x1) * 0.5)
      local distance = math.abs(wx - cx)
      if ar.deckProfile then
        local laneY = wy - ar.centerY
        for i = 2, #ar.deckProfile do
          local from, to = ar.deckProfile[i - 1], ar.deckProfile[i]
          if distance <= to[1] then
            local t = (distance - from[1]) / (to[1] - from[1])
            local height = from[2] + (to[2] - from[2]) * t
            local blend = math.min(1, (half - distance) / 32)
            -- Compress the collision lane onto the visible strip between the rails.
            local lift = height - laneY * 0.8 * blend
            if ar.taperBanks then
              local edge = math.min(wy - ar.y1, ar.y2 - wy)
              lift = lift * math.min(1, edge / 8)
            end
            return lift
          end
        end
      elseif distance < half then
        local u = distance / half
        return (ar.zMax or 10) * (math.cos(u * math.pi * 0.5) ^ 1.35)
      end
    end
  end
  for _, st in ipairs(self.stairs) do
    if wx >= st.x1 and wx <= st.x2 and wy >= st.y1 and wy <= st.y2 then
      local t = 0
      if st.dir == "west_up" then
        t = (st.x2 - wx) / math.max(1, st.x2 - st.x1)
      elseif st.dir == "east_up" then
        t = (wx - st.x1) / math.max(1, st.x2 - st.x1)
      elseif st.dir == "north_up" then
        t = (wy - st.y1) / math.max(1, st.y2 - st.y1)
      end
      t = math.max(0, math.min(1, t))
      return st.zLow + (st.zHigh - st.zLow) * t
    end
  end
  for _, tr in ipairs(self.terraces) do
    if wx >= tr.x1 and wx <= tr.x2 and wy >= tr.y1 and wy <= tr.y2 then
      return tr.z or 0
    end
  end
  return 0
end

-- 原生加载 Tiled .tmx 多图层地图（Point 锐利像素过滤）
function LayeredWorld:loadTMX(tmxPath)
  if not Dora.Content:exist(tmxPath) then return false end
  local tmx = Dora.TileNode(tmxPath)
  tmx.filter = "Point"
  tmx.order = 0
  self.l2_terrain:addChild(tmx)
  return true
end

-- 添加立体双层可穿行建筑（支持把下半主体 baseNode 与上半屋檐一起联动整模型透视淡出；严格像素边缘对齐防闪影！）
function LayeredWorld:addOverhangSprite(path, x, y, targetW, anchorY, coverBox, extraNodes)
  if not Dora.Content:exist(path) then return nil end
  local sp = Dora.Sprite(path)
  if not sp then return nil end
  sp.filter = "Point"
  local ax, ay = 0.5, anchorY or 0.0
  sp.anchor = V(ax, ay)
  if targetW and sp.width > 0 then
    sp.scaleX = targetW / sp.width
    sp.scaleY = sp.scaleX
  end
  local px = math.floor(x + 0.5)
  local py = math.floor(y + 0.5)
  if ax == 0.5 and (math.floor(sp.width * sp.scaleX + 0.5) % 2 == 1) then px = px + 0.5 end
  if ay == 0.5 and (math.floor(sp.height * sp.scaleY + 0.5) % 2 == 1) then py = py + 0.5 end
  sp.position = V(px, py)
  self.l4_overhang:addChild(sp)
  if coverBox then
    local nodes = { sp }
    if extraNodes then
      for _, n in ipairs(extraNodes) do
        if n then nodes[#nodes + 1] = n end
      end
    end
    self.overhangItems[#self.overhangItems + 1] = { sp = sp, nodes = nodes, box = coverBox }
  end
  return sp
end

-- 注册任意节点组（如古榕树冠 Grid + 树干 Sprite），人物走到背后时整个模型同步平滑透视淡出！
function LayeredWorld:registerOverhangNode(nodeOrList, coverBox)
  if not nodeOrList or not coverBox then return end
  local nodes = (type(nodeOrList) == "table") and nodeOrList or { nodeOrList }
  local primary = nodes[1]
  if not primary then return end
  self.overhangItems[#self.overhangItems + 1] = { sp = primary, nodes = nodes, box = coverBox }
end

-- 添加灯笼柔光晕（L5 氛围层，给夜晚与台风天提供温暖层次）
function LayeredWorld:addWarmGlow(x, y, radius, alpha)
  local g = S.draw(self.l5_lighting, 1)
  g:drawDot(V(x, y), radius or 38, S.ink(0xffb85c, alpha or 42))
  g:drawDot(V(x, y), (radius or 38) * 0.52, S.ink(0xffe08a, (alpha or 42) + 25))
  return g
end

-- 每帧更新遮挡透视：人物走到大树或建筑背后时，整个模型（树冠+树干 / 屋顶+墙体）同步平滑透视淡出，离开即恢复！
function LayeredWorld:updateOcclusion(playerX, playerY, dt)
  local alphaRate = math.min(1, (dt or 0.016) * 12)
  for _, item in ipairs(self.overhangItems) do
    local b = item.box
    local inside = playerX >= b.x1 and playerX <= b.x2 and playerY >= b.y1 and playerY <= b.y2
    local target = inside and (b.fade or 0.36) or 1.0
    local cur = item.sp.opacity or 1.0
    local nextOp = (math.abs(target - cur) < 0.01) and target or (cur + (target - cur) * alphaRate)
    if item.nodes then
      for _, n in ipairs(item.nodes) do
        if n then n.opacity = nextOp end
      end
    else
      item.sp.opacity = nextOp
    end
  end
end

return LayeredWorld
