// 대칭 퍼즐 문제 생성기.
//   node tools/generate.mjs            → SymmetryPuzzle/Engine/LevelData.swift 를 다시 쓴다
//   node tools/generate.mjs --show 5   → 챕터마다 앞에서 5문제를 글자로 그려 본다
//
// 만드는 법: 대칭인 모양을 먼저 만들고 → 이어진 조각 k개로 자르고 → 조각을 돌리고 흩어 놓는다.
// 그래서 모든 문제는 반드시 풀리고, 정답 배치도 함께 저장한다(힌트·테스트에 사용).
// 시드가 고정이라 같은 코드면 항상 같은 문제가 나온다.
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

// ───────────── 난수 ─────────────
function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const ri = (rng, n) => Math.floor(rng() * n);
const pick = (rng, arr) => arr[ri(rng, arr.length)];
const lerp = (a, b, t) => a + (b - a) * t;

// ───────────── 칸 집합 ─────────────
const K = (x, y) => (x + 64) * 256 + (y + 64);
const DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1]];

function normalize(cells) {
  let mx = Infinity, my = Infinity;
  for (const [x, y] of cells) { if (x < mx) mx = x; if (y < my) my = y; }
  return cells.map(([x, y]) => [x - mx, y - my]).sort((a, b) => a[1] - b[1] || a[0] - b[0]);
}
const keyOf = (cells) => cells.map(([x, y]) => K(x, y)).sort((a, b) => a - b).join(",");
const shapeKey = (cells) => keyOf(normalize(cells));

function bbox(cells) {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const [x, y] of cells) {
    if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
  }
  return { x0, y0, x1, y1, w: x1 - x0 + 1, h: y1 - y0 + 1 };
}

// 방향 0..7: 뒤집기(4 이상) 후 시계 방향 90°를 (o & 3)번
function orient(cells, o) {
  let out = cells.map(([x, y]) => (o >= 4 ? [-x, y] : [x, y]));
  for (let i = 0; i < (o & 3); i++) out = out.map(([x, y]) => [-y, x]);
  return normalize(out);
}
function orientations(cells, allowFlip) {
  const seen = new Set(), out = [];
  for (let o = 0; o < (allowFlip ? 8 : 4); o++) {
    const c = orient(cells, o), k = keyOf(c);
    if (!seen.has(k)) { seen.add(k); out.push(c); }
  }
  return out;
}

function isConnected(cells) {
  if (cells.length === 0) return false;
  const set = new Set(cells.map(([x, y]) => K(x, y)));
  const seen = new Set([K(cells[0][0], cells[0][1])]);
  const stack = [cells[0]];
  while (stack.length) {
    const [x, y] = stack.pop();
    for (const [dx, dy] of DIRS) {
      const k = K(x + dx, y + dy);
      if (set.has(k) && !seen.has(k)) { seen.add(k); stack.push([x + dx, y + dy]); }
    }
  }
  return seen.size === cells.length;
}

function mirrorSym(cells) {
  const b = bbox(cells);
  const set = new Set(cells.map(([x, y]) => K(x, y)));
  const all = (f) => cells.every(([x, y]) => { const [u, v] = f(x, y); return set.has(K(u, v)); });
  if (all((x, y) => [b.x0 + b.x1 - x, y])) return true;
  if (all((x, y) => [x, b.y0 + b.y1 - y])) return true;
  if (b.w === b.h) {
    if (all((x, y) => [b.x0 + (y - b.y0), b.y0 + (x - b.x0)])) return true;
    if (all((x, y) => [b.x1 - (y - b.y0), b.y1 - (x - b.x0)])) return true;
  }
  return false;
}
function pointSym(cells) {
  const b = bbox(cells);
  const set = new Set(cells.map(([x, y]) => K(x, y)));
  return cells.every(([x, y]) => set.has(K(b.x0 + b.x1 - x, b.y0 + b.y1 - y)));
}
const meets = (cells, goal) => (goal === "m" ? mirrorSym(cells) : pointSym(cells));

