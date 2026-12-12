// Bouwt het UI-plaatje v3 (assets/ui/ui_atlas3.png) en de bijbehorende maten (src/client/HudAtlas.luau)
// uit dezelfde tekeningen als de mockup (kit.js). Draai: node tools/ui_v3/build_atlas.js
// Nodig: Node + Playwright (Chromium). Font: Lilita One (SIL OFL, zie fonts/OFL.txt).
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const K = require('./kit.js');
const N = require('./kit_anime.js'); // anime-thema (zelfde maten als kit.js)
const NA = N.A;

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas3.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'HudAtlas.luau');
const FONT = path.join(__dirname, 'fonts', 'LilitaOne-Regular.ttf');
const SHEET = 1024;

// name, w, h, svg, slice (left, top, right, bottom marge in px) of null
const P = K.PAL;
const pieces = [
  // [naam, breedte, hoogte, svg, 9-slice-marges (links, boven, rechts, onder) of null]
  ['tray', 120, 120, N.tray(120, 120), [30, 18, 4, 4]],
  ['well', 64, 64, N.well(64, 64), [16, 14, 16, 14]],
  ['cardFrame', 64, 80, N.cardFrame(64, 80), [16, 16, 16, 16]],
  ['cardVignette', 96, 120, K.cardVignette(96, 120), null],
  ['cardHalo', 112, 112, K.cardHalo(112, 112), [36, 36, 36, 36]],
  ['drop', 128, 148, N.auraFlame(128, 148), null],
  ['dropGrey', 128, 148, N.auraFlame(128, 148, K.PAL_GREY), null],
  ['shieldBlue', 64, 76, K.shield2(64, 76, P.blue, K.INK_BLUE), null],
  ['shieldRed', 64, 76, K.shield2(64, 76, P.red, K.INK_RED), null],
  ['barTrackBlue', 24, 18, K.barTrack2(24, 18, K.INK_BLUE), [7, 7, 7, 7]],
  ['barTrackRed', 24, 18, K.barTrack2(24, 18, K.INK_RED), [7, 7, 7, 7]],
  ['barBlue', 24, 14, K.barFill2(24, 14, '#5cb8e5', '#0987c7', '#05507a'), [5, 6, 5, 6]],
  ['barRed', 24, 14, K.barFill2(24, 14, '#e85987', '#bc0743', '#700724'), [5, 6, 5, 6]],
  ['timerBox', 64, 64, N.timerBox(64, 64), [24, 2, 2, 24]],
  ['auraTrack', 48, 50, N.auraTrack(48, 50), [14, 14, 14, 14]],
  ['auraFill', 32, 42, N.auraFill(32, 42), [10, 18, 10, 6]],
  ['crownOn', 56, 48, K.crown(56, 48, true), null],
  ['crownOff', 56, 48, K.crown(56, 48, false), null],
  ['buttonGreen', 120, 80, K.button(120, 80, P.green), [30, 30, 30, 34]],
  ['buttonGold', 120, 80, K.button(120, 80, P.gold), [30, 30, 30, 34]],
];

const GLYPHS = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz:+-!?.,\'()/%#&éëèïöüáàçñ';
const G = 56; // fontgrootte van de letters in het plaatje
const SW = Math.round(G * 0.22); // svg-randdikte (de helft valt buiten de letter: ~11% zichtbaar)
const SH = Math.round(G * 0.06); // harde schaduw recht naar beneden

