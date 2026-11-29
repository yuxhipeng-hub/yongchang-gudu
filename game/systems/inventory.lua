-- 33 格背包系统（1..9 为底部快捷栏，10..33 为扩展背包）
local Items = require("data.items")

local Inventory = {}
Inventory.__index = Inventory

Inventory.HOTBAR_SIZE = 9
Inventory.TOTAL_SIZE = 33

function Inventory.new(onDiscover)
  local self = setmetatable({
    slots = {},
    selected = 1,
    onDiscover = onDiscover,
  }, Inventory)
  return self
end

function Inventory:get(index)
  return self.slots[index]
end

function Inventory:selectedSlot()
  return self.slots[self.selected]
end

function Inventory:selectedItem()
  local s = self.slots[self.selected]
  return s and Items.get(s.id) or nil
end

function Inventory:select(index)
  if index >= 1 and index <= Inventory.HOTBAR_SIZE then
    self.selected = index
  end
end

function Inventory:stepSelect(delta)
  local n = Inventory.HOTBAR_SIZE
  self.selected = ((self.selected - 1 + delta) % n) + 1
end

function Inventory:countOf(itemId)
  local total = 0
  for i = 1, Inventory.TOTAL_SIZE do
    local s = self.slots[i]
    if s and s.id == itemId then
      total = total + s.count
    end
  end
  return total
end

function Inventory:hasAll(costs)
  for _, c in ipairs(costs) do
    if self:countOf(c.id) < c.count then
      return false
    end
  end
  return true
end

function Inventory:canAdd(itemId, count)
  local def = Items.get(itemId)
  if not def then return false end
  local maxStack = def.maxStack or 99
  for i = 1, Inventory.TOTAL_SIZE do
    local slot = self.slots[i]
    if not slot then
      count = count - maxStack
    elseif slot.id == itemId then
      count = count - (maxStack - slot.count)
    end
    if count <= 0 then return true end
  end
  return false
end

function Inventory:add(itemId, count)
  count = count or 1
  local def = Items.get(itemId)
  if not def or count <= 0 then return false end
  local maxStack = def.maxStack or 99
  local remaining = count

  -- 1. 先叠加到已有同类未满格
  if maxStack > 1 then
    for i = 1, Inventory.TOTAL_SIZE do
      local s = self.slots[i]
      if s and s.id == itemId and s.count < maxStack then
        local take = math.min(maxStack - s.count, remaining)
        s.count = s.count + take
        remaining = remaining - take
        if remaining <= 0 then break end
      end
    end
  end

  -- 2. 再填充空槽位
  if remaining > 0 then
    for i = 1, Inventory.TOTAL_SIZE do
      if not self.slots[i] then
        local take = math.min(maxStack, remaining)
        self.slots[i] = { id = itemId, count = take }
        remaining = remaining - take
        if remaining <= 0 then break end
      end
    end
  end

  if remaining < count and self.onDiscover then
    self.onDiscover(itemId)
  end
  return remaining == 0, count - remaining
end

function Inventory:remove(itemId, count)
  count = count or 1
  if self:countOf(itemId) < count then return false end
  local left = count
  -- 优先从背包后排扣，避免打乱快捷栏顺序（若快捷栏有也会扣）
  for i = Inventory.TOTAL_SIZE, 1, -1 do
    local s = self.slots[i]
    if s and s.id == itemId then
      local take = math.min(s.count, left)
      s.count = s.count - take
      left = left - take
      if s.count <= 0 then
        self.slots[i] = nil
      end
      if left <= 0 then break end
    end
  end
  return true
end

function Inventory:removeFromSlot(index, count)
  count = count or 1
  local s = self.slots[index]
  if not s or s.count < count then return false end
  s.count = s.count - count
  if s.count <= 0 then
    self.slots[index] = nil
  end
  return true
end

function Inventory:consumeAll(costs)
  if not self:hasAll(costs) then return false end
  for _, c in ipairs(costs) do
    self:remove(c.id, c.count)
  end
  return true
end

function Inventory:swap(a, b)
  if a == b then return end
  local sa, sb = self.slots[a], self.slots[b]
  if sa and sb and sa.id == sb.id then
    local def = Items.get(sa.id)
    local maxStack = def and def.maxStack or 99
    if maxStack > 1 and sb.count < maxStack then
      local move = math.min(maxStack - sb.count, sa.count)
      sb.count = sb.count + move
      sa.count = sa.count - move
      if sa.count <= 0 then self.slots[a] = nil end
      return
    end
  end
  self.slots[a], self.slots[b] = sb, sa
end

function Inventory:serialize()
  local out = {}
  for i = 1, Inventory.TOTAL_SIZE do
    if self.slots[i] then
      out["s" .. i] = { id = self.slots[i].id, count = self.slots[i].count }
    end
  end
  return { selected = self.selected, slots = out }
end

function Inventory:load(data)
  self.slots = {}
  if type(data) ~= "table" then return end
  self.selected = math.max(1, math.min(Inventory.HOTBAR_SIZE, tonumber(data.selected) or 1))
  if type(data.slots) == "table" then
    for k, v in pairs(data.slots) do
      local idx = tonumber(tostring(k):match("^s(%d+)$"))
      if idx and idx >= 1 and idx <= Inventory.TOTAL_SIZE and type(v) == "table" and Items.get(v.id) then
        self.slots[idx] = { id = v.id, count = math.max(1, math.floor(tonumber(v.count) or 1)) }
      end
    end
  end
end

return Inventory