function hasHole(cells) {
  const b = bbox(cells);
  const set = new Set(cells.map(([x, y]) => K(x, y)));
  const seen = new Set([K(b.x0 - 1, b.y0 - 1)]);
  const stack = [[b.x0 - 1, b.y0 - 1]];
  let n = 1;
  while (stack.length) {
    const [x, y] = stack.pop();
    for (const [dx, dy] of DIRS) {
      const u = x + dx, v = y + dy;
      if (u < b.x0 - 1 || u > b.x1 + 1 || v < b.y0 - 1 || v > b.y1 + 1) continue;
      const k = K(u, v);
      if (set.has(k) || seen.has(k)) continue;
      seen.add(k); n++; stack.push([u, v]);
    }
  }
  return n + cells.length !== (b.w + 2) * (b.h + 2);
}

// ───────────── 대칭 모양 만들기 ─────────────
// type: V0(축이 칸 가운데) V1(축이 칸 사이) D(대각선) P0/P1/P2(점대칭: 중심이 칸/변/꼭짓점)
function genSym(rng, n, type, maxDim) {
  let map, start;
  switch (type) {
    case "V0": map = (x, y) => [-x, y]; start = [[0, 0]]; break;
    case "V1": map = (x, y) => [1 - x, y]; start = [[0, 0], [1, 0]]; break;
    case "D": map = (x, y) => [y, x]; start = [[0, 0]]; break;
    case "P0": map = (x, y) => [-x, -y]; start = [[0, 0]]; break;
    case "P1": map = (x, y) => [1 - x, -y]; start = [[0, 0], [1, 0]]; break;
    case "P2": map = (x, y) => [1 - x, 1 - y]; start = [[0, 0], [1, 0], [0, 1], [1, 1]]; break;
    default: throw new Error(type);
  }
  if (start.length > n) return null;
  const cells = start.map((c) => c.slice());
  const set = new Set(cells.map(([x, y]) => K(x, y)));
  let guard = 0;
  while (cells.length < n && guard++ < 400) {
    // 가장자리 후보 — 이웃이 적은 칸을 조금 더 골라 덩어리보다 가지가 뻗은 모양을 만든다
    const [bx, by] = pick(rng, cells);
    const [dx, dy] = pick(rng, DIRS);
    const c = [bx + dx, by + dy];
    if (set.has(K(c[0], c[1]))) continue;
    let nb = 0;
    for (const [ex, ey] of DIRS) if (set.has(K(c[0] + ex, c[1] + ey))) nb++;
    if (nb >= 2 && rng() < 0.55) continue;
    const m = map(c[0], c[1]);
    const same = m[0] === c[0] && m[1] === c[1];
    if (!same && cells.length + 2 > n + 1) continue;
    const trial = same ? [...cells, c] : [...cells, c, m];
    const b = bbox(trial);
    if (b.w > maxDim || b.h > maxDim) continue;
    cells.push(c); set.add(K(c[0], c[1]));
    if (!same) { cells.push(m); set.add(K(m[0], m[1])); }
  }
  if (cells.length < n) return null;
  if (hasHole(cells)) return null;
  return normalize(cells);
}

