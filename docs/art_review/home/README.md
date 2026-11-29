# 《永昌古渡》主地图（永昌堡主家园 / `home`）专项美术审计资料包

> 采集时间：2026-11-29｜引擎：Dora SSR 1.10.2｜代码基线：Git `master @ 56f293e`（只读采集，未改动任何地图、代码或美术资产）
> 光照与镜头条件：全部截图均取自 Dora SSR 实机渲染，统一使用默认昼间光照（`morning_jade`），不加任何后期滤镜；除全景俯视图使用 `1.0x` 整数原生分辨率外，其余 7 张全部保持默认游玩整数缩放倍率 `camZoom = 2.0`（对应 `game/init.lua` 中 `DEFAULT_ZOOM_IDX = 3`）。

---

## 一、实机画面清单（共 8 张）

| 序号 | 文件名 | 审查区域 | 镜头中心 `(camX, camY)` | 缩放与分辨率 | 说明 |
| :---: | :--- | :--- | :---: | :---: | :--- |
| 1 | [01_home_full_panorama.png](01_home_full_panorama.png) | 完整主地图全景俯视图 | `(1280, 1040)` | `1.0x` · `2560×2080` | 覆盖整张 `80×65` 格（`32px/格`）主家园，1:1 原生像素无缩放模糊 |
| 2 | [02_home_ancestral_courtyard.png](02_home_ancestral_courtyard.png) | 正常游戏视角下的祖宅合院 | `(1392, 1810)` | `2.0x` · `1920×1080` | 正屋、西厢手作工坊、东厢侧仓、百年古榕、围墙高台与院内设施 |
| 3 | [03_home_stairs_farmland.png](03_home_stairs_farmland.png) | 祖宅石阶与农田连接区域 | `(1104, 1360)` | `2.0x` · `1920×1080` | 祖宅南崖石阶、石灯笼、前坪青石广场、土路过渡、竹篱笆与耕地 |
| 4 | [04_home_west_pasture_lotus.png](04_home_west_pasture_lotus.png) | 西村牧场与荷塘 | `(512, 944)` | `2.0x` · `1920×1280` | 耕牛山羊木栏棚、水牛/山羊、鸡鸭竹舍、鸡鸭、土路与荷塘戏水麻鸭 |
| 5 | [05_home_east_shops_watertown.png](05_home_east_shops_watertown.png) | 东岸商铺与水乡建筑群 | `(2080, 1232)` | `2.0x` · `1920×1200` | 永昌茶肆杂货铺、永昌铁木匠铺、临水青瓦茶亭、枕河渔户阿海院与青石街 |
| 6 | [06_home_central_creek_bridges.png](06_home_central_creek_bridges.png) | 中溪及两座青石拱桥 | `(1856, 1072)` | `2.0x` · `1920×1320` | 聚福桥（北拱桥）、南青石拱桥、穿村清溪、舴艋小舟与老陈院/茶亭 |
| 7 | [07_home_south_dock_wupeng_boats.png](07_home_south_dock_wupeng_boats.png) | 南岸大码头与乌篷船 | `(1424, 416)` | `2.0x` · `1920×1080` | 永昌古渡大码头、牌楼、木栈台、宋韵大乌篷渡船及南岸水系 |
| 8 | [08_home_default_spawn_view.png](08_home_default_spawn_view.png) | 当前默认游戏镜头下的主角出生位置 | `(1392, 1730)` | `2.0x` · `1920×1080` | 主角位于 `r4_courtyard_data.lua` 默认出生点 `(gx=44, gy=54)`，严格按 `init.lua` 相机高程补偿 `y + 10 + elevZ * 0.65` 取景 |

---

## 二、主地图构建脚本保留状态审计

### 1. 脚本完整保留情况（本地完整，但尚未全部纳入 Git 追踪）

主地图（`home`）的全部程序化构建脚本均完整保留在本机工作区 `实验_岩壁管线_20261126/scripts/` 目录下，按演进链路分为：

