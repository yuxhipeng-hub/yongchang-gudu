-- 明亮泰拉瑞亚锐利像素风 · 温州守渡人开局创建界面
local Dora = require("Dora")
local S = require("scenery")
local UI = require("pixel_ui")
local Avatar = require("systems.avatar")
local V = Dora.Vec2

local Creator = {}
Creator.__index = Creator

local DIRS = { "down", "right", "up", "left" }
local DIR_LABELS = { "正面", "右侧", "背面", "左侧" }

function Creator.new(parent, onConfirm)
  local self = setmetatable({
    root = Dora.Node(),
    onConfirm = onConfirm,
    app = Avatar.defaultAppearance(),
    dirIdx = 1,
    nameIdx = 1,
    animTime = 0,
    buttons = {},
    w = 1280,
    h = 720,
    visible = true,
  }, Creator)

  self.root.order = 50
  parent:addChild(self.root)

  self.bg = S.draw(self.root, 0)
  self.panel = S.draw(self.root, 1)
  self.preview = S.draw(self.root, 3)
  self.uiLayer = Dora.Node()
  self.uiLayer.order = 4
  self.root:addChild(self.uiLayer)

  self.labels = {}
  self:buildStaticLabels()
  return self
end

function Creator:buildStaticLabels()
  local add = function(key, text, size, color, anchor)
    local lbl = UI.text(self.uiLayer, text, size, 0, 0, color, anchor)
    self.labels[key] = lbl
    return lbl
  end
  add("title", "白 苇 渡 · 温州守渡人创建", 28, UI.ink)
  add("subtitle", "定制你的返乡形象，乘舴艋舟回到明亮的瓯江古渡开垦与建造家园", 14, UI.inkSoft)
  add("previewName", "阿渡", 20, UI.white)
  add("previewDir", "视角：正面", 13, UI.pale)

  local rows = {
    { key = "name", title = "称呼" },
    { key = "hairStyle", title = "发型 / 渔笠" },
    { key = "hairColor", title = "发色" },
    { key = "skinColor", title = "肤色" },
    { key = "shirtColor", title = "温州衣衫" },
    { key = "pantsColor", title = "下装" },
    { key = "starterKit", title = "开局行囊" },
  }
  for _, r in ipairs(rows) do
    add("row_" .. r.key, r.title, 15, UI.ink, 0)
    add("val_" .. r.key, "", 16, UI.ink, 0.5)
  end
  add("kitDesc", "", 13, UI.mint, 0)
  add("btnRandom", "随机外观", 14, UI.white)
  add("btnTurn", "旋转人物", 14, UI.white)
  add("btnStart", "乘舴艋舟返乡 · 开启白苇渡", 18, UI.white)
end

function Creator:setVisible(flag)
  self.visible = flag
  self.root.visible = flag
end