// ───────────── 조각으로 자르기 ─────────────
function partition(rng, cells, k, minS, maxS) {
  for (let attempt = 0; attempt < 60; attempt++) {
    const owner = new Map();
    const pieces = [];
    const pool = cells.slice();
    for (let i = 0; i < k; i++) {
      const j = ri(rng, pool.length);
      const c = pool.splice(j, 1)[0];
      owner.set(K(c[0], c[1]), i);
      pieces.push([c]);
    }
    const all = new Set(cells.map(([x, y]) => K(x, y)));
    let left = cells.length - k, stuck = 0;
    while (left > 0 && stuck < 500) {
      // 작은 조각부터 키운다
      const order = pieces.map((p, i) => i).sort((a, b) => pieces[a].length - pieces[b].length + (rng() - 0.5) * 1.5);
      let grew = false;
      for (const i of order) {
        if (pieces[i].length >= maxS) continue;
        const opts = [];
        for (const [x, y] of pieces[i]) for (const [dx, dy] of DIRS) {
          const k2 = K(x + dx, y + dy);
          if (all.has(k2) && !owner.has(k2)) opts.push([x + dx, y + dy]);
        }
        if (!opts.length) continue;
        const c = pick(rng, opts);
        owner.set(K(c[0], c[1]), i); pieces[i].push(c); left--; grew = true;
        break;
      }
      if (!grew) stuck = 999; else stuck++;
    }
    if (left > 0) continue;
    if (pieces.some((p) => p.length < minS || p.length > maxS)) continue;
    return pieces;
  }
  return null;
}

// 축이 칸 사이에 있는 모양(V1)을 축에서 반으로 가른다 — 가장 쉬운 문제
function halves(cells) {
  const b = bbox(cells);
  const mid = (b.x0 + b.x1) / 2;
  return [cells.filter(([x]) => x < mid), cells.filter(([x]) => x > mid)];
}

// ───────────── 풀이 수 세기 (난이도 추정) ─────────────
// 첫 조각을 고정하고 나머지를 붙여 가며, 이어진 배치 수와 그중 대칭인 배치 수를 센다.
function countSolutions(pieces, goal, allowFlip) {
  if (pieces.length > 3) return null;
  const ors = pieces.map((p) => orientations(p, allowFlip));
  const base = normalize(pieces[0]);
  let total = 0, good = 0;
  const finalSeen = new Set();

  function attach(union, unionSet, pi, cb) {
    const seen = new Set();
    for (const shape of ors[pi]) {
      const offs = new Set();
      for (const [ax, ay] of union) for (const [bx, by] of shape) for (const [dx, dy] of DIRS) {
        offs.add(K(ax + dx - bx, ay + dy - by));
      }
      for (const off of offs) {
        const ox = Math.floor(off / 256) - 64, oy = (off % 256) - 64;
        let ok = true;
        const placed = [];
        for (const [bx, by] of shape) {
          const k = K(bx + ox, by + oy);
          if (unionSet.has(k)) { ok = false; break; }
          placed.push([bx + ox, by + oy]);
        }
        if (!ok) continue;
        const key = keyOf(placed);
        if (seen.has(key)) continue;
        seen.add(key);
        cb(placed);
      }
    }
  }

  const baseSet = new Set(base.map(([x, y]) => K(x, y)));
  const finish = (cells) => {
    const key = keyOf(cells);
    if (finalSeen.has(key)) return;
    finalSeen.add(key);
    total++;
    if (meets(cells, goal)) good++;
  };
  if (pieces.length === 2) {
    attach(base, baseSet, 1, (p) => finish([...base, ...p]));
  } else {
    for (const [first, second] of [[1, 2], [2, 1]]) {
      attach(base, baseSet, first, (p1) => {
        const u = [...base, ...p1];
        const us = new Set(u.map(([x, y]) => K(x, y)));
        attach(u, us, second, (p2) => finish([...u, ...p2]));
      });
    }
  }
  return { total, good };
}

// ───────────── 판에 놓기 ─────────────
function placeAll(rng, shapes, W, H, halo, tries = 300) {
  const occ = new Set(), blocked = new Set();
  const out = new Array(shapes.length);
  const order = shapes.map((_, i) => i).sort((a, b) => shapes[b].length - shapes[a].length);
  for (const i of order) {
    const b = bbox(shapes[i]);
    if (b.w > W || b.h > H) return null;
    let done = false;
    for (let t = 0; t < tries && !done; t++) {
      const ox = ri(rng, W - b.w + 1), oy = ri(rng, H - b.h + 1);
      const placed = shapes[i].map(([x, y]) => [x + ox, y + oy]);
      if (placed.some(([x, y]) => occ.has(K(x, y)) || blocked.has(K(x, y)))) continue;
      for (const [x, y] of placed) {
        occ.add(K(x, y));
        if (halo === 8) { for (let dx = -1; dx <= 1; dx++) for (let dy = -1; dy <= 1; dy++) blocked.add(K(x + dx, y + dy)); }
        else if (halo === 4) { for (const [dx, dy] of DIRS) blocked.add(K(x + dx, y + dy)); }
      }
      out[i] = placed; done = true;
    }
    if (!done) return null;
  }
  return out;
}

