// Bouwt het anime-extraplaatje (assets/ui/ui_atlas_anime.png) met de bijbehorende maten (src/client/AnimeAtlas.luau):
// kaartranden per zeldzaamheid, sakura-blaadjes en -bloesem, manga-snelheidslijnen en een golfjestegel (seigaiha).
// Draai: node tools/ui_v3/build_atlas_anime.js   (Node + Playwright met Chromium nodig)
// Na een nieuwe build: upload het plaatje in Studio en zet het Image-ID in `Hud.AnimeAtlas` (src/client/Hud.luau).
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const N = require('./kit_anime.js');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas_anime.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'AnimeAtlas.luau');
const SHEET = 1024;

// [naam, breedte, hoogte, svg, 9-slice-marges (links, boven, rechts, onder) of null]
const pieces = [
  ['speedLines', 512, 512, N.speedLines(512, 512), null],
  ['waveTile', 128, 128, N.waveTile(128, 128), null],
  ['cardFrameCommon', 64, 80, N.cardFrameRarity(64, 80, 'common'), [18, 18, 18, 18]],
  ['cardFrameRare', 64, 80, N.cardFrameRarity(64, 80, 'rare'), [18, 18, 18, 18]],
  ['cardFrameEpic', 64, 80, N.cardFrameRarity(64, 80, 'epic'), [20, 20, 20, 20]],
  ['cardFrameLegendary', 64, 80, N.cardFrameRarity(64, 80, 'legend'), [20, 20, 20, 20]],
  ['blossom', 72, 72, N.blossom(72, 72), null],
  ['petal', 40, 48, N.petal(40, 48), null],
  ['flame', 128, 148, N.auraFlame(128, 148), null],
];

function pack(items) {
  const sorted = [...items].sort((a, b) => b.h - a.h);
  let x = 0, y = 0, rowH = 0;
  for (const it of sorted) {
    if (x + it.w > SHEET) {
      x = 0;
      y += rowH + 4;
      rowH = 0;
    }
    it.x = x;
    it.y = y;
    x += it.w + 4;
    rowH = Math.max(rowH, it.h);
  }
  if (y + rowH > SHEET) throw new Error('Atlas te vol: ' + (y + rowH));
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
  const tmp = path.join(os.tmpdir(), 'ui_atlas_anime_build.html');
  fs.writeFileSync(tmp, `<html><head><style>body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
  await page.goto('file://' + tmp);
  await page.waitForTimeout(200);
  await page.screenshot({ path: OUT_PNG, omitBackground: true, clip: { x: 0, y: 0, width: SHEET, height: used } });
  await browser.close();

  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas_anime.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas_anime.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\n\nlocal AnimeAtlas = {}\n\n`;
  lua += `AnimeAtlas.Size = Vector2.new(${SHEET}, ${used})\n\nAnimeAtlas.Pieces = {\n`;
  for (const it of items) {
    lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  }
  lua += `} :: { [string]: Piece }\n\nreturn AnimeAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