function Creator:randomize()
  local P = Avatar.PRESETS
  self.nameIdx = math.random(1, #P.names)
  self.app.name = P.names[self.nameIdx]
  self.app.hairStyle = math.random(1, #P.hairStyles)
  self.app.hairColor = math.random(1, #P.hairColors)
  self.app.skinColor = math.random(1, #P.skinColors)
  self.app.shirtColor = math.random(1, #P.shirtColors)
  self.app.pantsColor = math.random(1, #P.pantsColors)
  self.app.starterKit = math.random(1, #P.starterKits)
end

function Creator:layout(w, h)
  self.w, self.h = w, h
  self.bg:clear()
  -- 明亮泰拉瑞亚风温州晴空碧海背景 + 远山白云
  S.pixel(self.bg, -w / 2, -h / 2, w, h, 0x6ec3eb)
  S.pixel(self.bg, -w / 2, -h / 2 + h * 0.45, w, h * 0.25, 0x8cd6f5)
  -- 白云像素块
  S.pixel(self.bg, -w * 0.36, h * 0.28, 120, 26, 0xf7fbff)
  S.pixel(self.bg, -w * 0.33, h * 0.31, 74, 18, 0xffffff)
  S.pixel(self.bg, w * 0.18, h * 0.32, 136, 28, 0xf7fbff)
  -- 碧绿远山与蔚蓝瓯江海面
  S.pixel(self.bg, -w / 2, -h / 2 + h * 0.26, w, h * 0.12, 0x4ca66b)
  S.pixel(self.bg, -w / 2, -h / 2, w, h * 0.28, 0x2c8bb5)
  S.pixel(self.bg, -w / 2, -h / 2 + h * 0.27, w, 4, 0x8ce2f7)

  local pw = math.min(w * 0.88, 880)
  local ph = math.min(h * 0.84, 570)
  self.pw, self.ph = pw, ph

  self.labels.title.position = V(0, ph / 2 - 36)
  self.labels.subtitle.position = V(0, ph / 2 - 64)

  local leftCx = -pw * 0.27
  self.previewX, self.previewY = leftCx, -20
  self.labels.previewName.position = V(leftCx, 126)
  self.labels.previewDir.position = V(leftCx, -108)

  self.buttons = {}
  local addBtn = function(id, x, y, bw, bh, label, style)
    self.buttons[#self.buttons + 1] = { id = id, x = x, y = y, w = bw, h = bh, label = label, style = style or "wood" }
  end

  addBtn("turn", leftCx - 102, -166, 96, 36, nil, "slot")
  addBtn("random", leftCx + 6, -166, 96, 36, nil, "wood")
  self.labels.btnTurn.position = V(leftCx - 54, -148)
  self.labels.btnRandom.position = V(leftCx + 54, -148)

  local rightX = -pw * 0.02
  local rowKeys = { "name", "hairStyle", "hairColor", "skinColor", "shirtColor", "pantsColor", "starterKit" }
  local topY = ph / 2 - 114
  local stepY = 46
  for i, key in ipairs(rowKeys) do
    local y = topY - (i - 1) * stepY
    self.labels["row_" .. key].position = V(rightX, y)
    local bx = rightX + 114
    addBtn("prev_" .. key, bx, y - 16, 36, 32, "<", "slot")
    addBtn("next_" .. key, bx + 208, y - 16, 36, 32, ">", "slot")
    self.labels["val_" .. key].position = V(bx + 122, y)
  end
  self.labels.kitDesc.position = V(rightX, topY - 7 * stepY + 8)

  local startW, startH = 324, 46
  local startX, startY = rightX + 18, -ph / 2 + 26
  addBtn("start", startX, startY, startW, startH, nil, "emerald")
  self.labels.btnStart.position = V(startX + startW / 2, startY + startH / 2)
end

local function inBtn(b, mx, my)
  return mx and my and mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h
end

function Creator:stepOption(key, delta)
  local P = Avatar.PRESETS
  if key == "name" then
    self.nameIdx = ((self.nameIdx - 1 + delta) % #P.names) + 1
    self.app.name = P.names[self.nameIdx]
  elseif key == "hairStyle" then
    self.app.hairStyle = ((self.app.hairStyle - 1 + delta) % #P.hairStyles) + 1
  elseif key == "hairColor" then
    self.app.hairColor = ((self.app.hairColor - 1 + delta) % #P.hairColors) + 1
  elseif key == "skinColor" then
    self.app.skinColor = ((self.app.skinColor - 1 + delta) % #P.skinColors) + 1
  elseif key == "shirtColor" then
    self.app.shirtColor = ((self.app.shirtColor - 1 + delta) % #P.shirtColors) + 1
  elseif key == "pantsColor" then
    self.app.pantsColor = ((self.app.pantsColor - 1 + delta) % #P.pantsColors) + 1
  elseif key == "starterKit" then
    self.app.starterKit = ((self.app.starterKit - 1 + delta) % #P.starterKits) + 1
  end
end

function Creator:update(dt, mx, my, clicked)
  if not self.visible then return end
  self.animTime = self.animTime + dt
  local P = Avatar.PRESETS

  self.labels.previewName.text = self.app.name
  self.labels.previewDir.text = "视角：" .. DIR_LABELS[self.dirIdx]
  self.labels.val_name.text = self.app.name
  self.labels.val_hairStyle.text = P.hairStyles[self.app.hairStyle].label
  self.labels.val_hairColor.text = P.hairColors[self.app.hairColor].label
  self.labels.val_skinColor.text = P.skinColors[self.app.skinColor].label
  self.labels.val_shirtColor.text = P.shirtColors[self.app.shirtColor].label
  self.labels.val_pantsColor.text = P.pantsColors[self.app.pantsColor].label
  local kit = P.starterKits[self.app.starterKit]
  self.labels.val_starterKit.text = kit.label
  self.labels.kitDesc.text = kit.desc

  self.panel:clear()
  UI.plate(self.panel, -self.pw / 2, -self.ph / 2, self.pw, self.ph, "parchment")

  -- 左侧泰拉瑞亚湛蓝展台
  local px, py = self.previewX, self.previewY
  UI.plate(self.panel, px - 112, py - 80, 224, 240, "slot")
  S.pixel(self.panel, px - 92, py - 50, 184, 30, 0x5d8f4b)
  S.pixel(self.panel, px - 86, py - 42, 172, 16, 0x7ec262)

  -- 右侧色块预览
  local swatchY = {
    hairColor = P.hairColors[self.app.hairColor].rgb,
    skinColor = P.skinColors[self.app.skinColor].rgb,
    shirtColor = P.shirtColors[self.app.shirtColor].rgb,
    pantsColor = P.pantsColors[self.app.pantsColor].rgb,
  }
  local rightX = -self.pw * 0.02
  local topY = self.ph / 2 - 114
  local idxMap = { hairColor = 3, skinColor = 4, shirtColor = 5, pantsColor = 6 }
  for k, rgb in pairs(swatchY) do
    local sy = topY - (idxMap[k] - 1) * 46 - 9
    S.pixel(self.panel, rightX + 156, sy - 2, 20, 20, 0x241710)
    S.pixel(self.panel, rightX + 158, sy, 16, 16, rgb)
  end

  for _, b in ipairs(self.buttons) do
    local hot = inBtn(b, mx, my)
    UI.plate(self.panel, b.x, b.y, b.w, b.h, hot and "amber" or b.style)
    if b.label == "<" then
      S.pixel(self.panel, b.x + 14, b.y + 15, 8, 2, UI.white)
      S.pixel(self.panel, b.x + 16, b.y + 12, 3, 8, UI.white)
    elseif b.label == ">" then
      S.pixel(self.panel, b.x + 14, b.y + 15, 8, 2, UI.white)
      S.pixel(self.panel, b.x + 17, b.y + 12, 3, 8, UI.white)
    end
    if clicked and hot then
      if b.id == "turn" then
        self.dirIdx = (self.dirIdx % #DIRS) + 1
      elseif b.id == "random" then
        self:randomize()
      elseif b.id == "start" then
        self:setVisible(false)
        if self.onConfirm then self.onConfirm(self.app) end
        return
      else
        local act, key = b.id:match("^(%w+)_(.+)$")
        if act == "prev" then self:stepOption(key, -1)
        elseif act == "next" then self:stepOption(key, 1) end
      end
    end
  end

  -- 4 倍整数锐利像素人物预览！
  self.preview:clear()
  Avatar.draw(self.preview, px, py - 26, self.app, DIRS[self.dirIdx], self.animTime * 0.45, 0, 4)
end

return Creator