const BOARDS = [[6, 7], [6, 8], [7, 8], [7, 9], [8, 9], [8, 10], [8, 11], [9, 11], [9, 12], [10, 12], [10, 13]];

// ───────────── 챕터 설계 ─────────────
// t: 챕터 안에서의 진행도 0..1
// 각 색: { k: 조각 수, n: 칸 수, goal: m(거울 대칭) | p(점대칭), types: 모양 종류 }
const M_ORTHO = ["V0", "V1"], M_ALL = ["V0", "V1", "D", "D"], P_ALL = ["P0", "P1", "P2"];
const CHAPTERS = [
  // 1 첫걸음 — 한 색, 두 조각. 처음엔 반으로 가른 모양을 옮기기만, 뒤로 갈수록 돌려야 한다
  (t, rng) => ({
    flip: false, scramble: t >= 0.3, minPiece: 2,
    colors: [{
      k: 2, goal: "m", types: M_ORTHO, halves: t < 0.2,
      n: t < 0.01 ? 4 : t < 0.2 ? pick(rng, [6, 6, 8, 8, 10]) : Math.round(lerp(5, 10, t)) + ri(rng, 2),
    }],
  }),
  // 2 두 가지 색
  (t, rng) => ({
    flip: false, scramble: true, minPiece: 2,
    colors: [0, 1].map(() => ({ k: 2, n: Math.round(lerp(5, 9, t)) + ri(rng, 2), goal: "m", types: M_ORTHO })),
  }),
  // 3 세 조각
  (t, rng) => ({
    flip: false, scramble: true, minPiece: 2,
    colors: [{ k: 3, n: Math.round(lerp(7, 12, t)), goal: "m", types: M_ORTHO }],
  }),
  // 4 대각선 대칭
  (t, rng) => ({
    flip: false, scramble: true, minPiece: 2,
    colors: (t < 0.45 ? [0] : [0, 1]).map((i) => ({
      k: 2, n: Math.round(lerp(6, 10, t)) + ri(rng, 2), goal: "m", types: i === 0 ? ["D"] : M_ALL,
    })),
  }),
  // 5 뒤집기
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 3, needFlip: true,
    colors: (t < 0.5 ? [0] : [0, 1]).map(() => ({ k: 2, n: Math.round(lerp(7, 10, t)) + ri(rng, 2), goal: "m", types: M_ALL })),
  }),
  // 6 세 가지 색
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: [0, 1, 2].map(() => ({ k: 2, n: Math.round(lerp(6, 9, t)) + ri(rng, 2), goal: "m", types: M_ALL })),
  }),
  // 7 점대칭
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: (t < 0.45 ? [0] : [0, 1]).map(() => ({ k: 2, n: Math.round(lerp(6, 10, t)) + ri(rng, 2), goal: "p", types: P_ALL })),
  }),
  // 8 섞인 조건 — 색마다 거울 대칭/점대칭이 다르다
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: (t < 0.5 ? [0, 1] : [0, 1, 2]).map((i) => {
      const goal = i === 0 ? "m" : i === 1 ? "p" : pick(rng, ["m", "p"]);
      return { k: i === 0 && t > 0.3 ? 3 : 2, n: Math.round(lerp(7, 10, t)) + ri(rng, 2), goal, types: goal === "m" ? M_ALL : P_ALL };
    }),
  }),
  // 9 네 조각
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: (t < 0.5 ? [0] : [0, 1]).map((i) => {
      const goal = t > 0.7 && i === 1 ? "p" : "m";
      return { k: i === 0 ? 4 : 2, n: i === 0 ? Math.round(lerp(10, 14, t)) : 7 + ri(rng, 3), goal, types: goal === "m" ? M_ALL : P_ALL };
    }),
  }),
  // 10 네 가지 색
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: [0, 1, 2, 3].map((i) => {
      const goal = i >= 2 && rng() < lerp(0.2, 0.8, t) ? "p" : "m";
      return { k: 2, n: Math.round(lerp(6, 9, t)) + ri(rng, 2), goal, types: goal === "m" ? M_ALL : P_ALL };
    }),
  }),
  // 11 고수 — 세 색, 세 조각씩
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: [0, 1, 2].map((i) => {
      const goal = rng() < 0.4 ? "p" : "m";
      return { k: i < 1 + Math.round(t * 2) ? 3 : 2, n: Math.round(lerp(8, 11, t)) + ri(rng, 2), goal, types: goal === "m" ? M_ALL : P_ALL };
    }),
  }),
  // 12 마스터 — 네 색, 2~4조각
  (t, rng) => ({
    flip: true, scramble: true, minPiece: 2,
    colors: [0, 1, 2, 3].map((i) => {
      const goal = rng() < 0.45 ? "p" : "m";
      const k = i === 0 ? (t > 0.5 ? 4 : 3) : i === 1 ? 3 : i === 2 && t > 0.6 ? 3 : 2;
      return { k, n: (k === 4 ? 12 : k === 3 ? 9 : 7) + ri(rng, 3), goal, types: goal === "m" ? M_ALL : P_ALL };
    }),
  }),
];
const PER_CHAPTER = 100;

