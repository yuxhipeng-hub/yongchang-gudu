const fs = require("node:fs");
const path = require("node:path");
const zlib = require("node:zlib");
const buildFortArt = require("./fort_architecture.cjs");

const root = path.resolve(__dirname, "..");
const artDir = path.join(root, "assets/sw/east_coast");
const tiles = {width: 80, height: 65, size: 32};
const width = tiles.width * tiles.size;
const height = tiles.height * tiles.size;
const visualWest = -384;
const fort = {west: 18, east: 46, south: 11, north: 55};
const moat = {west: 12.5, east: 51.5, south: 5.5, north: 60.5};
const canals = [25.5, 38.5];
const channelWidths = [1.12, 0.75];
const inlets = [
  [23.5, 25.7, 16], [25.3, 27.7, 24], [23.7, 25.7, 29], [25.3, 28.4, 39], [23.5, 25.7, 49],
  [38.3, 40.9, 17], [36.7, 38.7, 26], [38.3, 40.7, 31], [36.2, 38.7, 41], [38.3, 40.9, 52],
];
const saltBasins = [23, 29, 37];
const fields = [
  {x: 5.0, y: 17.0, hx: 2.20, hy: 1.24},
  {x: 5.8, y: 21.1, hx: 2.55, hy: 1.36},
  {x: 4.9, y: 28.9, hx: 2.40, hy: 1.46},
  {x: 6.1, y: 35.5, hx: 2.45, hy: 1.48},
];
const gates = [
  {name: "迎川门", axis: "north", x: 32, y: fort.south},
  {name: "通市门", axis: "north", x: 32, y: fort.north},
  {name: "镇山门", axis: "east", x: fort.west, y: 33},
  {name: "环海门", axis: "east", x: fort.east, y: 35},
];
const bridges = [
  {x: 32, y: 7.5, hx: 0.91, hy: 2.25},
  {x: 32, y: 58.5, hx: 0.91, hy: 2.4},
  {x: 14.5, y: 33, hx: 2.35, hy: 0.91},
  {x: 49.5, y: 35, hx: 2.35, hy: 0.91},
  {x: 9, y: 2.85, hx: 0.76, hy: 1.5, timber: true},
  {x: 8, y: 51.1, hx: 0.66, hy: 3.25},
];
for (const x of canals) {
  for (const y of [22, 34, 45]) bridges.push({x, y, hx: 1.34, hy: 0.72});
}
const courts = [
  {x: 29.5, y: 41.5, hx: 1.55, hy: 1.75},
  {x: 35.35, y: 30.65, hx: 1.43, hy: 1.62},
  {x: 21.5, y: 42, hx: 1.8, hy: 1.5},
  {x: 31.95, y: 19, hx: 2.9, hy: 1.28},
];
const streets = [
  [9,3,9,10,0.64], [9,4.5,32,4.5,0.68], [32,4.5,32,14,0.82],
  [32,11,32,64,0.75], [32,62.2,55,62.2,0.56],
  [4.5,44,11,44,0.75], [10.8,11,10.8,46,0.68],
  [4.0,13.0,8.5,22,0.43], [8.5,22,7.7,31,0.43], [7.7,31,8.9,41.5,0.43],
  [10.8,7,10.8,11,0.68], [10.8,33,23,33,0.73],
  [42,35,61,35,0.73], [53,6,53,19.2,0.55],
  [55.2,16,55.2,44.5,0.55], [53,44,56.2,61,0.55],
  [54,18,59.5,18,0.57], [54,44,59.5,44,0.57],
  [52,4.5,55,9,0.52], [32,4.5,52,4.5,0.60],
  [19.8,22,44,22,0.66], [19.7,34,43.8,34,0.61],
  [19.8,45,44,45,0.62], [22.7,16,22.7,50,0.47],
  [41.1,16,41.1,51,0.47], [28.3,18,28.3,50,0.42],
  [35.7,18,35.7,50,0.42], [3.5,45,4.5,51,0.45],
  [4.5,51,5.7,54.8,0.45], [5.7,54.8,10.6,54.6,0.48],
  [10.6,54.6,11.3,48,0.48], [11.3,48,10.8,44,0.47],
];

