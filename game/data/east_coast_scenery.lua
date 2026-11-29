local layout = require("data.east_coast_map")
local coast = "assets/sw/east_coast/"
local harbor = "assets/sw/harbor_landmarks/"
local village = "assets/sw/village/"
local mountain = "assets/sw/mountain_landmarks/"
local flora = village .. "flora/"
local props = village .. "props/"

local scenery = {
  terrainPrefix = coast,
  walls = layout.walls,
  contactShadow = coast .. "contact_shadow.png",
  westernGround = coast .. "western_ground.png",
  westernRidges = {
    { coast .. "daluo_western_ridge.png", -433, 805, 686, 1580, 0.69 },
    { coast .. "daluo_western_ridge.png", -404, -34, 668, 2155 },
  },
  waterOpacity = 0.58,
  vegetationTint = 0xbab5ab,
  buildingTint = 0xd5c3b8,
  propTint = 0xcec0b0,
  { flora .. "flora_shrub.png",
    { 3.6,45.7 }, { 11,49.4 }, { 5.1,54.7 }, { 8.7,54.9 }, { 9.3,47.5 },
    { 11.2,36.9 }, { 11,26.3 }, { 10.6,18.3 }, { 10.8,12.7 },
    { 21.7,5 }, { 28.6,4.7 }, { 36.1,4.8 }, { 43.2,4.7 }, { 50.8,5.4 },
    { 49.7,61.4 }, { 38.1,61.5 }, { 29.4,61.6 }, { 23.5,61.6 },
    { 51.6,53.5 }, { 54,46.4 }, { 55.2,40.7 }, { 52.1,13.6 },
    { 20.6,16.8 }, { 23.5,25.2 }, { 28.1,29.5 }, { 33.7,42.4 }, { 36.4,19 },
    { 41.5,26.5 }, { 44,39 }, { 42,48.3 }, { 24.2,51.5 }, { 36.3,51.5 },
  },
  { flora .. "flora_camellia.png",
    { 4.1,48.1 }, { 7.4,54.6 }, { 9.4,49.2 }, { 5.3,47.4 }, { 10.2,53.6 },
    { 20.1,26 }, { 27.8,31.5 }, { 36.3,48.6 }, { 42,21 }, { 44,52.3 },
    { 27.1,4.7 }, { 36.6,61.4 }, { 52.9,57.8 },
  },
  { flora .. "flora_wildflower_white.png",
    { 21.1,23.5 }, { 23.7,24.5 }, { 24,37.8 }, { 21.4,39.9 }, { 20.1,49.8 },
    { 27.6,21.1 }, { 28.2,27.6 }, { 30.7,42.3 }, { 34.1,40.3 }, { 36.3,49.7 },
    { 40.7,19.4 }, { 43.1,26.2 }, { 44.2,33.7 }, { 41.3,38.8 }, { 43.9,49.9 },
    { 5.1,54.4 }, { 7.8,54.4 }, { 10.2,52 }, { 9.4,44 }, { 53.2,55.6 }, flat = true,
  },
  { flora .. "flora_fern.png",
    { 22.45,17.72 }, { 23.1,18.35 }, { 24.4,22.5 }, { 24.07,26.6 },
    { 28.21,35.91 }, { 29.17,29.1 }, { 29.9,40.95 }, { 30.23,41.61 },
    { 33.92,31.19 }, { 35.83,44.09 }, { 36.76,44.35 }, { 37.75,38.05 },
    { 41.25,25.64 }, { 43.48,25.71 }, { 43.06,42.98 }, { 43.67,46.77 },
    { 5.9,48.63 }, { 9.6,47.89 }, { 10.48,46.1 }, flat = true,
  },
  { flora .. "flora_moss_fern_pebble.png",
    { 23.64,20.12 }, { 24.05,22.88 }, { 27.05,33.1 }, { 27.65,33.61 },
    { 28.2,40.84 }, { 30.81,41.9 }, { 33.75,27.22 }, { 35.94,41.17 },
    { 37.45,30.83 }, { 39.72,43.54 }, { 40.6,44.31 }, { 42.25,49.15 },
    { 2.51,49.5 }, { 4.56,48.52 }, { 9.18,49.86 }, flat = true,
  },
  { flora .. "prop_bamboo_fence.png",
    { 4.9,15.4 }, { 7.3,15.5 }, { 4,22.7 }, { 6.1,22.75 }, { 4.2,27.3 },
    { 6.7,27.5 }, { 3.6,37.2 }, { 6.3,37.2 }, { 19.7,23.4 }, { 42.1,49.9 },
  },
  { flora .. "flora_iris_reeds.png", { 5.3,51.5 }, { 7.5,48.7 }, { 9.6,52.6 },
    { 13.3,46.5 }, { 13.3,21.5 }, { 50.8,42.7 }, { 50.8,27.5 }, { 27,6.1 },
    { 61.5,18.4 }, { 62,39.5 }, { 62.4,47.5 }, { 61.7,57.2 }, flat = true },
  { harbor .. "meadow_grass_a.png", { 3,24 }, { 10,24 }, { 7,38 }, { 17,4 },
    { 19,4 }, { 48,62 }, { 37,56 }, { 20,56 }, { 59,55 }, { 57,6 }, { 61,10 },
    { 60,30 }, { 59,41 }, { 58,24 }, { 52.3,40 }, { 54.8,47 }, flat = true },
  { harbor .. "meadow_grass_b.png", { 4,16 }, { 3,31 }, { 8,34 }, { 5,39 }, { 11,32 },
    { 53,8 }, { 52.4,15 }, { 56.5,17 }, { 60.4,41 }, { 60.3,51.8 },
    { 20.2,20 }, { 44.3,31 }, { 35,26 }, { 28,43 }, flat = true },
  { props .. "prop_fish_rack.png", { 12,4.8 }, { 7.4,5.2 }, { 58.3,12.3 } },
  { props .. "prop_woodpile.png", { 54.7,51.5 }, { 8.1,7.1 }, { 52.3,38.8 } },
  trees = {
    { "camphor", { 4,12 }, { 8,18 }, { 7,27 }, { 3.5,36 }, { 9,41 }, { 3.5,54 },
      { 10.3,56.3 }, { 7,58 }, { 13,62.7 }, { 17.1,61.8 }, { 23,62.1 }, { 39,62.5 }, { 46.5,62.5 },
      { 43.3,5 }, { 17,4.7 }, { 54,58.2 }, { 57.4,57.8 }, { 53.4,42.5 },
      { 23,15.8 }, { 28.1,23.7 }, { 35.8,40.5 }, { 43.8,24.5 }, { 43,50.1 } },
    { "tallow", { 3.5,45 }, { 4.6,48.2 }, { 9.9,50.5 }, { 8.7,55.5 }, { 11.6,38.5 },
      { 20.2,62.5 }, { 25.2,61.8 }, { 36.9,61.4 }, { 47.4,61.8 }, { 38.9,4.9 }, { 25,4.6 },
      { 20.4,35.5 }, { 29.5,37.3 }, { 36.4,21 }, { 43.9,28.4 }, { 24.2,46.7 }, { 40.6,42.6 },
      { 52.6,45.3 }, { 56.6,50 }, { 57.5,14.3 },
      { 20.9,15.0 }, { 27.7,20.4 }, { 36.5,51.7 }, { 29.2,51.9 }, { 43.7,41.9 },
      { 2.1,20.7 }, { 3.2,25.4 }, { 6.6,31.3 }, { 6.4,33.3 }, { 3.4,33.3 } },
  },
  boats = {
    { village .. "wenzhou_wupeng_boat.png", 11.8, 2.4 },
    { village .. "wenzhou_fishing_sampan.png", 21.3, 7.1, phase = 0.8 },
    { village .. "wenzhou_fishing_sampan.png", 43.1, 7.6, phase = 1.9 },
    { village .. "wenzhou_fishing_sampan.png", 49.2, 41.4, phase = 3.1 },
    { village .. "wenzhou_fishing_sampan.png", 28.1, 58.9, phase = 1.7 },
    { village .. "wenzhou_fishing_sampan.png", 25.4, 31.8, phase = 4.1, scale = 0.51 },
    { village .. "wenzhou_fishing_sampan.png", 38.6, 47.9, phase = 2.1, scale = 0.47 },
    { village .. "wenzhou_fishing_sampan.png", 70.5, 11.6, phase = 3.7 },
    { village .. "wenzhou_fishing_sampan.png", 74.6, 53.5, phase = 5.5 },
  },
  props = {
    { mountain .. "mountain_ancient_pine_b.png", 11, 61, scale = 0.82, sill = 13 },
    { flora .. "prop_moss_boulder.png", 4.8, 56.8, sill = 7 },
    { flora .. "prop_moss_boulder.png", 7.4, 57.1, sill = 7 },
    { flora .. "prop_moss_boulder.png", 2.4, 55.6, sill = 7 },
    { flora .. "prop_moss_boulder.png", 58.6, 8.3, sill = 7 },
    { flora .. "prop_moss_boulder.png", 60.6, 15.3, sill = 7 },
    { flora .. "prop_moss_boulder.png", 61.9, 47.7, sill = 7 },
    { flora .. "prop_moss_boulder.png", 63.4, 56.9, sill = 7 },
    { props .. "prop_village_well.png", 33.8, 19.45, sill = 7, collider = { 11, 8 } },
    { props .. "prop_village_well.png", 35.3, 29.15, sill = 7, collider = { 10, 7 } },
    { flora .. "prop_stone_lantern.png", 28.3, 42.7, sill = 6 },
    { flora .. "prop_stone_lantern.png", 30.8, 42.7, sill = 6 },
    { flora .. "flora_shrub.png", 34.5, 32.3, sill = 5 },
    { harbor .. "harbor_market_stall_red.png", 30.3, 19.65, scale = 0.62, sill = 7,
      bound = { -24, 6, 24, 23 } },
    { harbor .. "harbor_market_stall_ochre.png", 33.7, 20.8, scale = 0.63, sill = 7,
      bound = { -23, 6, 23, 23 } },
    { props .. "prop_woodpile.png", 22.9, 29.7, sill = 7 },
    { props .. "prop_fish_rack.png", 40.9, 35.8, sill = 7 },
    { props .. "prop_fish_rack.png", 27.9, 25.4, sill = 7 },
  },
  structures = {},
}