// ───────────── 한 색 만들기 ─────────────
function makeColor(rng, spec, cfg) {
  for (let attempt = 0; attempt < 200; attempt++) {
    const type = pick(rng, spec.halves ? ["V1"] : spec.types);
    const n = spec.halves && spec.n % 2 ? spec.n + 1 : spec.n;
    const maxDim = n <= 6 ? 4 : n <= 10 ? 5 : 6;
    const shape = genSym(rng, n, type, maxDim);
    if (!shape) continue;
    // 점대칭 문제는 거울 대칭이 아닌 모양만, 거울 대칭 문제는 그대로
    if (spec.goal === "p" && mirrorSym(shape)) continue;
    if (spec.goal === "p" && !pointSym(shape)) throw new Error("not point symmetric");
    if (spec.goal === "m" && !mirrorSym(shape)) throw new Error("not mirror symmetric");
    const avg = shape.length / spec.k;
    const pieces = spec.halves
      ? halves(shape)
      : partition(rng, shape, spec.k, Math.min(cfg.minPiece, Math.floor(avg)), Math.ceil(avg) + 2);
    if (!pieces || pieces.some((p) => !isConnected(p))) continue;
    // 전체를 아무 방향으로 돌려 둔다 (축이 가로/세로 어느 쪽이든 나오도록)
    const o = ri(rng, cfg.flip ? 8 : 4);
    const turned = orientGroup(pieces, o);
    const count = countSolutions(turned, spec.goal, cfg.flip);
    let bits;
    if (count) {
      if (count.good < 1) throw new Error("solver found no solution");
      bits = Math.log2(count.total / count.good);
      // 뒤쪽 챕터에서 아무렇게나 붙여도 되는 문제는 버린다
      if (cfg.minBits && bits < cfg.minBits) continue;
    } else {
      bits = 13 + shape.length * 0.25;
    }
    return { goal: spec.goal, pieces: turned, bits, key: turned.map(shapeKey).sort().join("/") };
  }
  return null;
}