const clamp = value => Math.max(0, Math.min(1, value));
const smooth = value => {
  const t = clamp(value);
  return t * t * (3 - 2 * t);
};
const blend = (from, to, t) => [
  from[0] + (to[0] - from[0]) * t, from[1] + (to[1] - from[1]) * t, from[2] + (to[2] - from[2]) * t,
];
const shade = (rgb, n) => [rgb[0] + n, rgb[1] + n, rgb[2] + n];
const worldPixel = tile => Math.round((tile - 0.5) * tiles.size);
function hash(x, y) {
  let n = Math.imul(x + 4051, 374761393) + Math.imul(y + 7937, 668265263);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
}
function noise(x, y, size) {
  const cx = Math.floor(x / size);
  const cy = Math.floor(y / size);
  const tx = smooth(x / size - cx);
  const ty = smooth(y / size - cy);
  const a = hash(cx, cy) * (1 - tx) + hash(cx + 1, cy) * tx;
  const b = hash(cx, cy + 1) * (1 - tx) + hash(cx + 1, cy + 1) * tx;
  return a + (b - a) * ty;
}

function roundedBorder(x, y, bounds, radius) {
  const dx = Math.max(bounds.west - x, x - bounds.east) + radius;
  const dy = Math.max(bounds.south - y, y - bounds.north) + radius;
  return Math.hypot(Math.max(0, dx), Math.max(0, dy)) + Math.min(0, Math.max(dx, dy)) - radius;
}

const innerBank = {west: 16.65, east: 47.35, south: 9.65, north: 56.35};
function moatDistance(x, y) {
  if (x < moat.west - 1 || x > moat.east + 1 || y < moat.south - 1 || y > moat.north + 1) return 1;
  return Math.max(roundedBorder(x, y, moat, 0.78), -roundedBorder(x, y, innerBank, 0.40));
}

function canalDistance(x, y) {
  const lateral = Math.min(Math.abs(x - canals[0]) - channelWidths[0], Math.abs(x - canals[1]) - channelWidths[1]);
  let distance = Math.max(lateral, 7.4 - y, y - 58.4);
  if (distance < 0 || x < 23 || x > 41 || y < 15 || y > 53) return distance;
  for (const [west, east, center] of inlets) {
    const edgeX = Math.max(0, west + 0.28 - x, x - east + 0.28);
    distance = Math.min(distance, Math.hypot(edgeX, y - center) - 0.35);
  }
  return distance;
}

function pondDistance(x, y) {
  const dx = (x - 7.55) / 2.67;
  const dy = (y - 51.1) / 2.9;
  return Math.hypot(dx, dy) - 1 + 0.12 * Math.sin(y * 3.5 + x);
}

function shoreX(y) {
  return 63.2 + 1.4 * Math.sin((y + 1) * 0.14) + 0.9 * Math.sin(y * 0.33)
    + 2.0 * Math.exp(-((y - 13) ** 2) / 54);
}

function shoreDistance(x, y, lowTide) {
  const spread = lowTide && y > 15 && y < 53 ? 9.1 * smooth((y - 15) / 7) * smooth((53 - y) / 7) : 0;
  return Math.max(x - shoreX(y) - spread, 2.6 - y + 0.35 * Math.sin(x * 0.34));
}

function mountainDistance(x, y) {
  const crest = Math.min(
    Math.hypot((x - 2.4) / 4.4, (y - 62.2) / 6.4),
    Math.hypot((x - 7.5) / 4.7, (y - 62.8) / 4.8),
    Math.hypot((x - 12.7) / 3.9, (y - 64.8) / 3.1),
  );
  const edge = y < 8 ? 5.2 : y < 32 ? 3.1 : 1.3;
  const westSlope = (x - edge + Math.sin(y * 0.28) * 0.61) / 3;
  return Math.min(westSlope, crest - 1 + 0.08 * Math.sin(x * 1.3 + y * 1.9));
}

const crossRecords = bridges.map(bridge => ({
  ...bridge, west: bridge.x - bridge.hx, east: bridge.x + bridge.hx,
  south: bridge.y - bridge.hy, north: bridge.y + bridge.hy,
}));

// The tiled lanes define movement. The masonry continues onto dry land and
// under the tower thresholds so the visible bridge has a proper abutment.
const visibleBridges = crossRecords.map((bridge, index) => {
  const [west, east, south, north] = [
    [0, 0, 0.32, 1.35], [0, 0, 1.30, 0.32],
    [0.44, 0.91, 0.15, 0.07], [0.91, 0.44, 0.15, 0.07],
  ][index] || [0.12, 0.12, 0.12, 0.12];
  return {
    ...bridge,
    west: bridge.west - west, east: bridge.east + east,
    south: bridge.south - south, north: bridge.north + north,
  };
});