| 阶段 / 脚本 | 行数 | 负责内容 | Git 追踪状态 |
| :--- | :---: | :--- | :--- |
| `build_v8_sculpted_oblique_walls.py` | 733 | 祖宅高台 3/4 斜视围墙环与角柱/瓦顶 | 未入库（位于未追踪实验目录） |
| `build_wenzhou_village_assets.py` | 1,113 | V11 主村基础骨架（初版 `village_world.tmx`、`village_layout.lua` 与基础水乡结构） | 未入库 |
| **`build_v12_lush_wenzhou_terrain.py`** | **1,172** | **当前线上 `village_world.tmx` + `8875` 瓦片图集 + `village_flora.lua` 的最终权威生成器**（并同步刷新 `village_layout.lua` 的 `trees`/`water`/`road`/`farmable`） | 未入库 |
| `build_v14_leafy_wenzhou_trees.py` | 507 | 村外 4 大温州本土树种（香樟/重阳木/乌桕/瓯柑）分体 `trunk/canopy` | 未入库 |
| `build_v15_wenzhou_landmark_bridge.py` | 453 | 聚福桥/南拱桥（`224×128` 青石拱桥） | 未入库 |
| `build_v20_wenzhou_buildings_dock_boats.py` | 1,088 | 东岸商铺/铁木匠铺/茶亭/渔户/染坊/老陈院/畜舍/大码头/乌篷船精修分件 | 未入库 |
| `build_v20_wenzhou_livestock_and_props.py` | 465 | 永强麻鸭、三黄鸡、浙南山羊、水牛与牧场道具 | 未入库 |

> **风险提示（审计重点）**：上述 Python 脚本目前仅存在于本机 `实验_岩壁管线_20261126/scripts/` 目录，尚未迁移提交到 Git 仓库的受控目录（如 `tools/`）；若换机或仅克隆 GitHub 仓库，将无法直接重跑地形重建。

---

## 三、`village_world.tmx` 与 `8875` 瓦片地形图集的生成机制

### 1. 输出产物结构
- **Tiled 地图文件**：`game/assets/sw/maps/village_world.tmx`
  - 尺寸：`80 × 65` 格，`32 × 32 px/格`（总世界画布 `2560 × 2080 px`）
  - 图层共 **9 层**：
    - `VillageGround`（`id=1`）：整张主地图静态地形底层（草地、青石村道、黄土碎石道、耕地垄沟、溪岸驳岸、深水底色、荷塘底色与祖宅高台衔接底图）
    - `VillageWater_0` ～ `VillageWater_7`（`id=2..9`）：**8 帧水面动态波纹叠加层**（运行时在 `sprite_layer.lua` 中逐帧轮显）
- **Tiled 图集定义**：`game/assets/sw/maps/yongchang_village_terrain_32.tsx`
  - `tilewidth="32"`, `tileheight="32"`, `tilecount="8875"`, `columns="96"`
- **瓦片图集纹理**：`game/assets/sw/tilesets/yongchang_village_terrain_32.png`
  - 尺寸：`3072 × 2976 px`（`96 列 × 93 行`，可容纳 `8928` 格，实际填充 `8875` 个去重瓦片，严格控制在 GPU `4096×4096` 纹理上限内）

### 2. 为什么会产生 `8875` 个独立瓦片？（核心生成方式）
与传统手工在 Tiled 中用 30～80 块模块化地皮拼图不同，`build_v12_lush_wenzhou_terrain.py` 采用的是**「整图程序化像素合成 → 按 32×32 切片并按 RGBA 字节哈希去重打包为 TMX」**管线：

1. **提取参考底皮**：从外部 AI 像素地形表采样草地纹理、青石板/碎石路纹理、驳岸苔石与耕土色调，并按基准绿 `#73B15E` 统一草地色相。
2. **整图逐像素绘制（`2560 × 2080 px`）**：
   - 使用欧氏距离场（SDF）绘制穿村清溪、南岸河道与西村荷塘的渐变水深、浅滩卵石带与青苔驳岸；
   - 按坐标区间绘制青石村道、西村黄土路、耕地水平垄沟、祖宅高台崖脚过渡以及逐像素哈希扰动；
   - 单独生成 **8 帧** `2560 × 2080 px` 透明叠加层（`VillageWater_0..7`），在开阔水面绘制 1px 柔和弧形溪纹和随正弦相位呼吸的 1px 浅青岸线涟漪。