// 여러 조각을 한 덩어리로 같이 돌린다
function orientGroup(pieces, o) {
  let ps = pieces.map((p) => p.map(([x, y]) => (o >= 4 ? [-x, y] : [x, y])));
  for (let i = 0; i < (o & 3); i++) ps = ps.map((p) => p.map(([x, y]) => [-y, x]));
  const b = bbox(ps.flat());
  return ps.map((p) => p.map(([x, y]) => [x - b.x0, y - b.y0]));
}

function colorSolved(piecesAbs, goal) {
  const cells = piecesAbs.flat();
  if (new Set(cells.map(([x, y]) => K(x, y))).size !== cells.length) return false;
  return isConnected(cells) && meets(cells, goal);
}

function makeLevel(rng, chapter, t, seen) {
  for (let attempt = 0; attempt < 400; attempt++) {
    const cfg = CHAPTERS[chapter](t, rng);
    cfg.minBits = chapter >= 1 ? Math.min(2.5, 1 + chapter * 0.2) : t > 0.5 ? 1 : 0;
    const colors = [];
    for (const spec of cfg.colors) {
      const c = makeColor(rng, spec, cfg);
      if (!c) break;
      colors.push(c);
    }
    if (colors.length !== cfg.colors.length) continue;
    const sig = colors.map((c) => c.goal + c.key).sort().join("|");
    if (seen.has(sig)) continue;
    // 같은 문제 안에서 두 색이 똑같은 조각 묶음이면 재미없다
    if (new Set(colors.map((c) => c.key)).size !== colors.length) continue;

    const cellCount = colors.reduce((s, c) => s + c.pieces.flat().length, 0);
    const pieceCount = colors.reduce((s, c) => s + c.pieces.length, 0);
    const need = cellCount * 2.3 + pieceCount * 5;
    const bi = BOARDS.findIndex(([w, h]) => w * h >= need);
    for (const [W, H] of BOARDS.slice(bi < 0 ? BOARDS.length - 1 : bi, (bi < 0 ? BOARDS.length - 1 : bi) + 3)) {
      // 정답 배치: 색마다 완성된 모양을 서로 떨어뜨려 놓는다
      const solved = placeAll(rng, colors.map((c) => c.pieces.flat()), W, H, 4) || placeAll(rng, colors.map((c) => c.pieces.flat()), W, H, 0);
      if (!solved) continue;
      const solution = colors.map((c, ci) => {
        const b0 = bbox(c.pieces.flat()), b1 = bbox(solved[ci]);
        return c.pieces.map((p) => p.map(([x, y]) => [x - b0.x0 + b1.x0, y - b0.y0 + b1.y0]));
      });
      // 시작 배치: 조각을 돌리고(뒤집고) 서로 닿지 않게 흩어 놓는다
      const scrambled = colors.flatMap((c) => c.pieces.map((p) => (cfg.scramble ? orient(p, ri(rng, cfg.flip ? 8 : 4)) : normalize(p))));
      const placed = placeAll(rng, scrambled, W, H, 8) || placeAll(rng, scrambled, W, H, 8);
      if (!placed) continue;
      let idx = 0;
      const start = colors.map((c) => c.pieces.map(() => placed[idx++]));
      if (colors.some((c, ci) => colorSolved(start[ci], c.goal))) continue;
      // 뒤집기 챕터: 뒤집지 않고는 풀 수 없는 색이 하나는 있어야 한다
      if (cfg.needFlip && !colors.some((c, ci) => countSolutions(start[ci], c.goal, false).good === 0)) continue;
      if (!colors.every((c, ci) => colorSolved(solution[ci], c.goal))) throw new Error("bad solution");
      seen.add(sig);
      const score = colors.reduce((s, c) => s + c.bits, 0) + (colors.length - 1) * 1.5 + cellCount * 0.08;
      return { W, H, flip: cfg.flip, colors: colors.map((c, ci) => ({ goal: c.goal, start: start[ci], solution: solution[ci] })), score };
    }
  }
  throw new Error(`could not build level in chapter ${chapter + 1} at t=${t}`);
}