function bridgeAt(x, y) {
  return crossRecords.find(bridge => x >= bridge.west && x <= bridge.east && y >= bridge.south && y <= bridge.north);
}

const streetSamples = streets.map(([x1, y1, x2, y2, width]) => ({
  x1, y1, dx: x2 - x1, dy: y2 - y1, length2: (x2 - x1) ** 2 + (y2 - y1) ** 2, width,
  west: Math.min(x1, x2) - width - 0.3, east: Math.max(x1, x2) + width + 0.3,
  south: Math.min(y1, y2) - width - 0.3, north: Math.max(y1, y2) + width + 0.3,
}));
function streetDistance(x, y) {
  let distance = 1;
  for (const street of streetSamples) {
    if (x < street.west || x > street.east || y < street.south || y > street.north) continue;
    const ox = x - street.x1;
    const oy = y - street.y1;
    const t = clamp((ox * street.dx + oy * street.dy) / street.length2);
    distance = Math.min(distance, Math.hypot(ox - t * street.dx, oy - t * street.dy) - street.width);
  }
  return distance;
}

function classify(x, y, lowTide) {
  if (bridgeAt(x, y)) return "b";
  if (Math.min(moatDistance(x, y), canalDistance(x, y), pondDistance(x, y)) < 0) return "w";
  if (shoreDistance(x, y, lowTide) > 0) return "w";
  if (mountainDistance(x, y) < -0.09) return "c";
  if (streetDistance(x, y) < 0) return "r";
  if (x > shoreX(y) - 4.6 || y < 4.1) return "s";
  return "g";
}

function rgba(r, g, b, a = 255) { return [r, g, b, a]; }

function brick(x, y, palette, scale = 1, relief = 1) {
  const rowHeight = 7.4 * scale;
  const rowCoord = (y + (noise(x, y, 10) - 0.5) * 1.7) / rowHeight;
  const row = Math.floor(rowCoord);
  const rowY = (rowCoord - row) * rowHeight;
  const offset = hash(row, 13) * 38;
  const course = (x + offset + (noise(x + 70, y, 11) - 0.5) * 5) / (19 * scale);
  const column = Math.floor(course);
  // Some neighbours share a block. The remaining joints retain staggered widths.
  const longBlock = hash(column, row + 67) > 0.80;
  const joint = Math.min(rowY, longBlock ? 9 : (course - column) * 19 * scale);
  const grain = (hash(x, y) - 0.5) * 27 + (noise(x + 8, y - 26, 3) - 0.5) * 35;
  const scars = (noise(x - 47, y + 11, 9) - 0.5) * 27;
  const colour = (hash(column * 9, row * 11) - 0.5) * 36;
  const edge = joint < 0.8 ? -35 : joint < 1.65 ? 16 : 0;
  const iron = smooth((noise(x + 25, y - 91, 17) - 0.46) * 2.8);
  const stone = shade([palette[0] + iron * 5, palette[1] + iron * 1.5, palette[2] - iron * 4],
    (colour + grain + scars) * relief + edge);
  const moss = smooth((noise(x + 89, y + 210, 23) - 0.55) * 3.6) * 0.32;
  return blend(stone, [89, 96, 57], moss);
}

