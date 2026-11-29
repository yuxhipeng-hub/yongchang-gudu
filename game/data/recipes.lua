-- 合成建造配方、温州工坊加工与朔门古港商店配置表
local Recipes = {}

Recipes.CRAFT = {
  {
    id = "craft_road", output = "blk_stone_road", count = 2, category = "基建",
    cost = { { id = "mat_stone", count = 1 } },
  },
  {
    id = "craft_bridge", output = "blk_wood_bridge", count = 2, category = "基建",
    cost = { { id = "mat_wood", count = 2 } },
  },
  {
    id = "craft_fence", output = "blk_fence", count = 2, category = "基建",
    cost = { { id = "mat_wood", count = 1 }, { id = "mat_bamboo", count = 1 } },
  },
  {
    id = "craft_wave_wall", output = "blk_wave_wall", count = 1, category = "防台",
    cost = { { id = "mat_stone", count = 3 }, { id = "mat_wood", count = 1 } },
  },
  {
    id = "craft_lantern", output = "blk_lantern", count = 1, category = "防台",
    cost = { { id = "mat_bamboo", count = 2 }, { id = "sea_salt", count = 1 } },
  },
  {
    id = "craft_kiln", output = "ws_ou_kiln", count = 1, category = "工坊",
    cost = { { id = "mat_stone", count = 5 }, { id = "mat_clay", count = 3 } },
  },
  {
    id = "craft_dye_vat", output = "ws_dye_vat", count = 1, category = "工坊",
    cost = { { id = "mat_wood", count = 4 }, { id = "mat_bamboo", count = 3 } },
  },
  {
    id = "craft_fishball_pot", output = "ws_fishball_pot", count = 1, category = "工坊",
    cost = { { id = "mat_stone", count = 3 }, { id = "mat_wood", count = 2 } },
  },
  {
    id = "craft_storage_box", output = "blk_storage_box", count = 1, category = "工坊",
    cost = { { id = "mat_wood", count = 4 } },
  },
  {
    id = "craft_summon_boss", output = "item_summon_boss", count = 1, category = "海煞",
    cost = { { id = "sea_salt", count = 2 }, { id = "mat_stone", count = 2 } },
  },
}

-- 温州三大工坊加工规则
Recipes.WORKSHOP = {
  ou_kiln = {
    label = "瓯窑烧青瓷",
    cost = { { id = "mat_clay", count = 2 }, { id = "mat_wood", count = 1 } },
    output = "prod_celadon", count = 1, duration = 12, -- 12秒或过夜即熟，试玩反馈快
  },
  dye_vat = {
    label = "蓝夹缬印染",
    cost = { { id = "crop_indigo", count = 2 }, { id = "mat_cloth", count = 1 } },
    output = "prod_indigo_cloth", count = 1, duration = 10,
  },
  fishball_pot = {
    label = "煮制温州鱼丸",
    altCost = {
      { { id = "sea_mudskipper", count = 1 }, { id = "sea_salt", count = 1 } },
      { { id = "sea_clam", count = 2 }, { id = "sea_salt", count = 1 } },
    },
    output = "prod_fishball", count = 1, duration = 6,
  },
}

-- 朔门古港周掌柜商店清单
Recipes.SHOP = {
  { id = "seed_ougan", price = 30, count = 1 },
  { id = "seed_tea", price = 25, count = 1 },
  { id = "seed_indigo", price = 15, count = 1 },
  { id = "mat_cloth", price = 20, count = 1 },
  { id = "blk_wave_wall", price = 45, count = 1 },
  { id = "blk_lantern", price = 40, count = 1 },
}

return Recipes
