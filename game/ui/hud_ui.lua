-- 仿《星露谷物语》经典暖木羊皮纸布局 HUD（右上日历金币 / 右下竖排体力水壶 / 底部大号红框快捷栏 / 左上功能钮）
local Dora = require("Dora")
local S = require("scenery")
local UI = require("pixel_ui")
local Items = require("data.items")
local Recipes = require("data.recipes")
local IconDraw = require("systems.icon_draw")
local Inventory = require("systems.inventory")
local V = Dora.Vec2

local HudUI = {}
HudUI.__index = HudUI

function HudUI.new(parent)
  local self = setmetatable({
    root = Dora.Node(),
    w = 1280,
    h = 720,
    uiScale = 1,
    modal = nil,
    swapSlot = nil,
    toast = "",
    toastTimer = 0,
    hint = "",
    hotbarRects = {},
    navBtns = {},
  }, HudUI)

  self.root.order = 30
  parent:addChild(self.root)

  self.baseDraw = S.draw(self.root, 0)
  self.iconDraw = S.draw(self.root, 1)
  self.textLayer = Dora.Node()
  self.textLayer.order = 2
  self.root:addChild(self.textLayer)

  self.modalDraw = S.draw(self.root, 10)
  self.modalIcon = S.draw(self.root, 11)
  self.mapPreviewLayer = Dora.Node()
  self.mapPreviewLayer.order = 11
  self.mapPreviewLayer.visible = false
  self.root:addChild(self.mapPreviewLayer)
  self.mapMarkers = S.draw(self.mapPreviewLayer, 1)
  self.modalTextLayer = Dora.Node()
  self.modalTextLayer.order = 12
  self.root:addChild(self.modalTextLayer)

  -- 右上角星露谷日历 & 金币铭牌
  self.lblZone = UI.text(self.textLayer, "", 16, 0, 0, UI.ink, 0)
  self.lblDay = UI.text(self.textLayer, "", 15, 0, 0, UI.inkSoft, 0)
  self.lblMoney = UI.text(self.textLayer, "", 18, 0, 0, UI.goldDark, 1)

  -- 右上角星露谷式视角缩放条 ([-] 视角 2.0x [+])
  self.lblZoomMinus = UI.text(self.textLayer, "-", 20, 0, 0, UI.white, 0.5)
  self.lblZoomVal   = UI.text(self.textLayer, "视角 2.0x", 14, 0, 0, UI.ink, 0.5)
  self.lblZoomPlus  = UI.text(self.textLayer, "+", 20, 0, 0, UI.white, 0.5)

  -- 右下角竖排血量/体力/水壶标签
  self.lblHP = UI.text(self.textLayer, "血", 14, 0, 0, UI.white, 0.5)
  self.lblE = UI.text(self.textLayer, "体", 14, 0, 0, UI.white, 0.5)
  self.lblW = UI.text(self.textLayer, "水", 14, 0, 0, UI.white, 0.5)
  -- 左上角 COC 核心等级简报 + Boss 血条标题
  self.lblFort = UI.text(self.textLayer, "", 13, 0, 0, UI.ink, 0)
  self.lblBoss = UI.text(self.textLayer, "", 15, 0, 0, UI.white, 0.5)

  -- 左上角 4 个暖木功能按钮
  self.navLabels = {}
  local navDefs = {
    { id = "backpack", text = "背包 B" },
    { id = "craft", text = "建造 C" },
    { id = "map", text = "地图 M" },
    { id = "codex", text = "图鉴 K" },
  }
  for i, d in ipairs(navDefs) do
    self.navLabels[i] = { id = d.id, lbl = UI.text(self.textLayer, d.text, 15, 0, 0, UI.white, 0.5) }
  end

  -- 底部快捷栏与浮条
  self.lblHeld = UI.text(self.textLayer, "", 16, 0, 0, UI.ink, 0.5)
  self.lblHint = UI.text(self.textLayer, "", 15, 0, 0, UI.ink, 0.5)
  self.lblToast = UI.text(self.textLayer, "", 16, 0, 0, UI.ink, 0.5)

  self.hotCounts = {}
  self.hotKeys = {}
  for i = 1, Inventory.HOTBAR_SIZE do
    self.hotKeys[i] = UI.text(self.textLayer, tostring(i), 13, 0, 0, UI.inkSoft, 0)
    self.hotCounts[i] = UI.text(self.textLayer, "", 15, 0, 0, UI.ink, 1)
  end

  -- 弹窗复用文本池
  self.modalTitle = UI.text(self.modalTextLayer, "", 24, 0, 0, UI.ink, 0.5)
  self.modalSub = UI.text(self.modalTextLayer, "", 14, 0, 0, UI.inkSoft, 0.5)
  self.modalFooter = UI.text(self.modalTextLayer, "", 15, 0, 0, UI.mint, 0.5)
  self.pool = {}
  for i = 1, 64 do
    local lbl = UI.text(self.modalTextLayer, "", 14, 0, 0, UI.ink, 0)
    lbl.visible = false
    self.pool[i] = lbl
  end

  return self
