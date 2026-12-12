// Bouwt het derde UI-plaatje (assets/ui/ui_atlas5.png) voor het instellingenmenu en het spelersprofiel,
// met de bijbehorende maten (src/client/MenuAtlas.luau). Letters komen uit ui_atlas3 (HudAtlas).
// Draai: node tools/ui_v3/build_atlas_menu.js   (eerst eventueel: python tools/ui_v3/render3d/icons.py gear note speaker bell medal)
// Nodig: Node + Playwright (Chromium).
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');
const M = require('./menu_kit.js');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas5.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'MenuAtlas.luau');
const SHEET = 1024;
const R3D = path.join(__dirname, 'render3d', 'out');

function png(name, max) {
  const buf = fs.readFileSync(path.join(R3D, name + '.png'));
  const w0 = buf.readUInt32BE(16), h0 = buf.readUInt32BE(20);
  const k = Math.min(max / w0, max / h0);
  const w = Math.round(w0 * k), h = Math.round(h0 * k);
  return [name, w, h, `<img src="data:image/png;base64,${buf.toString('base64')}" style="width:${w}px;height:${h}px;display:block">`, null];
}

const P = M.PAL_MENU;
// [naam, breedte, hoogte, svg/html, 9-slice-marges (links, boven, rechts, onder) of null]
const pieces = [
  png('gear', 140), png('note', 140), png('speaker', 140), png('bell', 140), png('medal', 140),
  ['popupFrame', 128, 128, M.popupFrame(128, 128), [46, 46, 46, 50]],
  ['popupHead', 96, 64, M.popupHead(96, 64), [32, 32, 32, 14]],
  ['inset', 96, 96, M.inset(96, 96), [34, 34, 34, 34]],
  ['panelRed', 96, 96, K.panel3(96, 96, M.PAL_MENU.red), [34, 36, 34, 34]],
  ['closeButton', 110, 110, M.closeButton(110, 110), null],
  ['knob', 88, 88, M.knob(88, 88, P.knob), null],
  ['toggleOn', 120, 76, M.toggleTrack(120, 76, P.toggleOn), [36, 30, 36, 30]],
  ['toggleOff', 120, 76, M.toggleTrack(120, 76, P.toggleOff), [36, 30, 36, 30]],
];

function pack(items) {
  const sorted = [...items].sort((a, b) => b.h - a.h);
  let x = 0, y = 0, rowH = 0;
  for (const it of sorted) {
    if (x + it.w > SHEET) { x = 0; y += rowH + 4; rowH = 0; }
    it.x = x; it.y = y; x += it.w + 4; rowH = Math.max(rowH, it.h);
  }
  return y + rowH;
}

(async () => {
  const items = pieces.map(([name, w, h, svg, slice]) => ({ name, w, h, svg, slice }));
  const used = pack(items);
  let html = '';
  for (const it of items) {
    html += `<div style="position:absolute;left:${it.x}px;top:${it.y}px;width:${it.w}px;height:${it.h}px;overflow:hidden">${it.svg}</div>`;
  }
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: SHEET, height: used } });
  const tmp = path.join(os.tmpdir(), 'ui_atlas5_build.html');
  fs.writeFileSync(tmp, `<html><head><style>body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
  await page.goto('file://' + tmp);
  await page.waitForTimeout(200);
  await page.screenshot({ path: OUT_PNG, omitBackground: true, clip: { x: 0, y: 0, width: SHEET, height: used } });
  await browser.close();

  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas_menu.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas5.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\n\nlocal MenuAtlas = {}\n\n`;
  lua += `MenuAtlas.Size = Vector2.new(${SHEET}, ${used})\n\nMenuAtlas.Pieces = {\n`;
  for (const it of items) {
    lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  }
  lua += `} :: { [string]: Piece }\n\nreturn MenuAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
