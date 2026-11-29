local map = require("data.east_coast_map")

-- 游戏坐标从西南角起算（每格 32 像素）。
return {
  map = map,
  arrivalByBoat = { 9, 6 },
  arrivalByRoad = { 7, 44 },
  returnByBoat = { 9, 3 },
  returnByRoad = { 5, 44 },
  seawall = { x = 56, south = 20, north = 37, lowlandWest = 52, lowlandEast = 55 },
  lighthouse = { 56, 52 },
  altar = { 61, 13 },
  bossSpawn = { 61, 17 },
  battleArea = { 52, 10, 64, 43 },
  saltBeds = { { 53, 23 }, { 53, 29 }, { 53, 37 } },
  nearshore = {
    { 59, 13, "clam_spot" }, { 60, 20, "clam_spot" }, { 59, 17, "clam_spot" },
    { 60, 27, "clam_spot" }, { 62, 42, "clam_spot" }, { 62, 50, "clam_spot" },
    { 61, 21, "mudskipper_spot" }, { 60, 43, "mudskipper_spot" },
    { 62, 10, "laver_rock" }, { 62, 46, "laver_rock" }, { 62, 54, "laver_rock" },
    { 58, 11, "driftwood" }, { 61, 37, "driftwood" }, { 59, 52, "driftwood" },
    { 58, 22, "salt_pile" }, { 61, 45, "salt_pile" }, { 60, 53, "salt_pile" },
    { 58, 36, "clam_spot" }, { 59, 31, "clam_spot" }, { 59, 28, "mudskipper_spot" },
    { 58, 50, "salt_pile" }, { 63, 12, "driftwood" },
  },
  atLowTide = {
    { 66, 23, "clam_spot" }, { 68, 33, "clam_spot" }, { 70, 42, "clam_spot" },
    { 66, 20, "mudskipper_spot" }, { 69, 24, "mudskipper_spot" }, { 70, 46, "mudskipper_spot" },
    { 72, 22, "laver_rock" }, { 71, 45, "laver_rock" }, { 68, 49, "laver_rock" },
    { 65, 27, "salt_pile" }, { 70, 22, "salt_pile" }, { 70, 40, "salt_pile" },
    { 66, 44, "driftwood" }, { 65, 21, "driftwood" },
  },
  -- 旧存档用行列编码记录当天已采集的位置。按原采集点顺序迁移。
  legacyHarvest = {
    nearshore = { 1340,2043,1750,2752,4249,5055,2156,4355,1052,4657,5454,
      1141,3748,5234,2245,4548,5352,3540,3138,2845,5046,1247 },
    atLowTide = { 2364,3369,4270,1969,2471,4671,2273,4674,4972,2763,2270,4071,4464,1870 },
    saltBeds = { 2328,2928,3528 },
  },
}