end

function HudUI:say(msg, sec)
  self.toast = msg or ""
  self.toastTimer = sec or 3.2
end

function HudUI:setHint(msg)
  self.hint = msg or ""
end

function HudUI:toggleModal(kind)
  self.modal = (self.modal == kind) and nil or kind
  self.swapSlot = nil
end

function HudUI:closeModal()
  self.modal = nil
  self.swapSlot = nil
  self.mapPreviewLayer.visible = false
end

function HudUI:layout(w, h)
  self.w, self.h = w, h
  -- 响应式放大：1080p 屏幕下自动放大 UI，绝不缩成芝麻！
  local sc = math.max(1.0, math.min(1.5, h / 700))
  self.uiScale = sc

  -- 左上角 4 个暖木功能按钮
  self.navBtns = {}
  local bw, bh, bgap = math.floor(82 * sc), math.floor(38 * sc), math.floor(8 * sc)
  local lx0, ly0 = -w / 2 + 18, h / 2 - 18 - bh
  for i, n in ipairs(self.navLabels) do
    local bx = lx0 + (i - 1) * (bw + bgap)
    self.navBtns[i] = { id = n.id, x = bx, y = ly0, w = bw, h = bh }
    n.lbl.position = V(bx + bw / 2, ly0 + bh / 2)
  end

  -- 右上角：星露谷经典大号羊皮纸日历 + 金币牌
  local cw, ch = math.floor(260 * sc), math.floor(112 * sc)
  local cx, cy = w / 2 - 18 - cw, h / 2 - 18 - ch
  self.calBox = { x = cx, y = cy, w = cw, h = ch }
  self.lblZone.position = V(cx + 46, cy + ch - 26 * sc)
  self.lblDay.position = V(cx + 46, cy + ch - 52 * sc)
  self.lblMoney.position = V(cx + cw - 18, cy + 24 * sc)

  -- 右上角日历牌正下方：星露谷同款可点击视角缩放控件 ([-] 视角 2.0x [+])
  local zh = math.floor(34 * sc)
  local zbw = math.floor(38 * sc)
  local zgap = math.floor(6 * sc)
  local zvw = cw - zbw * 2 - zgap * 2
  local zy = cy - zh - math.floor(8 * sc)
  self.zoomMinusBtn = { x = cx, y = zy, w = zbw, h = zh }
  self.zoomValBtn   = { x = cx + zbw + zgap, y = zy, w = zvw, h = zh }
  self.zoomPlusBtn  = { x = cx + zbw + zgap + zvw + zgap, y = zy, w = zbw, h = zh }
  self.lblZoomMinus.position = V(self.zoomMinusBtn.x + zbw / 2, zy + zh / 2)
  self.lblZoomVal.position   = V(self.zoomValBtn.x + zvw / 2, zy + zh / 2)
  self.lblZoomPlus.position  = V(self.zoomPlusBtn.x + zbw / 2, zy + zh / 2)

  -- 右下角：三竖条（红血条 / 绿体力条 / 蓝水壶条）
  local barW, barH = math.floor(26 * sc), math.floor(144 * sc)
  local rx = w / 2 - 22 - barW
  local ry = -h / 2 + 22
  self.staminaBar = { x = rx, y = ry, w = barW, h = barH }
  self.waterBar = { x = rx - barW - 8, y = ry, w = barW, h = barH }
  self.hpBar = { x = rx - (barW + 8) * 2, y = ry, w = barW, h = barH }
  self.lblE.position = V(rx + barW / 2, ry + barH + 14)
  self.lblW.position = V(self.waterBar.x + barW / 2, ry + barH + 14)
  self.lblHP.position = V(self.hpBar.x + barW / 2, ry + barH + 14)
  self.lblFort.position = V(-w / 2 + 26, h / 2 - 18 - bh - 28)
  self.lblBoss.position = V(0, h / 2 - 96)

  -- 底部居中：星露谷经典暖木大框 9 格快捷栏
  local slotSize = math.floor(62 * sc)
  local gap = math.floor(6 * sc)
  local totalW = Inventory.HOTBAR_SIZE * slotSize + (Inventory.HOTBAR_SIZE - 1) * gap
  local pad = math.floor(10 * sc)
  local hy = -h / 2 + 20
  self.hotbarFrame = { x = -totalW / 2 - pad, y = hy - pad, w = totalW + pad * 2, h = slotSize + pad * 2 }
  self.hotbarRects = {}
  for i = 1, Inventory.HOTBAR_SIZE do
    local sx = -totalW / 2 + (i - 1) * (slotSize + gap)
    self.hotbarRects[i] = { x = sx, y = hy, w = slotSize, h = slotSize }
    self.hotKeys[i].position = V(sx + 8, hy + slotSize - 13)
    self.hotCounts[i].position = V(sx + slotSize - 8, hy + 13)
  end

  self.lblHeld.position = V(0, hy + slotSize + pad + 20)
  self.lblHint.position = V(0, hy + slotSize + pad + 54)
  self.lblToast.position = V(0, h / 2 - 42)