function bridgeColor(px, py, x, y, bridge, underneath) {
  const longY = bridge.hy > bridge.hx;
  const side = (longY ? x - bridge.x : y - bridge.y) / (longY ? bridge.hx : bridge.hy);
  const progress = longY ? (y - bridge.south) / (bridge.north - bridge.south) : (x - bridge.west) / (bridge.east - bridge.west);
  const towardEnd = Math.abs(progress * 2 - 1);
  const shoulder = Math.abs(side);
  const cross = longY ? px : py;
  const length = longY ? py : px;
  if (bridge.timber) {
    const planks = (length % 8.5) < 1.2 ? -29 : 0;
    const wood = shade(shoulder > 0.85 ? [114, 88, 54] : [143, 112, 69], planks + (hash(px, py) - 0.5) * 16);
    return blend(underneath, wood, smooth((1.02 - shoulder) * 29));
  }
  if (shoulder > 1.06) return shade(underneath, -12 * smooth((1.16 - shoulder) * 10));

  const rails = smooth((0.985 - towardEnd) * 9);
  if (shoulder > 0.73 && rails > 0) {
    const onCap = shoulder < 0.89 && shoulder > 0.80;
    const pier = (length + 49) % 25 < 5;
    const facing = side < 0 ? [95, 87, 87] : [126, 118, 115];
    const blocks = brick(length + 41, cross + 23, onCap || pier ? [150, 139, 134] : facing, 0.96, 0.64);
    return blend(underneath, blocks, rails * smooth((1.07 - shoulder) * 37));
  }

  const crossFall = 12 * side;
  const rise = Math.cos(towardEnd * Math.PI * 0.5) * 12;
  let deck = brick(cross + 49, length + 38, shade([136, 124, 122], crossFall + rise), 1.3, 0.66);
  if (rails < 0.92 && length % 7 < 1.0) deck = shade(deck, -12);
  return blend(underneath, deck, 0.98 * smooth((1.02 - shoulder) * 22) * smooth((1.025 - towardEnd) * 17));
}

function fortFoundation(x, y) {
  if (x < fort.west - 3 || x > fort.east + 3 || y < fort.south - 3 || y > fort.north + 3) return 0;
  const front = Math.min(Math.abs(y - fort.south + 0.36), Math.abs(y - fort.north + 0.36));
  const side = Math.min(Math.abs(x - fort.west - 0.15), Math.abs(x - fort.east - 0.15));
  const base = Math.min(
    Math.max(front, fort.west - x, x - fort.east),
    Math.max(side, fort.south - y, y - fort.north),
  );
  let corner = 0;
  if (front < 2.8 && side < 2.8) corner = 0.8 * smooth((2.35 - Math.hypot(side, front * 1.38)) / 0.8);
  let gateway = 0;
  for (const gate of gates) {
    const dx = (x - gate.x - 0.13) / (gate.axis === "north" ? 3.2 : 2.35);
    const dy = (y - gate.y + 0.55) / (gate.axis === "north" ? 1.10 : 1.43);
    gateway = Math.max(gateway, 0.75 * smooth((1.06 - Math.hypot(dx, dy)) * 2.3));
  }
  return Math.max(smooth((1.12 - base) * 1.72) * 0.68, corner, gateway);
}

function gatePassageLight(x, y) {
  let shadeAmount = 0;
  for (const gate of gates) {
    const northSouth = gate.axis === "north";
    const depth = Math.abs(northSouth ? y - gate.y : x - gate.x);
    const offset = Math.abs(northSouth ? x - gate.x : y - gate.y);
    if (depth < 1.1 && offset < 0.63) {
      const jambShadow = smooth((0.63 - offset) * 6) * smooth((1.10 - depth) * 1.85);
      shadeAmount = Math.max(shadeAmount, jambShadow * 0.81);
    }
  }
  return shadeAmount;
}

