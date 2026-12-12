// Bouwt het emote-plaatje (assets/ui/ui_atlas_emotes.png) met de maten in src/client/EmoteAtlas.luau:
// 16 anime-gezichtjes (emote_kit.js), de emote-knop, de tekstballon, de mute-knoppen en de vlakken
// van het keuzepaneel. Met --preview maakt hij ook assets/ui/emotes-preview.png (alle emotes groot).
// Draai: node tools/ui_v3/build_atlas_emotes.js [--preview]   (Node + Playwright met Chromium nodig)
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');
const E = require('./emote_kit.js');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT_PNG = path.join(ROOT, 'assets', 'ui', 'ui_atlas_emotes.png');
const OUT_LUAU = path.join(ROOT, 'src', 'client', 'EmoteAtlas.luau');
const FONT = path.join(__dirname, 'fonts', 'LilitaOne-Regular.ttf');
const SHEET = 1024;
const FACE = 196; // emotes in de atlas (getekend op 240, verkleind)
const INK = K.INK;

function sized(svgText, w, h) {
  return svgText.replace(/width="\d+" height="\d+"/, `width="${w}" height="${h}"`);
}

// Emote-knop: blauwe chunky knop met een witte tekstballon met drie puntjes.
function emoteButton(w, h) {
  const s = K.slab(w, h, 24, K.PAL.blue, { lip: 9, outline: 6, glossA: 0.22 });
  const cx = w / 2, cy = h * 0.42;
  const bubble = `<path d="M${cx - 34},${cy - 24} H${cx + 34} Q${cx + 46},${cy - 24} ${cx + 46},${cy - 12} V${cy + 12} Q${cx + 46},${cy + 24} ${cx + 34},${cy + 24} H${cx - 6} L${cx - 22},${cy + 40} L${cx - 20},${cy + 24} H${cx - 34} Q${cx - 46},${cy + 24} ${cx - 46},${cy + 12} V${cy - 12} Q${cx - 46},${cy - 24} ${cx - 34},${cy - 24}Z" fill="#fff" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>`;
  const dots = [-20, 0, 20].map((d) => `<circle cx="${cx + d}" cy="${cy}" r="7" fill="#3f8cff" stroke="${INK}" stroke-width="3"/>`).join('');
  return K.svg(w, h, s.body + bubble + dots, s.defs);
}
// Tekstballon waar de emote in komt (staart onderaan in het midden).
function bubble(w, h) {
  const t = 34; // hoogte van de staart
  const bw = w - 12, bh = h - t - 12;
  const x = 6, y = 6, r = 46, cx = w / 2;
  const d = `M${x + r},${y} H${x + bw - r} Q${x + bw},${y} ${x + bw},${y + r} V${y + bh - r} Q${x + bw},${y + bh} ${x + bw - r},${y + bh} H${cx + 18} L${cx},${y + bh + t} L${cx - 18},${y + bh} H${x + r} Q${x},${y + bh} ${x},${y + bh - r} V${y + r} Q${x},${y} ${x + r},${y}Z`;
  const g = 'bubg';
  return K.svg(w, h, `<path d="${d}" transform="translate(0 6)" fill="#0e0c22" opacity="0.35"/>
  <path d="${d}" fill="url(#${g})" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>
  <ellipse cx="${x + bw * 0.32}" cy="${y + 20}" rx="${bw * 0.22}" ry="9" fill="#fff" opacity="0.9"/>`,
    `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="0.7" stop-color="#f1efff"/><stop offset="1" stop-color="#d9d4f5"/></linearGradient>`);
}
function speaker(w, h, muted) {
  const pal = muted ? K.PAL.red : K.PAL.green;
  const s = K.slab(w, h, 18, pal, { lip: 7, outline: 5, glossA: 0.2 });
  const cx = w * 0.42, cy = h * 0.44;
  let icon = `<path d="M${cx - 22},${cy - 10} H${cx - 10} L${cx + 6},${cy - 24} V${cy + 24} L${cx - 10},${cy + 10} H${cx - 22}Z" fill="#fff" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>`;
  if (muted) {
    icon += `<path d="M${cx + 14},${cy - 12} L${cx + 34},${cy + 12} M${cx + 34},${cy - 12} L${cx + 14},${cy + 12}" stroke="${INK}" stroke-width="12" stroke-linecap="round"/>
    <path d="M${cx + 14},${cy - 12} L${cx + 34},${cy + 12} M${cx + 34},${cy - 12} L${cx + 14},${cy + 12}" stroke="#fff" stroke-width="5" stroke-linecap="round"/>`;
  } else {
    icon += `<path d="M${cx + 14},${cy - 12} Q${cx + 24},${cy} ${cx + 14},${cy + 12} M${cx + 22},${cy - 22} Q${cx + 40},${cy} ${cx + 22},${cy + 22}" fill="none" stroke="${INK}" stroke-width="10" stroke-linecap="round"/>
    <path d="M${cx + 14},${cy - 12} Q${cx + 24},${cy} ${cx + 14},${cy + 12} M${cx + 22},${cy - 22} Q${cx + 40},${cy} ${cx + 22},${cy + 22}" fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round"/>`;
  }
  return K.svg(w, h, s.body + icon, s.defs);
}
const PANEL = { top: '#5b66d6', mid: '#3f47b8', bot: '#2c3290', lip: '#1a1d5c', rim: '#a9b1ff' };
const SLOT = { top: '#e9ecff', mid: '#c8cdf2', bot: '#9aa2d6', lip: '#5c6399', rim: '#ffffff' };