end

local function inRect(r, mx, my)
  return mx and my and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
end

function HudUI:hidePool()
  for i = 1, #self.pool do self.pool[i].visible = false end
end

function HudUI:usePool(idx, text, x, y, color, anchor, scale)
  local lbl = self.pool[idx]
  if not lbl then return end
  lbl.visible = true
  lbl.text = text
  lbl.position = V(x, y)
  lbl.anchor = V(anchor or 0, 0.5)
  lbl.scaleX, lbl.scaleY = scale or 1, scale or 1
  lbl.color3 = S.ink(color or UI.ink):toColor3()
end

function HudUI:update(dt, world, inv, playerApp, mx, my, clicked, callbacks)
  if self.toastTimer > 0 then
    self.toastTimer = math.max(0, self.toastTimer - dt)
  end

  local z = world:current()
  self.lblZone.text = z.name
  local conditions = world:isTyphoonDay() and "台风夜" or (world:isTyphoonWarning() and "台风预警" or (world:isLowTide() and "大退潮" or "晴好"))
  self.lblDay.text = "第 " .. world.day .. " 天 · " .. conditions
  self.lblMoney.text = world.money .. " 文"

  local held = inv:selectedItem()
  local placementHint = ""
  if held and held.placeable then
    if z.buildable then
      placementHint = "（左键放置 / 右键回收）"
    elseif z.id == "beach" and held.id == "blk_wave_wall" then
      placementHint = "（左键修补橙框缺口）"
    end
  end
  self.lblHeld.text = held and (held.name .. placementHint) or "空手"
  self.lblHint.text = self.hint or ""
  self.lblToast.text = self.toastTimer > 0 and self.toast or ""

  self.baseDraw:clear()
  self.iconDraw:clear()

  -- 1. 右上角：星露谷日历金币羊皮纸牌
  local cb = self.calBox
  UI.plate(self.baseDraw, cb.x, cb.y, cb.w, cb.h, "parchment")
  S.pixel(self.baseDraw, cb.x + 12, cb.y + 44 * self.uiScale, cb.w - 24, 3, 0xb8763e)
  if world:isTyphoonDay() or world:isTyphoonWarning() then
    UI.drawStorm(self.iconDraw, cb.x + 26, cb.y + cb.h - 38 * self.uiScale)
  else
    UI.drawSun(self.iconDraw, cb.x + 26, cb.y + cb.h - 38 * self.uiScale)
  end
  UI.drawCoin(self.iconDraw, cb.x + 26, cb.y + 24 * self.uiScale)

  -- 2. 右下角：血量(红) + 体力(绿) + 水壶(蓝) 三竖条 + 左上角 COC 核心等级牌
  local hb, sb, wb = self.hpBar, self.staminaBar, self.waterBar
  UI.vbar(self.baseDraw, hb.x, hb.y, hb.w, hb.h, (world.hp or 100) / (world.maxHp or 100), 0xd9483b, 0xff8a7a)
  UI.vbar(self.baseDraw, sb.x, sb.y, sb.w, sb.h, world.stamina / world.maxStamina, 0x45bf4f, 0x8ef582)
  UI.vbar(self.baseDraw, wb.x, wb.y, wb.w, wb.h, world.waterCan / world.maxWaterCan, 0x3b9be0, 0x94dbff)

  local damTot, damStrong = world:countDams()
  self.lblFort.text = "庇护所 Lv." .. (world.shelterLevel or 1) .. "  |  灯楼 Lv." .. (world.lighthouseLevel or 1) .. "  |  海塘 " .. damTot .. "段(青石" .. damStrong .. ")"
  UI.plate(self.baseDraw, -self.w / 2 + 18, self.lblFort.position.y - 14, 344, 28, "parchment")

  local boss = callbacks and callbacks.boss
  if boss and boss.active then
    local bw = 420
    UI.plate(self.baseDraw, -bw / 2 - 8, self.h / 2 - 116, bw + 16, 38, "wood")
    S.pixel(self.baseDraw, -bw / 2, self.h / 2 - 108, bw, 22, 0x24161a)
    local ratio = math.max(0, math.min(1, boss.hp / math.max(1, boss.maxHp)))
    S.pixel(self.baseDraw, -bw / 2 + 2, self.h / 2 - 106, math.floor((bw - 4) * ratio), 18, boss.state == "stunned" and 0x45d4c6 or 0xd94336)
    self.lblBoss.text = boss.name .. (boss.state == "stunned" and " [撞坝破防!]" or "") .. "  " .. boss.hp .. "/" .. boss.maxHp
  else
    self.lblBoss.text = ""
  end

  -- 3. 左上角：4 个暖木功能按钮 + 右上角星露谷式视角缩放条
  local consumed = false
  for _, b in ipairs(self.navBtns) do
    local hot = inRect(b, mx, my)
    local active = (self.modal == b.id)
    UI.plate(self.baseDraw, b.x, b.y, b.w, b.h, active and "amber" or (hot and "emerald" or "wood"))
    if clicked and hot then
      self:toggleModal(b.id)
      consumed = true
    end
  end

  if self.zoomMinusBtn and callbacks and callbacks.zoom then
    local zc = callbacks.zoom
    local curZoom = zc.value or 2.0
    self.lblZoomVal.text = string.format("视角 %.1fx", curZoom)
    local hotM = inRect(self.zoomMinusBtn, mx, my)
    local hotV = inRect(self.zoomValBtn, mx, my)
    local hotP = inRect(self.zoomPlusBtn, mx, my)
    UI.plate(self.baseDraw, self.zoomMinusBtn.x, self.zoomMinusBtn.y, self.zoomMinusBtn.w, self.zoomMinusBtn.h, hotM and "emerald" or "wood")
    UI.plate(self.baseDraw, self.zoomValBtn.x, self.zoomValBtn.y, self.zoomValBtn.w, self.zoomValBtn.h, hotV and "amber" or "parchment")
    UI.plate(self.baseDraw, self.zoomPlusBtn.x, self.zoomPlusBtn.y, self.zoomPlusBtn.w, self.zoomPlusBtn.h, hotP and "emerald" or "wood")
    if clicked and hotM and zc.step then
      zc.step(-1)
      consumed = true
    elseif clicked and hotP and zc.step then
      zc.step(1)
      consumed = true
    elseif clicked and hotV and zc.reset then
      zc.reset()
      consumed = true
    end
  end

  -- 浮条与手持牌
  if self.toastTimer > 0 and self.toast ~= "" then
    UI.plate(self.baseDraw, -310, self.h / 2 - 62, 620, 40, "parchment")
  end
  if self.hint and self.hint ~= "" then
    UI.plate(self.baseDraw, -270, self.lblHint.position.y - 17, 540, 34, "parchment")
  end
  UI.plate(self.baseDraw, -170, self.lblHeld.position.y - 15, 340, 30, "parchment")

  -- 4. 底部居中：星露谷暖木外框 + 9 格红框高亮快捷栏
  local hf = self.hotbarFrame
  UI.plate(self.baseDraw, hf.x, hf.y, hf.w, hf.h, "parchment")
  for i = 1, Inventory.HOTBAR_SIZE do
    local r = self.hotbarRects[i]
    local isSel = (inv.selected == i)
    local hot = (not self.modal) and inRect(r, mx, my)
    UI.plate(self.baseDraw, r.x, r.y, r.w, r.h, isSel and "slot_active" or (hot and "amber" or "slot"))
    if clicked and hot then
      inv:select(i)
      consumed = true
    end
    local slot = inv:get(i)
    if slot then
      IconDraw.draw(self.iconDraw, slot.id, r.x + r.w / 2, r.y + r.h / 2, math.floor(r.w * 0.62))
      self.hotCounts[i].text = slot.count > 1 and tostring(slot.count) or ""
    else
      self.hotCounts[i].text = ""
    end
  end

  -- 5. 弹窗面板
  self.modalDraw:clear()
  self.modalIcon:clear()
  self:hidePool()
  self.modalTextLayer.visible = (self.modal ~= nil)
  self.mapPreviewLayer.visible = (self.modal == "map")
  if not self.modal then return consumed end

  S.pixel(self.modalDraw, -self.w / 2, -self.h / 2, self.w, self.h, 0x1a120b, 125)

  local isFerry = self.modal == "ferry"
  local isMap = self.modal == "map"
  local travelScale = (isMap or isFerry) and self.uiScale or 1
  local pw = math.min(self.w * (isMap and 0.92 or 0.84), (isFerry and 514 or (isMap and 830 or 820)) * travelScale)
  local ph = math.min(self.h * (isMap and 0.91 or 0.80), (isFerry and 310 or (isMap and 700 or 530)) * travelScale)
  local sc = travelScale
  if isMap or isFerry then
    sc = math.min(sc, pw / (isMap and 540 or 380), ph / (isMap and 510 or 290))
  end
  local ox, oy = -pw / 2, -ph / 2
  UI.plate(self.modalDraw, ox, oy, pw, ph, "parchment")
  self.modalTitle.position = V(0, oy + ph - 34 * sc)
  self.modalSub.position = V(0, oy + ph - 62 * sc)
  self.modalFooter.position = V(0, oy + 28 * sc)
  self.modalTitle.scaleX, self.modalTitle.scaleY = sc, sc
  self.modalSub.scaleX, self.modalSub.scaleY = sc, sc
  self.modalFooter.scaleX, self.modalFooter.scaleY = sc, sc

  local closeR = { x = ox + pw - 82 * sc, y = oy + ph - 48 * sc, w = 64 * sc, h = 32 * sc }
  local closeHot = inRect(closeR, mx, my)
  UI.plate(self.modalDraw, closeR.x, closeR.y, closeR.w, closeR.h, closeHot and "amber" or "wood")
  self:usePool(64, "关闭", closeR.x + closeR.w / 2, closeR.y + closeR.h / 2, UI.white, 0.5, sc)
  if clicked and closeHot then
    self:closeModal()
    return true
  end

  if self.modal == "backpack" then
    self:renderBackpack(ox, oy, pw, ph, inv, mx, my, clicked)
  elseif self.modal == "craft" then
    self:renderCraft(ox, oy, pw, ph, inv, mx, my, clicked)
  elseif self.modal == "map" then
    self:renderMap(ox, oy, pw, ph, sc, world, mx, my, clicked, callbacks)
  elseif self.modal == "ferry" then
    self:renderFerry(ox, oy, pw, ph, sc, mx, my, clicked, callbacks)
  elseif self.modal == "shop" then
    self:renderShop(ox, oy, pw, ph, world, inv, mx, my, clicked)
  elseif self.modal == "codex" then
    self:renderCodex(ox, oy, pw, ph, world)
  end

  return true