function pack(items) {
  // eenvoudige plank-pakker, 4 px tussenruimte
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
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: SHEET, height: SHEET } });
  const fontCss = `@font-face{font-family:Lilita;src:url(file://${FONT})}`;

  // 1. Cijfers meten.
  const os = require('os');
  const tmp = path.join(os.tmpdir(), 'ui_atlas3_build.html');
  // Via een bestand laden (niet setContent), anders mag de pagina het lokale font niet lezen.
  const show = async (content) => {
    fs.writeFileSync(tmp, content);
    await page.goto('file://' + tmp);
    await page.evaluate(() => document.fonts.ready);
    const ok = await page.evaluate(() => document.fonts.check('64px Lilita'));
    if (!ok) throw new Error('Font Lilita One niet geladen');
  };
  await show(`<html><head><style>${fontCss}</style></head><body>
    <svg id="s" width="1000" height="200"><text id="t" x="0" y="100" font-family="Lilita" font-size="${G}">0</text></svg></body></html>`);
  const metrics = await page.evaluate((chars) => {
    const t = document.getElementById('t');
    const out = {};
    for (const c of chars) {
      t.textContent = c;
      const bb = t.getBBox();
      out[c] = { adv: t.getComputedTextLength(), top: bb.y, bottom: bb.y + bb.height };
    }
    let lo = 1e9, hi = -1e9;
    for (const c of chars) { lo = Math.min(lo, out[c].top); hi = Math.max(hi, out[c].bottom); }
    t.textContent = 'a a';
    const withSpace = t.getComputedTextLength();
    t.textContent = 'aa';
    const space = withSpace - t.getComputedTextLength();
    return { glyphs: out, capTop: lo, capBottom: hi, space };
  }, GLYPHS);
  const baseline = 100;
  const top = Math.floor(metrics.capTop - SW / 2 - 2);
  const bottom = Math.ceil(metrics.capBottom + SW / 2 + SH + 2);
  const cellH = bottom - top;
  const glyphItems = [];
  for (const c of GLYPHS) {
    const m = metrics.glyphs[c];
    const w = Math.ceil(m.adv + SW + 4);
    glyphItems.push({ name: 'o' + c, c, w, h: cellH, adv: m.adv, layer: 'outline' });
    glyphItems.push({ name: 'f' + c, c, w, h: cellH, adv: m.adv, layer: 'fill' });
  }

  const items = pieces.map(([name, w, h, svg, slice]) => ({ name, w, h, svg, slice })).concat(glyphItems);
  const used = pack(items);

  // 2. Alles tekenen op een doorzichtige achtergrond.
  let html = '';
  for (const it of items) {
    if (it.svg) {
      html += `<div style="position:absolute;left:${it.x}px;top:${it.y}px;width:${it.w}px;height:${it.h}px">${it.svg}</div>`;
    } else {
      const ox = SW / 2 + 2, oy = baseline - top;
      const ch = { '<': '&lt;', '&': '&amp;', "'": '&#39;' }[it.c] || it.c;
      const body =
        it.layer === 'outline'
          ? `<text x="${ox}" y="${oy + SH}" font-family="Lilita" font-size="${G}" fill="#fff" stroke="#fff" stroke-width="${SW}" stroke-linejoin="round" paint-order="stroke">${ch}</text>
             <text x="${ox}" y="${oy}" font-family="Lilita" font-size="${G}" fill="#fff" stroke="#fff" stroke-width="${SW}" stroke-linejoin="round" paint-order="stroke">${ch}</text>`
          : `<defs><linearGradient id="gf${it.c.charCodeAt(0)}" x1="0" y1="0" x2="0" y2="1"><stop offset="0.5" stop-color="#ffffff"/><stop offset="1" stop-color="#ececec"/></linearGradient></defs>
             <text x="${ox}" y="${oy}" font-family="Lilita" font-size="${G}" fill="url(#gf${it.c.charCodeAt(0)})">${ch}</text>`;
      html += `<svg style="position:absolute;left:${it.x}px;top:${it.y}px" width="${it.w}" height="${it.h}">${body}</svg>`;
    }
  }
  await page.setViewportSize({ width: SHEET, height: used });
  await show(`<html><head><style>${fontCss} body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
  await page.waitForTimeout(200);
  await page.screenshot({ path: OUT_PNG, omitBackground: true, clip: { x: 0, y: 0, width: SHEET, height: used } });
  await browser.close();

  // 3. Maten wegschrijven als Luau-module.
  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas3.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\nexport type Glyph = { Outline: { number }, Fill: { number }, Advance: number }\n\nlocal HudAtlas = {}\n\n`;
  lua += `HudAtlas.Size = Vector2.new(${SHEET}, ${used})\n\n`;
  lua += `HudAtlas.Pieces = {\n`;
  for (const it of items.filter((i) => i.svg)) {
    lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  }
  lua += `} :: { [string]: Piece }\n\n`;
  lua += `-- Cijfers (Lilita One, ${G} px): eerst alle randen tekenen, dan alle vullingen erover.\n`;
  lua += `HudAtlas.GlyphHeight = ${cellH}\nHudAtlas.GlyphPad = ${(SW / 2 + 2).toFixed(1)} -- links in elk vakje, voor de rand\nHudAtlas.FontSize = ${G}\n`;
  lua += `HudAtlas.Space = ${metrics.space.toFixed(1)}\n-- Baseline: zoveel atlaspixels onder de bovenkant van een vakje.\nHudAtlas.Baseline = ${(baseline - top).toFixed(1)}\nHudAtlas.Glyphs = {\n`;
  for (const c of GLYPHS) {
    const o = items.find((i) => i.name === 'o' + c);
    const f = items.find((i) => i.name === 'f' + c);
    lua += `\t[${JSON.stringify(c)}] = { Outline = { ${o.x}, ${o.y}, ${o.w}, ${o.h} }, Fill = { ${f.x}, ${f.y}, ${f.w}, ${f.h} }, Advance = ${o.adv.toFixed(1)} },\n`;
  }
  lua += `} :: { [string]: Glyph }\n\nreturn HudAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