-- 每个民居有各自的平面占地，留出沿河和桥头的通道。
local homes = {
  { "lantern", 21.5, 18.2, 0.090 }, { "sm_b", 21.9, 25.5, 0.82 },
  { "courtyard", 21.6, 36.8, 0.80 }, { "sm_a", 21.7, 46.7, 0.81 },
  { "east", 29, 16.8, 0.76 }, { "lantern", 35.1, 16.2, 0.084 },
  { "courtyard", 29.2, 26.5, 0.70 }, { "east", 35, 26.9, 0.76 },
  { "lantern", 28.8, 36.5, 0.078 }, { "sm_b", 35.2, 38.9, 0.72 },
  { "east", 29, 46.8, 0.78 }, { "courtyard", 35.5, 47.2, 0.78 },
  { "sm_b", 42.7, 16.1, 0.80 }, { "lantern", 42.9, 26.2, 0.087 },
  { "east", 42.6, 37.4, 0.81 }, { "lantern", 42.6, 47.2, 0.084 },
  { "sm_a", 21.6, 30.8, 0.66 }, { "sm_b", 42.7, 30.8, 0.68 },
  { "sm_b", 22.0, 50.8, 0.68 }, { "sm_a", 41.9, 50.4, 0.68 },
  { "east", 29, 50.8, 0.70 }, { "lantern", 35.1, 50.8, 0.078 },
  { "sm_b", 6.6, 8.3, 0.82 }, { "sm_a", 57.7, 50, 0.73 },
  { "sm_a", 3.9, 50.3, 0.72 },
}
local prefixes = {
  sm_a = "harbor_cottage_sm_a", sm_b = "harbor_cottage_sm_b",
  east = "harbor_east_cottage", courtyard = "harbor_cottage_courtyard",
  chen = "harbor_chen_cottage", wide = "harbor_wide_cottage",
}
for _, home in ipairs(homes) do
  local single = home[1] == "lantern"
  local prefix = not single and harbor .. prefixes[home[1]] .. "_detail_" or nil
  scenery.structures[#scenery.structures + 1] = {
    base = single and coast .. "fort_lantern_house.png" or prefix .. "base.png",
    roof = prefix and prefix .. "roof.png", tint = single and 0xf4e9dc or nil,
    gx = home[2], gy = home[3], scale = home[4], sill = 9,
    bounds = { { -40, 8, 40, 43 } }, fadeBox = { -62, 28, 62, 112, 0.42 },
  }