// ───────────── 저장 형식 ─────────────
// "W,H,F|색|색…"  색 = 목표글자 + 조각/조각…  조각 = 시작칸들=정답칸들  칸 = 36진수 두 글자(x,y)
const cellStr = (cells) => cells.slice().sort((a, b) => a[1] - b[1] || a[0] - b[0]).map(([x, y]) => x.toString(36) + y.toString(36)).join("");
function encode(lv) {
  const cols = lv.colors.map((c) => c.goal + c.start.map((s, i) => `${cellStr(s)}=${cellStr(c.solution[i])}`).join("/"));
  return `${lv.W},${lv.H},${lv.flip ? 1 : 0}|${cols.join("|")}`;
}

function draw(lv, which) {
  const g = Array.from({ length: lv.H }, () => Array(lv.W).fill("·"));
  lv.colors.forEach((c, ci) => c[which].forEach((p, pi) => p.forEach(([x, y]) => {
    g[y][x] = String.fromCharCode((ci % 2 ? 97 : 65) + ci * 4 + pi);
  })));
  return g.map((r) => r.join(" ")).join("\n");
}

// ───────────── 실행 ─────────────
const levels = [];
const seen = new Set();
for (let ch = 0; ch < CHAPTERS.length; ch++) {
  const rng = mulberry32(20261209 + ch * 7919);
  const chapter = [];
  for (let i = 0; i < PER_CHAPTER; i++) chapter.push({ i, lv: makeLevel(rng, ch, i / PER_CHAPTER, seen) });
  // 10문제씩 묶어 그 안에서 쉬운 것부터 — 큰 흐름(조각·색 수 증가)은 유지하면서 들쭉날쭉함을 줄인다
  for (let b = 0; b < PER_CHAPTER; b += 10) {
    const band = chapter.slice(b, b + 10).sort((x, y) => x.lv.score - y.lv.score);
    for (const e of band) levels.push(e.lv);
  }
  const s = chapter.map((e) => e.lv.score);
  console.error(`챕터 ${String(ch + 1).padStart(2)}: 난이도 점수 ${Math.min(...s).toFixed(1)} ~ ${Math.max(...s).toFixed(1)}, 평균 ${(s.reduce((a, b) => a + b) / s.length).toFixed(1)}`);
}

const showAt = process.argv.indexOf("--show");
if (showAt >= 0) {
  const n = Number(process.argv[showAt + 1] || 3);
  for (let ch = 0; ch < CHAPTERS.length; ch++) for (const i of [0, 50, 99].slice(0, n)) {
    const lv = levels[ch * PER_CHAPTER + i];
    console.log(`\n── ${ch * PER_CHAPTER + i + 1}번 (${lv.W}×${lv.H}, ${lv.colors.map((c) => c.goal).join("")}, 점수 ${lv.score.toFixed(1)})`);
    const a = draw(lv, "start").split("\n"), b = draw(lv, "solution").split("\n");
    console.log(a.map((r, y) => `${r}     ${b[y]}`).join("\n"));
  }
} else {
  const root = join(dirname(fileURLToPath(import.meta.url)), "..");
  const body = levels.map(encode).join("\n");
  const swift = `// tools/generate.mjs가 만든 파일 — 직접 고치지 말 것.
// 한 줄이 한 문제: "가로,세로,뒤집기허용|색|색…"
//   색 = 목표(m 거울 대칭, p 점대칭) + 조각/조각…   조각 = 시작 칸들=정답 칸들   칸 = 36진수 두 글자(x, y)

enum LevelData {
    static let perChapter = ${PER_CHAPTER}
    static let raw = """
${body}
"""
}
`;
  writeFileSync(join(root, "SymmetryPuzzle/Engine/LevelData.swift"), swift);
  console.error(`${levels.length}문제 → SymmetryPuzzle/Engine/LevelData.swift (${(swift.length / 1024).toFixed(0)} KB)`);
}
