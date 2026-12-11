// 앱 아이콘(1024×1024)을 그린다: node tools/icon.mjs
// 홈 화면의 그림과 같은 모양 — 맞물린 두 조각과 가운데 조각, 그리고 대칭축.
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import path from "node:path";

const require = createRequire(import.meta.url);
const { chromium } = require("playwright");
const out = path.join(path.dirname(fileURLToPath(import.meta.url)), "../SymmetryPuzzle/Assets.xcassets/AppIcon.appiconset/AppIcon.png");

const S = 176, X = 1024 / 2 - 2 * S, Y = 1024 / 2 - 1.5 * S, BG = "#F4F2EC";
const parts = [
  ["#E65A45", [[0, 0], [1, 0], [0, 1], [0, 2], [1, 2]]],
  ["#3D78DE", [[2, 0], [3, 0], [3, 1], [3, 2], [2, 2]]],
  ["#F2B833", [[1, 1], [2, 1]]],
];
// 조각마다 칸을 한 덩어리로 칠하고, 가운데 조각 둘레에만 바탕색 틈을 낸다
const pieces = parts.map(([color, cells]) => {
  const d = cells.map(([x, y]) => `M${X + x * S} ${Y + y * S}h${S}v${S}h${-S}z`).join("");
  return `<path d="${d}" fill="${color}" stroke="${color}" stroke-width="1"/>`;
}).join("");
const gaps = `<g stroke="${BG}" stroke-width="12" fill="none">
  <path d="M${X + S} ${Y + S}h${2 * S}v${S}h${-2 * S}z"/>
</g>`;
const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024">
  <rect width="1024" height="1024" fill="${BG}"/>
  ${pieces}
  ${gaps}
  <line x1="512" y1="${Y - 104}" x2="512" y2="${Y + 3 * S + 104}" stroke="#1B1A17" stroke-width="12" stroke-linecap="round"/>
</svg>`;

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
await page.setContent(`<body style="margin:0">${svg}</body>`);
await page.screenshot({ path: out, omitBackground: false });
await browser.close();
console.log(out);
