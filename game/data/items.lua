-- 温州文化主赛版：全物品、工具、作物、方块与工坊配置表（策划可直接编辑）
local Items = {}

Items.LIST = {
  -- 五大基础工具（不可堆叠、不可售卖）
  tool_hoe = {
    id = "tool_hoe", name = "旧铁锄", kind = "tool", tool = "hoe", maxStack = 1,
    color = 0x8b6748, accent = 0xc5ccd4,
    desc = "外公留下的温州农锄，左键开垦草地为耕地，准备种植瓯柑与早茶。",
  },
  tool_can = {
    id = "tool_can", name = "木水壶", kind = "tool", tool = "can", maxStack = 1,
    color = 0x5c8ab5, accent = 0xa8d8ea,
    desc = "给耕地浇水促作物生长；靠近古水井或鱼塘按左键/E可灌满清水。",
  },
  tool_rake = {
    id = "tool_rake", name = "赶海耙", kind = "tool", tool = "rake", maxStack = 1,
    color = 0xb5844a, accent = 0x6f7c85,
    desc = "灵昆岛渔家赶海工具。左键可采花蛤、跳跳鱼、紫菜和海盐，也可捡起漂流木。",
  },
  tool_axe = {
    id = "tool_axe", name = "伐木柴刀", kind = "tool", tool = "axe", maxStack = 1,
    color = 0x7b563b, accent = 0xd6dce0,
    desc = "砍伐瑶溪毛竹与原木，也能清理家园杂枝。",
  },
  tool_hammer = {
    id = "tool_hammer", name = "匠作锤", kind = "tool", tool = "hammer", maxStack = 1,
    color = 0x676f78, accent = 0xe3b87e,
    desc = "开采温州青石与瓯窑瓷土；在家园左键可拆除已建方块并完整回收。",
  },

  -- 温州特色种子
  seed_ougan = {
    id = "seed_ougan", name = "瓯柑幼苗", kind = "seed", crop = "ougan", maxStack = 99,
    buy = 30, sell = 12, color = 0x5d9c4d, accent = 0xf2a638,
    desc = "栽于耕地，浇水3天结果。“端午瓯柑胜羚羊”，温州最具代表性的果树。",
  },
  seed_tea = {
    id = "seed_tea", name = "永嘉早茶苗", kind = "seed", crop = "tea", maxStack = 99,
    buy = 25, sell = 10, color = 0x4b8f55, accent = 0xa8e082,
    desc = "栽于耕地，浇水2天可采。“乌牛早”茶芽细嫩，清香回甘。",
  },
  seed_indigo = {
    id = "seed_indigo", name = "靛蓝草籽", kind = "seed", crop = "indigo", maxStack = 99,
    buy = 15, sell = 6, color = 0x3b6399, accent = 0x79b2e6,
    desc = "栽于耕地，浇水2天成熟，是温州非遗蓝夹缬的核心天然植物染料。",
  },

  -- 温州作物与农产品
  crop_ougan = {
    id = "crop_ougan", name = "温州瓯柑", kind = "produce", maxStack = 99,
    sell = 55, stamina = 25, codex = true, color = 0xf29f29, accent = 0x62a844,
    desc = "温州名产瓯柑，皮色金黄、微苦回甘，久藏愈甜，古港商船抢手货。",
  },
  crop_tea = {
    id = "crop_tea", name = "永嘉早春茶", kind = "produce", maxStack = 99,
    sell = 42, stamina = 18, codex = true, color = 0x6db35d, accent = 0xcbf0a8,
    desc = "永嘉乌牛早新茶，浙南早春第一口鲜香，古港茶行高价收购。",
  },
  crop_indigo = {
    id = "crop_indigo", name = "靛蓝草", kind = "material", maxStack = 99,
    sell = 25, codex = true, color = 0x345e96, accent = 0x6ba6db,
    desc = "可投入「蓝夹缬染缸」提取古法靛蓝染液，印染温州吉祥花布。",
  },

  -- 温州特色养殖农副产（永强麻鸭蛋 / 温州土鸡蛋 / 浙南鲜羊奶）
  egg_chicken = {
    id = "egg_chicken", name = "温州土鸡蛋", kind = "produce", maxStack = 99,
    sell = 36, stamina = 24, codex = true, color = 0xe8c38e, accent = 0xfff2d6,
    desc = "散养温州三黄土鸡所产，蛋黄金红香浓，茶肆与古港商船都爱收。",
  },
  egg_duck = {
    id = "egg_duck", name = "永强青壳麻鸭蛋", kind = "produce", maxStack = 99,
    sell = 46, stamina = 30, codex = true, color = 0xa9cfc6, accent = 0xe2f5ef,
    desc = "龙湾永强溪畔散养麻鸭所产青壳鲜鸭蛋，腌咸蛋、做温州酱鸭绝佳原料。",
  },
  milk_goat = {
    id = "milk_goat", name = "浙南鲜羊奶", kind = "produce", maxStack = 99,
    sell = 62, stamina = 40, codex = true, color = 0xf4f0e4, accent = 0xd6c8ad,
    desc = "温州山坡黑山羊与水牛牧场新鲜挤取的醇厚鲜奶，饮用大回体力。",
  },

  -- 洞头赶海渔获与海产
  sea_clam = {
    id = "sea_clam", name = "滩涂花蛤", kind = "produce", maxStack = 99,
    sell = 20, stamina = 15, codex = true, color = 0xcbb899, accent = 0x7d6d58,
    desc = "灵昆岛潮间带的鲜甜花蛤，渔家餐桌常客。",
  },
  sea_mudskipper = {
    id = "sea_mudskipper", name = "跳跳鱼", kind = "produce", maxStack = 99,
    sell = 48, stamina = 28, codex = true, color = 0x5c7c89, accent = 0xa9cfd6,
    desc = "瓯江口滩涂名产弹涂鱼，肉质细嫩鲜美，是温州渔家至味。",
  },
  sea_laver = {
    id = "sea_laver", name = "灵昆礁石紫菜", kind = "produce", maxStack = 99,
    sell = 30, codex = true, color = 0x3b2c4a, accent = 0x7e6296,
    desc = "退潮后从灵昆礁石上刮取的紫菜，晒干后用来煲汤。",
  },
  sea_salt = {
    id = "sea_salt", name = "粗海盐", kind = "material", maxStack = 99,
    sell = 15, codex = true, color = 0xe8eff2, accent = 0xb5ccd6,
    desc = "海岛古盐池晒出的海盐晶，制作温州鱼丸与防风竹灯笼必备。",
  },

  -- 楠溪山林与矿产建材
  mat_wood = {
    id = "mat_wood", name = "原木", kind = "material", maxStack = 99,
    sell = 8, color = 0x8f623e, accent = 0xc79263,
    desc = "基础营建木材，用于修木栈桥、木栅栏、樟木箱与烧窑燃料。",
  },
  mat_bamboo = {
    id = "mat_bamboo", name = "瑶溪毛竹", kind = "material", maxStack = 99,
    sell = 10, codex = true, color = 0x5fa352, accent = 0xa8de85,
    desc = "瑶溪山坡采下的毛竹，可用来扎制防风竹灯笼与蓝夹缬染架。",
  },
  mat_stone = {
    id = "mat_stone", name = "温州青石", kind = "material", maxStack = 99,
    sell = 12, codex = true, color = 0x6f7b85, accent = 0xa7b4bd,
    desc = "质地坚密的海滨青石，用于铺青石板巷、筑防浪石堤与垒瓯窑。",
  },
  mat_clay = {
    id = "mat_clay", name = "瓯窑瓷土", kind = "material", maxStack = 99,
    sell = 16, codex = true, color = 0xa68c74, accent = 0xd4beaa,
    desc = "瑶溪东岸的细腻黏土，投入瓯窑炉后可烧制青瓷。",
  },
  mat_herb = {
    id = "mat_herb", name = "铁皮石斛", kind = "produce", maxStack = 99,
    sell = 95, stamina = 45, codex = true, color = 0x5c9650, accent = 0xf2d974,
    desc = "生长在瑶溪山崖湿石之间，寺前街行商会收购。",
  },
  mat_cloth = {
    id = "mat_cloth", name = "原白土布", kind = "material", maxStack = 99,
    buy = 20, sell = 10, color = 0xf0e7d5, accent = 0xc7bba6,
    desc = "寺前街购得的素白棉布，放入蓝夹缬染缸可印染出靛蓝花布。",
  },
  mat_tide_core = {
    id = "mat_tide_core", name = "镇海青石核", kind = "material", maxStack = 99,
    sell = 180, codex = true, color = 0x45b8ad, accent = 0xc9fff7,
    desc = "击退东海海煞 Boss【锁潮巨蟹】掉落的稀有镇海晶核！用于升级 Lv.3 镇海大坝与 Lv.3+ 永昌堡庇护所。",
  },
  item_summon_boss = {
    id = "item_summon_boss", name = "引潮海盐灯", kind = "consumable", maxStack = 10,
    sell = 50, color = 0x52c4bd, accent = 0xffe482,
    desc = "带到东海岸线的引潮礁坛，按 E 点灯召唤锁潮巨蟹。击败后可获得镇海青石核。",
  },

  -- 温州非遗工坊成品
  prod_celadon = {
    id = "prod_celadon", name = "缥瓷青釉盏", kind = "product", maxStack = 99,
    sell = 145, codex = true, color = 0x6fb3a6, accent = 0xbef2e6,
    desc = "釉色青碧透亮的瓯窑器物，可交付寺前街海丝商行的青瓷委托。",
  },
  prod_indigo_cloth = {
    id = "prod_indigo_cloth", name = "蓝夹缬花布", kind = "product", maxStack = 99,
    sell = 135, codex = true, color = 0x2a528a, accent = 0xeef5fc,
    desc = "温州国家级非遗蓝夹缬技艺印染的蓝白吉祥花布，素雅耐看。",
  },
  prod_fishball = {
    id = "prod_fishball", name = "温州鱼丸", kind = "product", maxStack = 99,
    sell = 115, stamina = 65, codex = true, color = 0xf2e4c9, accent = 0xd96b43,
    desc = "地道温州小吃，鲜弹滑嫩配米醋胡椒，吃一碗浑身回满干劲。",
  },

  -- 可建造方块与温州工坊（placeable = true）
  blk_stone_road = {
    id = "blk_stone_road", name = "青石板路", kind = "tile_place", placeable = true,
    groundType = "stone_road", maxStack = 99, sell = 8, color = 0x7c8894, accent = 0xb5c2cc,
    desc = "铺设在陆地网格，打造温州古巷风貌，踩在上面移速提升 25%。",
  },
  blk_wood_bridge = {
    id = "blk_wood_bridge", name = "木栈桥", kind = "tile_place", placeable = true,
    groundType = "bridge", maxStack = 99, sell = 10, color = 0x9c6e46, accent = 0xd4a474,
    desc = "铺设在水面或浅滩上，打通通往海湾礁石的亲水栈道。",
  },
  blk_fence = {
    id = "blk_fence", name = "竹木栅栏", kind = "building", placeable = true,
    buildingId = "fence", solid = true, maxStack = 99, sell = 10, color = 0x996d44, accent = 0xd4a772,
    desc = "围合农田与庭院，清晰划分家园分区，增添古村烟火气。",
  },
  blk_wave_wall = {
    id = "blk_wave_wall", name = "防浪石堤", kind = "building", placeable = true,
    buildingId = "wave_wall", solid = true, maxStack = 99, sell = 25, codex = true,
    color = 0x5c6b78, accent = 0x9eb2bf,
    desc = "在东海岸线的缺口砌堤，保护后方盐池。用匠作锤或右键收回，保留等级。",
  },
  blk_lantern = {
    id = "blk_lantern", name = "防风竹灯笼", kind = "building", placeable = true,
    buildingId = "lantern", solid = true, maxStack = 99, sell = 28, codex = true,
    color = 0xd9573b, accent = 0xffcf6e,
    desc = "温州古渡暖红竹编灯笼，夜间洒下暖光，并强化周围防浪石堤。",
  },
  ws_ou_kiln = {
    id = "ws_ou_kiln", name = "瓯窑炉", kind = "building", placeable = true,
    buildingId = "ou_kiln", solid = true, maxStack = 10, sell = 60, codex = true,
    color = 0x8a5b48, accent = 0x6fb3a6,
    desc = "温州瓯窑柴烧炉：按E投入【2瓯窑瓷土+1原木】，烧制缥瓷青釉盏。",
  },
  ws_dye_vat = {
    id = "ws_dye_vat", name = "蓝夹缬染缸", kind = "building", placeable = true,
    buildingId = "dye_vat", solid = true, maxStack = 10, sell = 55, codex = true,
    color = 0x365b8c, accent = 0x99c7f0,
    desc = "温州蓝夹缬印染工坊：按E投入【2靛蓝草+1原白土布】，染出蓝夹缬花布。",
  },
  ws_fishball_pot = {
    id = "ws_fishball_pot", name = "温州鱼丸锅", kind = "building", placeable = true,
    buildingId = "fishball_pot", solid = true, maxStack = 10, sell = 50, codex = true,
    color = 0x524c54, accent = 0xf2c97d,
    desc = "古渡热气腾腾的鱼丸灶：按E投入【1跳跳鱼/2花蛤+1粗海盐】，煮出温州鱼丸。",
  },
  blk_storage_box = {
    id = "blk_storage_box", name = "仓储木箱", kind = "building", placeable = true,
    buildingId = "storage_box", solid = true, maxStack = 20, sell = 20,
    color = 0x7d5632, accent = 0xd4a86a,
    desc = "工坊与仓储区专用樟木仓箱，用于整理农产与加工原料。",
  },
}