end

function HudUI:renderBackpack(ox, oy, pw, ph, inv, mx, my, clicked)
  self.modalTitle.text = "随 身 行 囊（33 格）"
  self.modalSub.text = "点击任意两格互换位置（第 1 排对应底部快捷栏 1-9）；悬停查看温州风物介绍"

  local cell, gap = 62, 8
  local cols = 9
  local startX = -(cols * cell + (cols - 1) * gap) / 2
  local topY = oy + ph - 150
  local hoverText = "提示：点击物品格再点目标格，自由整理快捷栏与背包。"
  local poolIdx = 1

  for i = 1, Inventory.TOTAL_SIZE do
    local row = math.floor((i - 1) / cols)
    local col = (i - 1) % cols
    local rx = startX + col * (cell + gap)
    local ry = topY - row * (cell + gap) - (row > 0 and 12 or 0)
    local r = { x = rx, y = ry, w = cell, h = cell }
    local hot = inRect(r, mx, my)
    local isPicked = (self.swapSlot == i)
    UI.plate(self.modalDraw, rx, ry, cell, cell, isPicked and "slot_active" or (hot and "amber" or "slot"))

    local slot = inv:get(i)
    if slot then
      IconDraw.draw(self.modalIcon, slot.id, rx + cell / 2, ry + cell / 2, 38)
      if slot.count > 1 and poolIdx <= 50 then
        self:usePool(poolIdx, tostring(slot.count), rx + cell - 6, ry + 13, UI.ink, 1)
        poolIdx = poolIdx + 1
      end
      if hot then
        local def = Items.get(slot.id)
        if def then
          hoverText = "【" .. def.name .. "】" .. (def.desc or "") .. (def.sell and ("（行价 " .. def.sell .. " 文）") or "")
        end
      end
    end

    if clicked and hot then
      if not self.swapSlot then
        if slot then self.swapSlot = i end
      else
        inv:swap(self.swapSlot, i)
        self.swapSlot = nil
      end
    end
  end

  self.modalFooter.text = hoverText