function terrainColor(px, py, lowTide) {
  const x = (px + 0.5) / 32 + 0.5;
  const y = (height - py - 0.5) / 32 + 0.5;
  const grain = (hash(px, py) - 0.5) * 11;
  const large = noise(px, py, 82);
  const patches = noise(px + 57, py + 121, 23);
  const river = Math.min(moatDistance(x, y), canalDistance(x, y), pondDistance(x, y) * 2);
  const sea = shoreDistance(x, y, lowTide);
  const highTide = shoreDistance(x, y, false);
  const edgeNoise = noise(px + 9, py + 69, 9);
  const bank = river + (patches - 0.5) * 0.12 + (edgeNoise - 0.5) * 0.073;
  const surf = sea + (patches - 0.5) * 0.16;
  const landNoise = (large - 0.5) * 22 + (patches - 0.5) * 12 + grain * 0.65;
  const meadow = smooth(large * 0.92 + (patches - 0.5) * 0.55);
  let rgb = blend([63, 75, 67], [109, 116, 90], meadow);
  rgb = shade(rgb, landNoise * 0.40 + (edgeNoise - 0.5) * 12);
  const sprig = hash(Math.floor(px / 4), Math.floor(py / 3));
  if (sprig > 0.72 && px % 4 > 1 && (px + py) % 5 < 3) rgb = shade(rgb, 5 + sprig * 6);
  if (sprig < 0.21 && (px + py * 2) % 7 > 3) rgb = shade(rgb, -8);

  const ridge = mountainDistance(x, y);
  if (ridge < 0.11) {
    const rockBand = Math.abs(Math.sin(px / 9 + py / 31 + patches * 2));
    const strata = (noise(px, py, 12) - 0.5) * 30 + (rockBand - 0.5) * 16 + grain;
    const stone = blend([61, 72, 71], [125, 118, 110], Math.max(0.1, large));
    const moss = smooth((noise(px + 274, py + 51, 30) - 0.24) * 2.7) * 0.63;
    rgb = blend(rgb, blend(shade(stone, strata), shade([66, 86, 68], strata * 0.65), moss), smooth((0.11 - ridge) * 8));
  }
  if (x < 9 && y > 14 && y < 38) {
    for (const field of fields) {
      const center = (y - field.y) * 0.32;
      const edge = Math.max(Math.abs(x - field.x + center) - field.hx, Math.abs(y - field.y) - field.hy)
        + (patches - 0.5) * 0.1;
      if (edge < 0.05) {
        const rows = (py + 15 + Math.sin(px * 0.04) * 2) % 7.2;
        const grass = shade([96, 104, 73], landNoise + (rows < 2 ? -15 : 5));
        const fieldColor = edge > -0.15 ? shade([115, 104, 75], grain) : grass;
        rgb = blend(rgb, fieldColor, smooth((0.05 - edge) * 10));
      }
    }
  }

  if ((highTide > -5.3 && x > 55) || y < 4.2) {
    const sand = shade(blend([150, 135, 111], [174, 154, 123], large), (patches - 0.5) * 13 + grain);
    const wetSand = shade([133, 130, 111], grain + (patches - 0.5) * 22);
    const beach = blend(sand, wetSand, smooth((highTide + 0.75) / 3.3));
    if (y < 3.8 || x > shoreX(y) - 4.9) {
      rgb = blend(rgb, beach, Math.max(smooth((x - shoreX(y) + 5.3) / 2.25), smooth((3.95 - y) / 0.92)));
    }
    if (lowTide && highTide > 1.3 && surf < -0.48) {
      const channels = noise(px + py * 0.31, py * 1.17, 51);
      const damp = smooth((channels - 0.68) * 5.5) * smooth((-surf - 0.48) / 1.7);
      rgb = blend(rgb, shade([91, 130, 125], grain), damp * 0.53);
    }
  }

  const road = streetDistance(x, y) + (patches - 0.5) * 0.20 + (edgeNoise - 0.5) * 0.11;
  if (road < 0.19 && bank > -0.05 && surf < 0.02) {
    const castle = x > fort.west && x < fort.east && y > fort.south && y < fort.north;
    const earth = shade([122, 110, 96], (patches - 0.5) * 24 + (edgeNoise - 0.5) * 9 + grain);
    const paving = brick(px, py, [142, 130, 120], 1.64, 0.68);
    const shoulder = smooth((0.19 - road) * 4.4);
    const cobbles = smooth((-road + 0.12) * 2.5) * (0.59 + patches * 0.29);
    rgb = blend(rgb, castle ? blend(earth, paving, cobbles) : earth, shoulder * 0.95);
  }
  if (x > 19 && x < 38 && y > 17 && y < 45 && bank > 0.08) {
    for (const court of courts) {
      const boundary = Math.max(Math.abs(x - court.x) - court.hx, Math.abs(y - court.y) - court.hy);
      if (boundary < 0.12) {
        const paving = brick(px, py, boundary > -0.13 ? [148, 134, 127] : [135, 121, 113], 1.55, 0.72);
        rgb = blend(rgb, paving, smooth((0.13 - boundary + (edgeNoise - 0.5) * 0.10) * 6.1) * 0.89);
      }
    }
  }

  if (x > 51.65 && x < 54.5) {
    for (const center of saltBasins) {
      const inset = Math.max(Math.abs(x - 53) - 1.33, Math.abs(y - center) - 1.18);
      if (inset < 0.1) {
        const rim = inset > -0.19;
        const bed = rim
          ? brick(px, py, [134, 119, 105], 1.13, 0.7)
          : shade(blend([82, 106, 104], [126, 139, 129], large),
            grain * 0.6 + Math.sin(px * 0.15 + py * 0.11) * 2 - 16 * smooth((inset + 0.38) * 6));
        rgb = blend(rgb, bed, smooth((0.11 - inset) * 12.0));
      }
    }
  }

  if (bank < 0.09) {
    const depth = smooth((-bank + 0.05) / 1.75);
    const eddy = noise(px * 0.53 + py * 0.12, py * 1.37, 16);
    const flow = Math.sin(px * 0.07 + py * 0.13 + eddy * 5) * 3.3;
    const shoal = (patches - 0.5) * 13 + flow + grain * 0.36;
    const water = shade(blend([76, 111, 117], [36, 63, 82], depth), shoal - 11 * smooth((0.12 + bank) * 12));
    const stone = brick(px, py, [123, 111, 108], 0.96, 0.64);
    const bankEdge = smooth((0.09 - bank) * 9.3);
    rgb = blend(rgb, blend(stone, water, smooth((-bank + 0.025) * 10.5)), bankEdge);
  }
  if (river > 0.04 && river < 0.23 && moatDistance(x, y) < 0.29) {
    const edge = smooth((0.23 - river) * 11) * smooth((river - 0.04) * 25);
    const dressedStone = brick(px, py, [134, 122, 114], 0.9, 0.63);
    rgb = blend(rgb, dressedStone, edge * (0.46 + edgeNoise * 0.55));
  }

  if (surf > -0.3 && (x > 55 || y < 4)) {
    const depth = smooth((surf + 0.08) / 9);
    const current = noise(px + py * 0.24, py * 1.64, 31);
    const ripple = Math.sin(px * 0.18 - py * 0.12 + current * 5) * 2.8;
    let seaColor = shade(blend([70, 110, 120], [38, 64, 94], depth), (current - 0.5) * 16 + ripple + grain * 0.4);
    const foam = Math.max(0, 1 - Math.abs(surf - 0.01 - (patches - 0.5) * 0.19) / 0.11);
    const undertow = Math.max(0, 1 - Math.abs(surf - 0.20 - (current - 0.5) * 0.19) / 0.09);
    seaColor = blend(seaColor, [164, 188, 180], foam * (0.21 + edgeNoise * 0.43) + undertow * 0.18);
    rgb = blend(rgb, seaColor, smooth((surf + 0.22) / 0.29));
  }
  const footing = fortFoundation(x, y);
  if (footing > 0) rgb = blend(rgb, shade(rgb, -32), footing);
  const bridge = visibleBridges.find(crossing => x >= crossing.west && x <= crossing.east
    && y >= crossing.south && y <= crossing.north);
  if (bridge) rgb = bridgeColor(px, py, x, y, bridge, rgb);
  const tunnel = gatePassageLight(x, y);
  if (tunnel > 0) rgb = blend(rgb, [42, 38, 41], tunnel);
  return rgba(...rgb);
}