Items.CROPS = {
  ougan = {
    name = "温州瓯柑", days = 3, regrow = 2, yieldId = "crop_ougan", yieldCount = 2,
    leafColor = 0x3b7d3e, fruitColor = 0xf59e24,
  },
  tea = {
    name = "永嘉早茶", days = 2, regrow = 1, yieldId = "crop_tea", yieldCount = 2,
    leafColor = 0x529c4b, fruitColor = 0xbef08d,
  },
  indigo = {
    name = "靛蓝草", days = 2, regrow = nil, yieldId = "crop_indigo", yieldCount = 2,
    leafColor = 0x346b6e, fruitColor = 0x4b87d6,
  },
}

Items.CODEX_ORDER = {
  "crop_ougan", "crop_tea", "crop_indigo",
  "sea_clam", "sea_mudskipper", "sea_laver", "sea_salt",
  "mat_bamboo", "mat_stone", "mat_clay", "mat_herb",
  "blk_wave_wall", "blk_lantern",
  "ws_ou_kiln", "ws_dye_vat", "ws_fishball_pot",
  "prod_celadon", "prod_indigo_cloth", "prod_fishball",
}

for level, name in ipairs({ "青石防浪堤", "镇海巨石堤" }) do
  local item = {}
  for k,v in pairs(Items.LIST.blk_wave_wall) do item[k] = v end
  item.wallLevel = level + 1
  item.name = name
  item.id = "blk_wave_wall_" .. item.wallLevel
  item.codex = false
  Items.LIST[item.id] = item
end

function Items.get(id)
  return Items.LIST[id]
end

return Items
