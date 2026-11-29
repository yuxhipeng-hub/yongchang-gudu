"use strict";

// All stonework uses one orthographic projection and one depth buffer. The PNG
// pieces are cut from the visible surfaces only after the whole fort is drawn.
module.exports = function buildFortArt({ fort, gates, canals, worldPixel, brick, hash, savePng }) {
  const west = worldPixel(fort.west);
  const east = worldPixel(fort.east);
  const south = worldPixel(fort.south);
  const north = worldPixel(fort.north);
  const left = west - 112;
  const top = north + 200;
  const width = east - west + 244;
  const height = north - south + 310;
  const depth = new Float32Array(width * height).fill(-Infinity);
  const owner = new Uint8Array(width * height);
  const pixels = new Uint8Array(width * height * 4);
  const lateralPassages = gates.filter(gate => gate.axis === "east").map(gate => ({
    x: worldPixel(gate.x) - left,
    y: top - worldPixel(gate.y),
  }));
  const pieces = [null];
  const keepByte = n => Math.min(255, Math.max(0, Math.round(n)));
  const tone = (rgb, light) => rgb.map(channel => channel + light);

  function piece(name, sortY, fadeBox) {
    pieces.push({ name, sortY, fadeBox });
    return pieces.length - 1;
  }

  function project(p) {
    return [p[0] + p[2] * 0.17 - left, top - p[1] - p[2] * 0.85];
  }

  function triangle(a, b, c, id, surface) {
    const [ax, ay] = project(a);
    const [bx, by] = project(b);
    const [cx, cy] = project(c);
    const determinant = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy);
    if (Math.abs(determinant) < 0.00001) return;
    const x1 = Math.max(0, Math.floor(Math.min(ax, bx, cx)));
    const x2 = Math.min(width - 1, Math.ceil(Math.max(ax, bx, cx)));
    const y1 = Math.max(0, Math.floor(Math.min(ay, by, cy)));
    const y2 = Math.min(height - 1, Math.ceil(Math.max(ay, by, cy)));
    const passage = lateralPassages.find(opening =>
      opening.x + 26 >= x1 && opening.x - 26 <= x2 &&
      opening.y + 12 >= y1 && opening.y - 12 <= y2);
    for (let y = y1; y <= y2; y++) {
      for (let x = x1; x <= x2; x++) {
        const dx = x + 0.5 - cx;
        const dy = y + 0.5 - cy;
        const i = ((by - cy) * dx + (cx - bx) * dy) / determinant;
        const j = ((cy - ay) * dx + (ax - cx) * dy) / determinant;
        const k = 1 - i - j;
        if (i < -0.00001 || j < -0.00001 || k < -0.00001) continue;
        const dest = y * width + x;
        const z = a[2] * i + b[2] * j + c[2] * k;
        if (z + 0.015 < depth[dest]) continue;
        // An overhead cut through the near jamb keeps the lateral tunnel
        // readable while the upper masonry and guardroom stay in place.
        if (passage && z < 39 && Math.abs(x + 0.5 - passage.x) < 26 &&
          Math.abs(y + 0.5 - passage.y) < 12) continue;
        const rgb = surface(a[0] * i + b[0] * j + c[0] * k, a[1] * i + b[1] * j + c[1] * k, z);
        depth[dest] = z;
        owner[dest] = id;
        pixels.set([keepByte(rgb[0]), keepByte(rgb[1]), keepByte(rgb[2]), 255], dest * 4);
      }
    }
  }

  function quad(a, b, c, d, id, surface) {
    triangle(a, b, c, id, surface);
    triangle(a, c, d, id, surface);
  }

  // Each cuboid publishes the two sun-facing camera planes and its top.
  function volume(box, id, material) {
    const { x1, x2, y1, y2, z1, z2 } = box;
    if (x2 <= x1 || y2 <= y1 || z2 <= z1) return;
    const a = [x1, y1, z1], b = [x2, y1, z1], d = [x1, y2, z1];
    const aa = [x1, y1, z2], bb = [x2, y1, z2], cc = [x2, y2, z2], dd = [x1, y2, z2];
    quad(a, b, bb, aa, id, (x, y, z) => material(x, y, z, "south"));
    quad(d, a, aa, dd, id, (x, y, z) => material(x, y, z, "west"));
    quad(aa, bb, cc, dd, id, (x, y, z) => material(x, y, z, "top"));
  }

  function planar(along1, along2, cross1, cross2, z1, z2, axis) {
    return axis === "x"
      ? { x1: along1, x2: along2, y1: cross1, y2: cross2, z1, z2 }
      : { x1: cross1, x2: cross2, y1: along1, y2: along2, z1, z2 };
  }

  const wallMaterial = (x, y, z, face) => {
    const palette = face === "top" ? [139, 133, 128] : face === "south" ? [143, 132, 126] : [114, 109, 108];
    const masonry = brick(face === "west" ? Math.floor(y) : Math.floor(x), face === "top" ? y : 140 - z, palette, 0.99, 0.67);
    const baseShade = face === "top" ? 0 : Math.max(0, 10 - z) * 0.9;
    return tone(masonry, -baseShade);
  };
  const coping = (x, y, z, face) => tone(wallMaterial(x, y, z, face), face === "top" ? 16 : 8);
  const wood = (x, y, z, face) => {
    const row = face === "west" ? y : x;
    const grain = hash(Math.floor(row), Math.floor(z * 0.45)) * 11;
    return tone(face === "west" ? [78, 61, 53] : [105, 76, 61], grain - 6);
  };

  function rampart(start, end, cross, axis, id, openings = []) {
    const spans = [...openings].sort((a, b) => a.center - b.center);
    let cursor = start;
    const walkway = (lo, hi, base) => {
      volume(planar(lo, hi, cross - 21, cross + 21, base, 38, axis), id, wallMaterial);
    };
    for (const opening of spans) {
      const { center, half, rise } = opening;
      walkway(cursor, center - half, 0);
      // Tessellate the spring of the arch with the same stone courses as the wall.
      const segments = 28;
      for (let i = 0; i < segments; i++) {
        const lo = center - half + i * 2 * half / segments;
        const hi = center - half + (i + 1) * 2 * half / segments;
        const u = ((lo + hi) * 0.5 - center) / half;
        walkway(lo, hi, rise * Math.sqrt(1 - u * u));
      }
      cursor = center + half;
    }
    walkway(cursor, end, 0);

    // The top walk and both parapets remain continuous above the gate openings.
    volume(planar(start, end, cross - 22, cross + 22, 36, 41, axis), id, coping);
    for (const offset of [-19, 19]) {
      volume(planar(start, end, cross + offset - 3, cross + offset + 3, 40, 45, axis), id, wallMaterial);
      for (let p = Math.ceil(start / 18) * 18; p + 9 < end; p += 18) {
        volume(planar(p, p + 10, cross + offset - 4, cross + offset + 4, 44, 50, axis), id, coping);
      }
    }
  }

  function roof(cx, cy, halfLength, halfDepth, z, axis, id) {
    const alongCount = 16;
    const acrossCount = 10;
    const point = (u, v) => {
      const edge = Math.abs(v);
      const end = Math.abs(u);
      const hipped = Math.max(0, (end - 0.70) / 0.30);
      const clearance = 21 * (1 - edge ** 0.86) * (1 - 0.68 * hipped)
        + hipped * hipped * 5 * edge ** 3;
      const a = u * halfLength * (0.78 + 0.22 * edge);
      const b = v * halfDepth;
      return axis === "x" ? [cx + a, cy + b, z + clearance] : [cx + b, cy + a, z + clearance];
    };
    const tile = (x, y, h) => {
      const along = (axis === "x" ? x - cx : y - cy);
      const across = (axis === "x" ? y - cy : x - cx);
      const u = along + (across < 0 ? 0 : 1.3);
      const stripe = ((u % 5.8) + 5.8) % 5.8;
      const joint = ((Math.abs(across) + h * 0.47) % 7.8);
      const northLight = across < 0 ? 7 : -13;
      const rib = stripe < 0.9 ? -19 : stripe < 2.1 ? 17 : stripe < 3.2 ? 6 : -4;
      const grit = (hash(Math.floor(x), Math.floor(y + h)) - 0.5) * 11;
      const fascia = Math.abs(across) > halfDepth - 2.2 ? 16 : 0;
      return tone([69, 68, 78], northLight + rib + grit + fascia - (joint < 0.8 ? 10 : 0));
    };
    for (let i = 0; i < alongCount; i++) {
      for (let j = 0; j < acrossCount; j++) {
        const u = i * 2 / alongCount - 1;
        const v = j * 2 / acrossCount - 1;
        const du = 2 / alongCount;
        const dv = 2 / acrossCount;
        quad(point(u,v), point(u+du,v), point(u+du,v+dv), point(u,v+dv), id, tile);
      }
    }
    for (let i = 0; i < alongCount; i++) {
      const a = point(i * 2 / alongCount - 1, 0);
      const b = point((i + 1) * 2 / alongCount - 1, 0);
      const lo = axis === "x" ? a[0] : a[1];
      const hi = axis === "x" ? b[0] : b[1];
      const center = axis === "x" ? cy : cx;
      volume(planar(lo, hi, center - 1.6, center + 1.6, Math.min(a[2], b[2]), Math.max(a[2], b[2]) + 2.5, axis),
        id, (x, y, h, face) => face === "top" ? [120, 114, 119] : [66, 63, 71]);
    }
  }

  function guardroom(cx, cy, halfX, halfY, floor, roofAxis, id) {
    const window = (x,y,z,face) => {
      if (face === "top") return [97, 76, 63];
      const u = face === "west" ? y - cy : x - cx;
      const r = z - floor;
      const bay = ((u + 140) % 19);
      if (r >= 7 && r <= 19 && bay >= 5 && bay < 16) {
        const bar = bay < 6.2 || bay > 14.4 || Math.floor(bay) % 4 === 0 || Math.floor(r) % 6 === 0;
        const reveal = face === "south" ? [100, 75, 57] : [81, 63, 51];
        return bar ? [73, 51, 45] : tone(reveal, (bay - 5) * 2.5);
      }
      if (r < 5) return [85, 74, 68];
      return wood(x, y, z, face);
    };
    volume({x1:cx-halfX-2,x2:cx+halfX+2,y1:cy-halfY-2,y2:cy+halfY+2,z1:floor-3,z2:floor+3}, id, coping);
    volume({x1:cx-halfX,x2:cx+halfX,y1:cy-halfY,y2:cy+halfY,z1:floor,z2:floor+26}, id, window);
    const post = (x,y,z,face) => tone(wood(x,y,z,face), face === "south" ? 22 : 9);
    for (const dx of [-halfX, -halfX/3, halfX/3, halfX]) {
      volume({x1:cx+dx-1.8,x2:cx+dx+1.8,y1:cy-halfY-1.8,y2:cy-halfY+2,z1:floor+1,z2:floor+25}, id, post);
      volume({x1:cx+dx-3.2,x2:cx+dx+3.2,y1:cy-halfY-4.5,y2:cy-halfY+2,z1:floor+21,z2:floor+27}, id, post);
    }
    for (const dy of [-halfY, 0, halfY]) {
      volume({x1:cx-halfX-1.8,x2:cx-halfX+2,y1:cy+dy-1.8,y2:cy+dy+1.8,z1:floor+1,z2:floor+25}, id, post);
    }
    volume({x1:cx-halfX-3,x2:cx+halfX+3,y1:cy-halfY-3,y2:cy+halfY+3,z1:floor+23,z2:floor+27}, id, post);
    roof(cx,cy,(roofAxis === "x" ? halfX : halfY)+11,(roofAxis === "x" ? halfY : halfX)+7,floor+26,roofAxis,id);
  }

  function gatehouse(record) {
    const axis = record.axis === "north" ? "x" : "y";
    const x = worldPixel(record.x);
    const y = worldPixel(record.y);
    const id = piece("fort_gate_" + record.x + "_" + record.y, y - 13, [x - 28, y - 20, x + 26, y + 38, 0.30]);
    const inverse = axis === "x" ? x : y;
    const cross = axis === "x" ? y : x;
    const span = axis === "x" ? 69 : 48;
    const portalHalf = 16;
    rampart(inverse - span, inverse + span, cross, axis, id, [{center: inverse, half: portalHalf, rise: 30}]);
    for (const direction of [-1, 1]) {
      const lo = direction < 0 ? inverse - span + 7 : inverse + portalHalf;
      const hi = direction < 0 ? inverse - portalHalf : inverse + span - 7;
      volume(planar(lo, hi, cross - 24, cross + 24, 0, 35, axis), id, wallMaterial);
      volume(planar(lo, hi, cross - 24.6, cross + 24.6, 34, 39, axis), id, coping);
    }
    // The arch ring is an integral front course, just proud of the jambs.
    for (let i = 0; i < 32; i++) {
      const t1 = i * Math.PI / 32;
      const t2 = (i + 1) * Math.PI / 32;
      const p = (r, t) => {
        const d = inverse + r * Math.cos(t);
        const h = r * 1.76 * Math.sin(t) + 0.45;
        return axis === "x" ? [d,cross-24.9,h] : [cross-24.9,d,h];
      };
      quad(p(16,t1),p(19.6,t1),p(19.6,t2),p(16,t2),id,
        (px,py,z) => tone(coping(px,py,z,axis === "x" ? "south" : "west"), i % 4 === 0 ? -6 : 4));
    }
    guardroom(x, y, axis === "x" ? 45 : 25, axis === "x" ? 18 : 34, 48, axis, id);
    if (x === east) {
      for (const side of [-1, 1]) {
        const flank = y + side * 27;
        volume({x1:x+17,x2:x+52,y1:flank-5,y2:flank+5,z1:0,z2:17},id,wallMaterial);
        volume({x1:x+16,x2:x+53,y1:flank-6,y2:flank+6,z1:16,z2:20},id,coping);
        volume({x1:x+46,x2:x+54,y1:flank-7,y2:flank+7,z1:17,z2:24},id,coping);
      }
    }
    return { position: inverse, span };
  }

  const sections = [
    { x: west, y: south, axis: "x", end: east, gate: gates[0], hasCanals: true, name: "south" },
    { x: west, y: north, axis: "x", end: east, gate: gates[1], hasCanals: true, name: "north" },
    { x: west, y: south, axis: "y", end: north, gate: gates[2], name: "west" },
    { x: east, y: south, axis: "y", end: north, gate: gates[3], name: "east" },
  ];
  for (const section of sections) {
    const axis = section.axis;
    const start = axis === "x" ? section.x : section.y;
    const cross = axis === "x" ? section.y : section.x;
    const gate = gatehouse(section.gate);
    const cuts = section.hasCanals ? canals.map(x => ({center: worldPixel(x), half: 27, rise: 25})) : [];
    const leftCuts = cuts.filter(cut => cut.center < gate.position);
    const rightCuts = cuts.filter(cut => cut.center > gate.position);
    const sorting = axis === "x" ? cross - 17 : north + 32;
    const id = piece("fort_curtain_" + section.name, sorting);
    rampart(start, gate.position - gate.span + 2, cross, axis, id, leftCuts);
    rampart(gate.position + gate.span - 2, section.end, cross, axis, id, rightCuts);
  }

  for (const x of [west, east]) {
    for (const y of [south, north]) {
      const id = piece("fort_bastion_" + x + "_" + y, y - 30);
      volume({x1:x-33,x2:x+33,y1:y-30,y2:y+30,z1:0,z2:41},id,wallMaterial);
      volume({x1:x-34,x2:x+34,y1:y-31,y2:y+31,z1:40,z2:45},id,coping);
      for (const sign of [-1, 1]) {
        const edgeX = x + sign * 30;
        const edgeY = y + sign * 27;
        volume({x1:x-33,x2:x+33,y1:edgeY-2.5,y2:edgeY+2.5,z1:44,z2:49},id,wallMaterial);
        volume({x1:edgeX-2.5,x2:edgeX+2.5,y1:y-27,y2:y+27,z1:44,z2:49},id,wallMaterial);
        for (const n of [-26,-9,9,26]) {
          volume({x1:x+n-4,x2:x+n+4,y1:edgeY-3,y2:edgeY+3,z1:48,z2:54},id,coping);
        }
        for (const n of [-20,-5,12]) {
          volume({x1:edgeX-3,x2:edgeX+3,y1:y+n-3,y2:y+n+3,z1:48,z2:54},id,coping);
        }
      }
      guardroom(x,y,22,17,50,"x",id);
    }
  }

  for (let pos = 0; pos < owner.length; pos++) {
    const bounds = pieces[owner[pos]];
    if (!bounds) continue;
    const x = pos % width;
    const y = Math.floor(pos / width);
    bounds.left = Math.min(bounds.left ?? x, x);
    bounds.right = Math.max(bounds.right ?? x, x);
    bounds.top = Math.min(bounds.top ?? y, y);
    bounds.bottom = Math.max(bounds.bottom ?? y, y);
  }
  return pieces.slice(1).map((part, index) => {
    const w = part.right - part.left + 1;
    const h = part.bottom - part.top + 1;
    const file = part.name + ".png";
    savePng(file, w, h, (x, y) => {
      const pos = (y + part.top) * width + x + part.left;
      return owner[pos] === index + 1 ? pixels.subarray(pos * 4, pos * 4 + 4) : [0,0,0,0];
    });
    return {file, left: left + part.left, bottom: top - part.bottom - 1, sortY: part.sortY, fadeBox: part.fadeBox};
  });
};