3. **无损切片与去重（`slice_layer`）**：
   - 遍历 `VillageGround`（`5200` 格）及 8 层 `VillageWater_0..7` 的所有非全透明 `32×32` 格；
   - 以 `np.array(crop).tobytes()` 做**完全字节匹配去重**。因为整图存在连续 SDF 水深渐变、逐像素噪声与 8 帧不同相位的 1px 水纹，绝大多数格子互不相同，最终汇总去重为 **`8875` 个唯一 `32×32` 瓦片**，按 `96` 列排入 `yongchang_village_terrain_32.png`，并写出 `.tsx` 与 `.tmx`。

> **架构影响提示（供美术与工程审查参考）**：由于 `village_world.tmx` 本质上是“切片烤制后的整图容器（Mega-texture in TMX）”而非真正的小型可复用模块化瓦片集，因此**几乎无法在 Tiled 编辑器里直接手工刷图微调**——任何地皮/岸线/道路改动都必须回到 Python 脚本修改参数后整图重烤，或改为瑶溪 V22 式的真正 32×32 模块化瓦片集。

---

## 四、原始制作源现状核查

`build_v12_lush_wenzhou_terrain.py`（及前序 `build_wenzhou_village_assets.py`）依赖的原始制作源实测路径与存在状态如下：

| 依赖类别 | 源文件路径 | 本机状态 | 是否在 Git 仓库内 |
| :--- | :--- | :---: | :---: |
| V12 地形源图 v1 | `C:\Users\小zp\.gemini\antigravity\brain\cbddfe4c-ecac-46f5-b70b-e37228e93c45\wenzhou_rpg_terrain_tileset_1795689977202.jpg` | 存在 | **否（在外部脑缓存目录！）** |
| V12 地形源图 v2 | `C:\Users\小zp\.gemini\antigravity\brain\cbddfe4c-ecac-46f5-b70b-e37228e93c45\wenzhou_rpg_terrain_tileset_v2_1795690003490.jpg` | 存在 | **否（在外部脑缓存目录！）** |
| V12 花草道具源图 | `C:\Users\小zp\.gemini\antigravity\brain\cbddfe4c-ecac-46f5-b70b-e37228e93c45\wenzhou_nature_props_sheet_1795689986833.jpg` | 存在 | **否（在外部脑缓存目录！）** |
| 祖宅院面基准参考 | `快照/pre_v3_highland_20261126/game/assets/sw/tilesets/r6_left_courtyard_32.png` | 存在 | 否（`快照/` 被 `.gitignore` 忽略） |
| 宋韵青绿草地基准 | `game/assets/sw/tilesets/celadon_terrain_32.png` | 存在 | 是 |
| 祖宅正屋/侧仓/工坊底件 | `game/assets/sw/buildings_r4/*`、`game/assets/sw/buildings_r5/r5_house_full.png` | 存在 | 是 |

---

## 五、重新构建方法（本阶段仅记录，未执行重写）

如需在本机原环境完整重建主地图地形与关联表（依赖 Python `.venv` 中的 `Pillow` + `numpy`）：

```powershell
$py = "d:\开源游戏大赛\永昌古渡\实验_岩壁管线_20261126\.venv\Scripts\python.exe"
$sd = "d:\开源游戏大赛\永昌古渡\实验_岩壁管线_20261126\scripts"

# 1. 重建 village_world.tmx + yongchang_village_terrain_32.tsx/.png (8875 瓦片)
#    + 12 个花草道具 PNG + game/data/village_flora.lua + 同步 village_layout.lua 地形/碰撞表
& $py "$sd\build_v12_lush_wenzhou_terrain.py"

# 2. 若还需重建建筑/树木/石桥/码头/畜禽精灵，可按需依次重跑：
# & $py "$sd\build_v8_sculpted_oblique_walls.py"
# & $py "$sd\build_v14_leafy_wenzhou_trees.py"
# & $py "$sd\build_v15_wenzhou_landmark_bridge.py"
# & $py "$sd\build_v20_wenzhou_buildings_dock_boats.py"
# & $py "$sd\build_v20_wenzhou_livestock_and_props.py"
```

> **后续迁移建议（待审计后决定）**：若主地图进入下一轮重构，建议先将外部 brain 目录里的 3 张原始 JPG 归档进 `制作源/`，并评估是否将 `8875` 瓦片烤制管线升级为类似瑶溪 V22 的真正小型模块化 `32×32` 瓦片集＋独立动态水面层。