end

function HudUI:renderCraft(ox, oy, pw, ph, inv, mx, my, clicked)
  self.modalTitle.text = "温 州 营 建 与 工 坊 合 成"
  self.modalSub.text = "点击绿色高亮卡片一键制作，成品自动放入背包，选中后在家园绿框左键放置"

  local colW, rowH = 360, 78
  local gapX, gapY = 18, 12
  local startX = -(colW * 2 + gapX) / 2
  local startY = oy + ph - 170
  local poolIdx = 1
  local footer = "去瑶溪备青石和木竹，到灵昆岛滩涂采海盐。"

  for idx, rec in ipairs(Recipes.CRAFT) do
    local col = (idx - 1) % 2
    local row = math.floor((idx - 1) / 2)
    local rx = startX + col * (colW + gapX)
    local ry = startY - row * (rowH + gapY)
    local r = { x = rx, y = ry, w = colW, h = rowH }
    local can = inv:hasAll(rec.cost)
    local hot = inRect(r, mx, my)
    UI.plate(self.modalDraw, rx, ry, colW, rowH, (hot and can) and "amber" or (can and "emerald" or "slot"))

    local outDef = Items.get(rec.output)
    IconDraw.draw(self.modalIcon, rec.output, rx + 36, ry + rowH / 2, 38)
    local parts = {}
    for _, c in ipairs(rec.cost) do
      parts[#parts + 1] = Items.get(c.id).name .. " " .. inv:countOf(c.id) .. "/" .. c.count
    end
    self:usePool(poolIdx, "[" .. rec.category .. "] " .. outDef.name .. " ×" .. rec.count, rx + 68, ry + rowH - 24, can and UI.white or UI.ink, 0)
    poolIdx = poolIdx + 1
    self:usePool(poolIdx, table.concat(parts, "  +  "), rx + 68, ry + 24, can and UI.gold or UI.inkSoft, 0)
    poolIdx = poolIdx + 1

    if hot then footer = outDef.desc or footer end
    if clicked and hot then
      if can then
        inv:consumeAll(rec.cost)
        inv:add(rec.output, rec.count)
        self:say("已合成：" .. outDef.name .. " ×" .. rec.count .. "！", 2.4)
      else
        self:say("材料不足，可以去瑶溪山林或灵昆岛滩涂采集。", 2.4)
      end
    end
  end
  self.modalFooter.text = footer
end

local coastRegion = { id = "beach", name = "永昌堡 · 东海防潮岸线", detail = "护城河 · 古城 · 沙滩与海塘" }
local harborRegion = { id = "harbor", name = "寺前街 · 宋元枕河古街", detail = "水埠街市 · 染坊 · 商行委托" }
-- Positions are normalized against yongchang_world_map.png, measured from its top-left.
local atlasRegions = {
  { id = "mountain", label = "瑶溪", detail = "竹林与瀑布", x = 0.253, pinY = 0.306, labelY = 0.366, area = { 0.035, 0.065, 0.443, 0.475 } },
  { id = "beach", label = "永昌堡 · 东海岸线", detail = coastRegion.detail, x = 0.706, pinY = 0.336, labelY = 0.409, area = { 0.535, 0.052, 0.970, 0.471 } },
  { id = "home", label = "永昌古渡", detail = "祖宅、田园与乌篷船", x = 0.247, pinY = 0.701, labelY = 0.759, area = { 0.018, 0.503, 0.440, 0.912 } },
  { id = "harbor", label = "寺前街", detail = harborRegion.detail, x = 0.755, pinY = 0.759, labelY = 0.864, area = { 0.487, 0.496, 0.990, 0.939 } },
}
local ferryRoutes = { coastRegion, harborRegion }

function HudUI:renderFerry(ox, oy, pw, ph, sc, mx, my, clicked, callbacks)
  self.modalTitle.text = "永昌古渡 · 乌篷船"
  self.modalSub.text = "选择目的地"
  self.modalFooter.text = "按 Esc 返回码头"
  local gap = 12 * sc
  local rowH = math.min(66 * sc, (ph - 141 * sc - gap) / #ferryRoutes)
  local listTop = oy + ph - 91 * sc
  for i, route in ipairs(ferryRoutes) do
    local r = { x = ox + 34 * sc, y = listTop - i * rowH - (i - 1) * gap, w = pw - 68 * sc, h = rowH }
    local hot = inRect(r, mx, my)
    UI.plate(self.modalDraw, r.x, r.y, r.w, r.h, hot and "emerald" or "wood")
    local centerY = r.y + rowH / 2
    self:usePool(2 * i - 1, route.name, r.x + 22 * sc, centerY + 11 * sc, UI.white, 0, sc)
    self:usePool(2 * i, route.detail, r.x + 22 * sc, centerY - 12 * sc, UI.pale, 0, sc)
    if clicked and hot and callbacks and callbacks.teleport then
      self:closeModal()
      callbacks.teleport(route.id)
      return
    end
  end
end

function HudUI:renderMap(ox, oy, pw, ph, sc, world, mx, my, clicked, callbacks)
  self.modalTitle.text = "永昌古渡 · 世界地图"
  self.modalSub.text = "点击地标前往"
  self.modalFooter.text = "按 Esc 关闭"

  if not self.atlas then
    local atlas = assert(Dora.Sprite("assets/sw/maps/atlas/yongchang_world_map.png"))
    atlas.filter = "Point"
    atlas.anchor = V(0.5, 0.5)
    self.mapPreviewLayer:addChild(atlas)
    self.atlas = atlas
  end
  self.mapMarkers:clear()
  local atlas = self.atlas
  local availableH = ph - 134 * sc
  local scale = math.min((pw - 42 * sc) / atlas.width, availableH / atlas.height)
  local artW, artH = atlas.width * scale, atlas.height * scale
  local left = ox + (pw - artW) / 2
  local bottom = oy + 52 * sc + (availableH - artH) / 2
  local top = bottom + artH
  atlas.scaleX, atlas.scaleY = scale, scale
  atlas.position = V(left + artW / 2, bottom + artH / 2)
  S.pixel(self.modalDraw, left - 4, bottom - 4, artW + 8, artH + 8, 0x203746)
  S.pixel(self.modalDraw, left - 2, bottom - 2, artW + 4, artH + 4, 0x9eaeaa)

  local markerScale = math.min(sc, artW / 520)
  local hovered
  for i, region in ipairs(atlasRegions) do
    local area = region.area
    local hit = {
      x = left + area[1] * artW, y = top - area[4] * artH,
      w = (area[3] - area[1]) * artW, h = (area[4] - area[2]) * artH,
    }
    local current = world.zoneId == region.id
    local hot = inRect(hit, mx, my)
    if hot then hovered = region end
    local x = left + region.x * artW
    local pinY = top - region.pinY * artH
    local labelY = top - region.labelY * artH
    local pin = 6 * markerScale
    local label = current and (region.label .. " · 在此") or region.label
    local badgeW = (utf8.len(label) * 13 + 26) * markerScale
    local badgeH = 29 * markerScale
    S.poly(self.mapMarkers, { { x - pin, pinY }, { x, pinY - pin }, { x + pin, pinY }, { x, pinY + pin } }, 0x172b36)
    local core = pin * 0.60
    S.poly(self.mapMarkers, { { x - core, pinY }, { x, pinY - core }, { x + core, pinY }, { x, pinY + core } },
      (hot or current) and 0xffd475 or 0xe7f4eb)
    UI.plate(self.mapMarkers, x - badgeW / 2, labelY - badgeH / 2, badgeW, badgeH,
      current and "emerald" or (hot and "amber" or "wood"))
    self:usePool(i, label, x, labelY, UI.white, 0.5, markerScale)
  end
  if hovered then
    self.modalFooter.text = hovered.label .. "　·　" .. hovered.detail
    if clicked and world.zoneId ~= hovered.id and callbacks and callbacks.teleport then
      self:closeModal()
      callbacks.teleport(hovered.id)
    end
  end
end

function HudUI:renderShop(ox, oy, pw, ph, world, inv, mx, my, clicked)
  self.modalTitle.text = "朔 门 古 港 · 周 掌 柜 杂 货 行"
  self.modalSub.text = "当前铜钱：" .. world.money .. " 文  |  点击卡片购买温州种苗/建材，或一键卖出特产"

  local colW, rowH = 360, 76
  local gapX, gapY = 18, 12
  local startX = -(colW * 2 + gapX) / 2
  local startY = oy + ph - 170
  local poolIdx = 1

  for idx, entry in ipairs(Recipes.SHOP) do
    local col = (idx - 1) % 2
    local row = math.floor((idx - 1) / 2)
    local rx = startX + col * (colW + gapX)
    local ry = startY - row * (rowH + gapY)
    local r = { x = rx, y = ry, w = colW, h = rowH }
    local def = Items.get(entry.id)
    local afford = world.money >= entry.price
    local hot = inRect(r, mx, my)
    UI.plate(self.modalDraw, rx, ry, colW, rowH, (hot and afford) and "amber" or (afford and "emerald" or "slot"))
    IconDraw.draw(self.modalIcon, entry.id, rx + 36, ry + rowH / 2, 36)
    self:usePool(poolIdx, def.name .. "   —   " .. entry.price .. " 文", rx + 68, ry + rowH - 22, afford and UI.white or UI.ink, 0)
    poolIdx = poolIdx + 1
    self:usePool(poolIdx, def.desc or "", rx + 68, ry + 22, afford and UI.pale or UI.inkSoft, 0)
    poolIdx = poolIdx + 1
    if clicked and hot then
      if afford then
        world.money = world.money - entry.price
        inv:add(entry.id, entry.count)
        self:say("购得 " .. def.name .. "！", 2.0)
      else
        self:say("铜钱不足，先卖些温州特产或青瓷吧！", 2.0)
      end
    end
  end

  local sellR = { x = -205, y = oy + 54, w = 410, h = 46 }
  local sellHot = inRect(sellR, mx, my)
  UI.plate(self.modalDraw, sellR.x, sellR.y, sellR.w, sellR.h, sellHot and "amber" or "emerald")
  self:usePool(poolIdx, "一键卖出背包全部农产品 / 渔获 / 温州工艺品", 0, sellR.y + 23, UI.white, 0.5)
  if clicked and sellHot then
    local total, itemsSold = 0, 0
    for i = 1, Inventory.TOTAL_SIZE do
      local s = inv:get(i)
      if s then
        local d = Items.get(s.id)
        if d and d.sell and (d.kind == "produce" or d.kind == "product") then
          total = total + d.sell * s.count
          itemsSold = itemsSold + s.count
          inv.slots[i] = nil
        end
      end
    end
    if total > 0 then
      world.money = world.money + total
      self:say("周掌柜高价收购 " .. itemsSold .. " 件特产，进账 +" .. total .. " 文！", 3.2)
    else
      self:say("背包里暂无待售农产品或工艺品。", 2.2)
    end
  end
  self.modalFooter.text = "注：一键卖出不会卖掉你的工具、种子、建材与工坊。"
end

function HudUI:renderCodex(ox, oy, pw, ph, world)
  local found = 0
  for _, id in ipairs(Items.CODEX_ORDER) do
    if world.codex[id] then found = found + 1 end
  end
  self.modalTitle.text = "《 瓯 越 风 物 记 》 · 温州木活字图鉴"
  self.modalSub.text = "已刻录温州风物：" .. found .. " / " .. #Items.CODEX_ORDER .. "（获取新特产或建成温州工坊自动点亮）"

  local colW, rowH = 238, 62
  local gapX, gapY = 12, 10
  local startX = -(colW * 3 + gapX * 2) / 2
  local startY = oy + ph - 150
  local poolIdx = 1

  for idx, id in ipairs(Items.CODEX_ORDER) do
    if idx > 18 then break end
    local col = (idx - 1) % 3
    local row = math.floor((idx - 1) / 3)
    local rx = startX + col * (colW + gapX)
    local ry = startY - row * (rowH + gapY)
    local ok = world.codex[id]
    local def = Items.get(id)
    UI.plate(self.modalDraw, rx, ry, colW, rowH, ok and "wood" or "slot")
    if ok then
      IconDraw.draw(self.modalIcon, id, rx + 28, ry + rowH / 2, 30)
      self:usePool(poolIdx, def.name, rx + 52, ry + rowH - 18, UI.gold, 0)
      poolIdx = poolIdx + 1
      self:usePool(poolIdx, (def.sell and ("行价 " .. def.sell .. " 文") or "温州营建"), rx + 52, ry + 18, UI.white, 0)
      poolIdx = poolIdx + 1
    else
      self:usePool(poolIdx, "？？？", rx + 20, ry + rowH / 2, UI.inkSoft, 0)
      poolIdx = poolIdx + 1
    end
  end
  self.modalFooter.text = "收录温州风物，见证古渡复航与寺前街拦街福。"
end

return HudUI