const crcTable = Array.from({length: 256}, (_, value) => {
  for (let bit = 0; bit < 8; bit++) value = value & 1 ? (value >>> 1) ^ 0xedb88320 : value >>> 1;
  return value >>> 0;
});
function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]);
  let crc = 0xffffffff;
  for (const byte of body) crc = (crc >>> 8) ^ crcTable[(crc ^ byte) & 0xff];
  const out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length);
  body.copy(out, 4);
  out.writeUInt32BE((crc ^ 0xffffffff) >>> 0, out.length - 4);
  return out;
}

function savePng(file, w, h, colorAt) {
  const stride = w * 4 + 1;
  const data = Buffer.alloc(h * stride);
  for (let row = 0; row < h; row++) {
    let offset = row * stride + 1;
    for (let x = 0; x < w; x++) {
      const color = colorAt(x, row);
      for (let n = 0; n < 4; n++) data[offset++] = Math.max(0, Math.min(255, Math.round(color[n])));
    }
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(w);
  header.writeUInt32BE(h, 4);
  header[8] = 8;
  header[9] = 6;
  fs.writeFileSync(path.join(artDir, file), Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header), chunk("IDAT", zlib.deflateSync(data)), chunk("IEND", Buffer.alloc(0)),
  ]));
}

function makeWaterTmx(file, rows) {
  const tileStrings = [];
  for (let frame = 0; frame < 8; frame++) {
    const gids = [];
    for (let gy = 0; gy < rows.length; gy++) {
      for (let gx = 0; gx < rows[gy].length; gx++) {
        const select = hash(gx + 11, gy + 29);
        const visible = rows[gy][gx] === "w" && select < (gx > 62 ? 0.31 : 0.16);
        if (visible) {
          const phase = Math.floor(hash(gx + 100, gy) * 8);
          const variant = Math.floor(hash(gx, gy + 71) * 36);
          gids.push(1 + variant + ((phase + frame) % 8) * 36);
        } else gids.push(0);
      }
    }
    tileStrings.push('<layer id="' + (frame + 1) + '" name="Surface_' + frame + '" width="80" height="65"><data encoding="csv">' +
      gids.join(",") + "</data></layer>");
  }
  fs.writeFileSync(path.join(artDir, file),
    '<map version="1.10" orientation="orthogonal" renderorder="right-down" width="80" height="65" tilewidth="32" tileheight="32">\n' +
    '<tileset firstgid="1" name="surface" tilewidth="32" tileheight="32" tilecount="288" columns="36"><image source="../exterior/open_water_glints.png" width="1152" height="256"/></tileset>\n' +
    tileStrings.join("\n") + "\n</map>\n");
}