const pieces = [];
for (const [name, fn] of Object.entries(E.EMOTES)) {
  pieces.push(['emote_' + name, FACE, FACE, sized(fn(), FACE, FACE), null]);
}
pieces.push(['emoteButton', 128, 132, emoteButton(128, 132), null]);
pieces.push(['emoteBubble', 236, 240, bubble(236, 240), null]);
pieces.push(['muteOff', 96, 100, speaker(96, 100, false), null]);
pieces.push(['muteOn', 96, 100, speaker(96, 100, true), null]);
pieces.push(['emotePanel', 96, 96, K.panel3(96, 96, PANEL), [34, 34, 34, 40]]);
pieces.push(['emoteSlot', 72, 72, K.panel3(72, 72, SLOT, 16), [24, 24, 24, 30]]);

function pack(items) {
  let x = 0, y = 0, rowH = 0;
  for (const it of items) {
    if (x + it.w > SHEET) { x = 0; y += rowH + 4; rowH = 0; }
    it.x = x; it.y = y; x += it.w + 4; rowH = Math.max(rowH, it.h);
  }
  return y + rowH;
}

(async () => {
  const items = pieces.map(([name, w, h, svg, slice]) => ({ name, w, h, svg, slice }));
  const used = pack(items);
  if (used > SHEET) throw new Error('Atlas te hoog: ' + used);
  const fontCss = `@font-face{font-family:Lilita;src:url(file://${FONT})}`;
  const browser = await chromium.launch();
  async function shoot(html, width, height, out) {
    const page = await browser.newPage({ viewport: { width, height } });
    const tmp = path.join(os.tmpdir(), 'emote_atlas_build.html');
    fs.writeFileSync(tmp, `<html><head><style>${fontCss} body{margin:0;background:transparent}</style></head><body>${html}</body></html>`);
    await page.goto('file://' + tmp);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(200);
    await page.screenshot({ path: out, omitBackground: true, clip: { x: 0, y: 0, width, height } });
    await page.close();
  }
  let html = '';
  for (const it of items) html += `<div style="position:absolute;left:${it.x}px;top:${it.y}px;width:${it.w}px;height:${it.h}px;overflow:hidden">${it.svg}</div>`;
  await shoot(html, SHEET, used, OUT_PNG);

  if (process.argv.includes('--preview')) {
    // Voorbeeld: alle emotes in een ballon op een arena-kleurige achtergrond.
    const names = Object.keys(E.EMOTES);
    const cols = 4, cell = 270, rows = Math.ceil(names.length / cols);
    let p = `<div style="position:absolute;inset:0;background:linear-gradient(#6fbf5a,#4c9a3e)"></div>`;
    names.forEach((n, i) => {
      const x = (i % cols) * cell + 17, y = Math.floor(i / cols) * (cell + 34) + 10;
      p += `<div style="position:absolute;left:${x}px;top:${y}px">${sized(bubble(236, 240), 236, 240)}</div>`;
      p += `<div style="position:absolute;left:${x + 33}px;top:${y + 16}px">${sized(E.EMOTES[n](), 170, 170)}</div>`;
      p += `<div style="position:absolute;left:${x}px;top:${y + 244}px;width:236px;text-align:center;font:28px Lilita;color:#fff;-webkit-text-stroke:5px ${INK};paint-order:stroke">${n}</div>`;
    });
    await shoot(p, cols * cell, rows * (cell + 34), path.join(ROOT, 'assets', 'ui', 'emotes-preview.png'));
  }
  await browser.close();

  let lua = `--!strict\n-- GEGENEREERD door tools/ui_v3/build_atlas_emotes.js: niet met de hand aanpassen.\n-- Plek van elk onderdeel in assets/ui/ui_atlas_emotes.png (x, y, breedte, hoogte) en de 9-slice-marges.\n\n`;
  lua += `export type Piece = { Rect: { number }, Slice: { number }? }\n\nlocal EmoteAtlas = {}\n\nEmoteAtlas.Size = Vector2.new(${SHEET}, ${used})\n\nEmoteAtlas.Pieces = {\n`;
  for (const it of items) lua += `\t${it.name} = { Rect = { ${it.x}, ${it.y}, ${it.w}, ${it.h} }${it.slice ? `, Slice = { ${it.slice.join(', ')} }` : ''} },\n`;
  lua += `} :: { [string]: Piece }\n\nreturn EmoteAtlas\n`;
  fs.writeFileSync(OUT_LUAU, lua);
  console.log('ok', OUT_PNG, SHEET + 'x' + used, items.length, 'onderdelen');
})();