end
-- 三座历史宅院在河巷中保留独立前院，游客可从街道走进院内。
for _, court in ipairs({
  { "courtyard", 29.5, 42.15, 0.85, 43 }, -- 王氏宗祠
  { "chen", 35.4, 31.25, 0.75, 48 }, -- 都堂第
  { "wide", 21.6, 42.15, 0.78, 49 }, -- 右司马第
}) do
  local prefix = harbor .. prefixes[court[1]] .. "_detail_"
  local span = court[5]
  scenery.structures[#scenery.structures + 1] = {
    base = prefix .. "base.png", roof = prefix .. "roof.png",
    gx = court[2], gy = court[3], scale = court[4], sill = 9,
    bounds = { { -span, 12, span, 47 } }, fadeBox = { -span - 16, 34, span + 16, 120, 0.42 },
  }
end
scenery.structures[#scenery.structures + 1] = {
  base = harbor .. "harbor_hex_pavilion_detail_base.png", roof = harbor .. "harbor_hex_pavilion_detail_roof.png",
  gx = 10.7, gy = 52.3, scale = 0.83, sill = 9, bounds = { { -35, 11, 35, 39 } },
  fadeBox = { -58, 25, 58, 123, 0.45 },
}

for _, p in ipairs({ {31,6.0}, {33,6.0}, {31,61.4}, {33,61.4}, {11.7,34.1},
  {11.7,31.9}, {52.3,34}, {52.3,36}, {7.6,5.8}, {10.4,5.6}, {54.8,44.3},
  {30.6,14.1}, {33,17.9}, {30.8,19.5}, {33.15,23.7}, {31,28.6}, {33.1,33.4},
  {29.6,34.5}, {33.25,37.2}, {31,43.9}, {33.15,47.6}, {31.05,52},
  {23.65,22.7}, {27.2,33.4}, {24.2,44.2}, {36.95,21.4}, {40.1,33.4}, {40.3,44.15},
  {22.8,41.1}, {28.75,40.4}, {36.2,30.3}, {43.8,38.1} }) do
  scenery.props[#scenery.props + 1] = { coast .. "lane_lantern.png", p[1], p[2], sill = 4, tint = 0xfff1da }
end

for _, p in ipairs({
  { "prop_woodpile.png", 21.0,18.55 }, { "prop_fish_rack.png", 22.4,22.55 },
  { "prop_woodpile.png", 30.1,17.1 }, { "prop_fish_rack.png", 28.6,22.55 },
  { "prop_woodpile.png", 34.0,26.95 }, { "prop_woodpile.png", 36.3,32.55 },
  { "prop_fish_rack.png", 42.8,44.25 }, { "prop_woodpile.png", 43.7,50.78 },
}) do
  scenery.props[#scenery.props + 1] = { props .. p[1], p[2], p[3], scale = 0.77, sill = 6 }
end

scenery.groundLandmarks = {
  { "assets/sw/objects/water_lily.png", 24.95, 19.4, order = 3 },
  { "assets/sw/objects/water_lily.png", 26.15, 28.52, order = 3 },
  { "assets/sw/objects/water_lily.png", 25.2, 37.7, order = 3 },
  { "assets/sw/objects/water_lily.png", 38.3, 23.8, order = 3 },
  { "assets/sw/objects/water_lily.png", 38.6, 43.15, order = 3 },
  { "assets/sw/objects/water_lily.png", 7.12, 49.95, order = 3 },
  { "assets/sw/objects/water_lily.png", 8.92, 52.2, order = 3 },
}

return scenery