function mapRows(lowTide) {
  return Array.from({length: tiles.height}, (_, i) => {
    const y = tiles.height - i;
    return Array.from({length: tiles.width}, (_, x) => classify(x + 1, y, lowTide)).join("");
  });
}

const walls = buildFortArt({ fort, gates, canals, worldPixel, brick, hash, savePng });
const normal = mapRows(false);
const ebb = mapRows(true);
makeWaterTmx("normal_water.tmx", normal);
makeWaterTmx("ebb_water.tmx", ebb);
savePng("contact_shadow.png", 64, 32, (x, y) => {
  const radius = Math.hypot((x - 31.5) / 31.5, (y - 15.5) / 15.5);
  return rgba(28, 33, 24, 100 * smooth(1 - radius));
});
savePng("lane_lantern.png", 36, 46, (x, y) => {
  const halo = smooth(1 - Math.hypot((x - 21) / 15, (y - 17) / 16));
  if (x >= 8 && x <= 10 && y >= 7 && y <= 44) return rgba(x === 8 ? 98 : 65, x === 8 ? 72 : 52, 45);
  if ((y === 7 || y === 8) && x >= 9 && x <= 23) return rgba(104, 76, 51);
  if (x === 21 && y > 8 && y < 13) return rgba(78, 57, 42);
  if (x >= 17 && x <= 25 && y >= 12 && y <= 23) {
    if (y === 12 || y === 23 || x === 17 || x === 25) return rgba(113, 68, 45);
    return rgba(x === 20 || x === 21 ? 249 : 221, y > 19 ? 146 : 182, y > 19 ? 72 : 104);
  }
  if (x === 21 && y > 23 && y < 27) return rgba(144, 79, 54);
  return rgba(248, 180, 95, 80 * halo);
});
savePng("normal_ground.png", width, height, (x, y) => terrainColor(x, y, false));
savePng("ebb_ground.png", width, height, (x, y) => terrainColor(x, y, true));
savePng("western_ground.png", -visualWest, height, (x, y) => terrainColor(x + visualWest, y, false));

const luaRows = rows => rows.map(row => '    "' + row + '",').join("\n");
const luaGates = gates.map(g => '    { x = ' + g.x + ', y = ' + g.y + ', axis = "' + g.axis + '", name = "' + g.name + '" },').join("\n");
const luaWalls = walls.map(wall => '    { "' + wall.file + '", ' + wall.left + ', ' + wall.bottom + ', ' + wall.sortY + (wall.fadeBox ? ', { ' + wall.fadeBox.join(', ') + ' }' : '') + ' },').join("\n");
const luaFort = Object.entries(fort).map(([key, value]) => key + " = " + value).join(", ");
fs.writeFileSync(path.join(root, "data/east_coast_map.lua"),
  '-- Generated by tools/build_east_coast.cjs. North is at the top of each grid.\nreturn {\n' +
  '  visualWest = ' + visualWest + ',\n  fort = { ' + luaFort + ' },\n  gates = {\n' + luaGates + '\n  },\n' +
  '  walls = {\n' + luaWalls + '\n  },\n' +
  '  normal = {\n' + luaRows(normal) + '\n  },\n  ebb = {\n' + luaRows(ebb) + '\n  },\n}\n');
