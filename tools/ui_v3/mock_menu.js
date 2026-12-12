// Mockups (1080x1920) van het instellingenmenu en het spelersprofiel, gebouwd uit precies dezelfde
// onderdelen als ui_atlas4/ui_atlas5 (9-slice via CSS border-image, zoals Roblox ScaleType.Slice) en
// dezelfde letterstijl als Hud.text (Lilita One, rand 22% / schaduw 6% van de lettergrootte).
// Draai: node tools/ui_v3/mock_menu.js <uitvoermap>
const fs = require('fs');
const path = require('path');
const os = require('os');
const { chromium } = require('playwright');
const K = require('./kit.js');
const M = require('./menu_kit.js');

const OUT = process.argv[2] || path.join(os.tmpdir(), 'menu_mock');
fs.mkdirSync(OUT, { recursive: true });
const ROOT = path.resolve(__dirname, '..', '..');
const R3D = path.join(__dirname, 'render3d', 'out');
const FONT = path.join(__dirname, 'fonts', 'LilitaOne-Regular.ttf');
const P = K.PAL, P3 = K.PAL3, PM = M.PAL_MENU;

const b64 = (s) => 'data:image/svg+xml;base64,' + Buffer.from(s).toString('base64');
const SL = {
  panelBlue: [K.panel3(96, 96, P3.slot), 96, 96, [34, 36, 34, 34]],
  panelSteel: [K.panel3(96, 96, P3.slotSteel), 96, 96, [34, 36, 34, 34]],
  panelDark: [K.panel3(96, 96, P3.slotDark, 30), 96, 96, [40, 40, 40, 40]],
  panelGold: [K.panel3(96, 96, P3.slotGold), 96, 96, [34, 36, 34, 34]],
  panelRed: [K.panel3(96, 96, PM.red), 96, 96, [34, 36, 34, 34]],
  buttonBigGold: [K.bigButton3(160, 130, P.gold), 160, 130, [46, 54, 46, 50]],
  buttonBigBlue: [K.bigButton3(160, 130, P.blue), 160, 130, [46, 54, 46, 50]],
  barTrack: [K.barTrack2(48, 36, K.INK), 48, 36, [14, 14, 14, 14]],
  barGreen: [K.barFill2(48, 28, '#a8f07a', '#4fc23a', '#2a7a1f'), 48, 28, [10, 12, 10, 12]],
  barGold: [K.barFill2(48, 28, '#ffe680', '#ffb820', '#b86a08'), 48, 28, [10, 12, 10, 12]],
  pill: [K.pill3(96, 64), 96, 64, [31, 30, 31, 30]],
  popupFrame: [M.popupFrame(128, 128), 128, 128, [46, 46, 46, 50]],
  popupHead: [M.popupHead(96, 64), 96, 64, [32, 32, 32, 14]],
  inset: [M.inset(96, 96), 96, 96, [34, 34, 34, 34]],
  toggleOn: [M.toggleTrack(120, 76, PM.toggleOn), 120, 76, [36, 30, 36, 30]],
  toggleOff: [M.toggleTrack(120, 76, PM.toggleOff), 120, 76, [36, 30, 36, 30]],
};
const ICON = {
  closeButton: b64(M.closeButton(110, 110)),
  knob: b64(M.knob(88, 88, PM.knob)),
  plus: b64(K.plusButton(56, 58)),
};
function pngData(file) {
  return 'data:image/png;base64,' + fs.readFileSync(file).toString('base64');
}
for (const n of ['gear', 'note', 'speaker', 'bell', 'medal', 'trophy', 'crownBigOn', 'crownBigOff', 'shieldBig', 'nav_battle', 'nav_cards', 'coin', 'gem']) {
  ICON[n] = pngData(path.join(R3D, n + '.png'));
}

// Kaarten uit de goedgekeurde gevechtsmockup (alleen voor de mockup; in het spel tekent de code ze zelf).
const CARDS = [];
async function cropCards(page) {
  const src = pngData(path.join(ROOT, 'assets', 'ui', 'mockup-v2.png'));
  const boxes = [[453, 1560], [658, 1600], [863, 1600]];
  for (const [x, y] of boxes) {
    const data = await page.evaluate(async ([src, x, y]) => {
      const img = new Image(); img.src = src; await img.decode();
      const c = document.createElement('canvas'); c.width = 187; c.height = 270;
      c.getContext('2d').drawImage(img, x, y, 187, 270, 0, 0, 187, 270);
      return c.toDataURL();
    }, [src, x, y]);
    CARDS.push(data);
  }
}

// ---------- bouwstenen (zelfde betekenis als in Hud.luau) ----------
let html = '';
let z = 1;
function slice(name, x, y, w, h) {
  const [s, sw, sh, m] = SL[name];
  html += `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;box-sizing:border-box;z-index:${z++};
    border-style:solid;border-width:${m[1]}px ${m[2]}px ${m[3]}px ${m[0]}px;border-image:url(${b64(s)}) ${m[1]} ${m[2]} ${m[3]} ${m[0]} fill stretch"></div>`;
}
function img(name, x, y, w, h, extra = '') {
  html += `<img src="${ICON[name] || name}" style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;object-fit:contain;z-index:${z++};${extra}">`;
}
function rect(x, y, w, h, css) {
  html += `<div style="position:absolute;left:${x}px;top:${y}px;width:${w}px;height:${h}px;z-index:${z++};${css}"></div>`;
}
const WHITE = '#f2ece6', CREAM = '#e6d9b5', INK = '#1a0f1f', BLUE_INK = '#061a3a', RED_INK = '#2a0614';
function text(t, x, y, size, o = {}) {
  const align = o.align ?? 0;
  const anchor = align === 0 ? 'start' : align === 1 ? 'end' : 'middle';
  const sw = size * 0.22, sh = size * 0.06;
  const base = y + 0.82 * size;
  const color = o.color || WHITE, ink = o.ink || INK;
  const ls = (0.5 / 56) * size;
  const esc = t.replace(/&/g, '&amp;').replace(/</g, '&lt;');
  const common = `font-family="Lilita" font-size="${size}" letter-spacing="${ls}" text-anchor="${anchor}"`;
  html += `<svg style="position:absolute;left:0;top:0;overflow:visible;z-index:${z++}" width="1080" height="1920">
    <text x="${x}" y="${base + sh}" ${common} fill="${ink}" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round">${esc}</text>
    <text x="${x}" y="${base}" ${common} fill="${ink}" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round">${esc}</text>
    <text x="${x}" y="${base}" ${common} fill="${color}">${esc}</text></svg>`;
}
function dim(a = 0.62) {
  rect(0, 0, 1080, 1920, `background:rgba(6,10,40,${a})`);
}
function popup(y, h, title) {
  slice('popupFrame', 40, y, 1000, h);
  slice('popupHead', 50, y + 8, 980, 136);
  text(title, 540, y + 40, 68, { align: 0.5, ink: BLUE_INK });
  img('closeButton', 918, y - 26, 116, 116);
}
function card(i, x, y, w) {
  img(CARDS[i % CARDS.length], x, y, w, w * 270 / 187);
}

// ---------- schermen ----------
function homeWithGear() {
  html += `<img src="${pngData('/mnt/project-files/ui-v3/mockup-home-v3-1080x1920.png')}" style="position:absolute;left:0;top:0;width:1080px;height:1920px">`;
  slice('panelBlue', 950, 160, 112, 112);
  img('gear', 964, 168, 84, 90);
  // aanwijzers voor de mockup
  rect(942, 150, 128, 132, 'border:6px dashed #ffe14a;border-radius:24px;box-sizing:border-box');
  rect(6, 0, 380, 136, 'border:6px dashed #ffe14a;border-radius:24px;box-sizing:border-box');
  text('Instellingen', 1006, 292, 30, { align: 1, color: '#ffe14a' });
  text('Tik: profiel', 60, 140, 30, { color: '#ffe14a' });
}

function homeDimmed() {
  html += `<img src="${pngData('/mnt/project-files/ui-v3/mockup-home-v3-1080x1920.png')}" style="position:absolute;left:0;top:0;width:1080px;height:1920px">`;
  dim();
}

function settings() {
  homeDimmed();
  const Y = 280;
  popup(Y, 1340, 'Instellingen');
  text('Geluid', 96, Y + 176, 40, { color: CREAM });
  slice('inset', 76, Y + 230, 928, 600);
  const rows = [['note', 'Muziek', 0.8], ['speaker', 'Effecten', 0.65], ['bell', 'Knoppen', 0.5]];
  rows.forEach(([icon, label, v], i) => {
    const y0 = Y + 250 + i * 192;
    img(icon, 100, y0 + 22, 130, 130);
    text(label, 262, y0 + 30, 46);
    text(`${Math.round(v * 100)}%`, 968, y0 + 30, 46, { align: 1 });
    slice('barTrack', 262, y0 + 104, 706, 46);
    slice('barGreen', 266, y0 + 108, Math.round(698 * v), 38);
    img('knob', 266 + 698 * v - 46, y0 + 82, 92, 92);
    if (i < 2) rect(100, y0 + 186, 880, 4, 'background:#18256e;border-bottom:3px solid #4560c8;opacity:.8');
  });
  text('Overig', 96, Y + 866, 40, { color: CREAM });
  const toggles = [['Geluid uit', false], ['Scherm schudden', true]];
  toggles.forEach(([label, on], i) => {
    const y0 = Y + 920 + i * 140;
    slice('panelBlue', 76, y0, 928, 124);
    text(label, 120, y0 + 34, 46);
    slice(on ? 'toggleOn' : 'toggleOff', 790, y0 + 22, 170, 78);
    img('knob', on ? 884 : 784, y0 + 16, 82, 82);
    text(on ? 'AAN' : 'UIT', on ? 846 : 906, y0 + 40, 28, { align: 0.5, ink: on ? '#123d10' : '#1c2340' });
  });
  text('Speler-ID 12345678', 96, Y + 1220, 30, { color: CREAM });
  text('Versie 0.7', 984, Y + 1220, 30, { color: CREAM, align: 1 });
}

function profileTop(Y, tab) {
  homeDimmed();
  popup(Y, 1720, 'Profiel');
  slice('panelBlue', 76, Y + 170, 928, 250);
  img('shieldBig', 100, Y + 196, 160, 184);
  text('7', 180, Y + 246, 76, { align: 0.5, ink: BLUE_INK });
  text('Duszelf', 290, Y + 196, 62);
  text('Arena 1: Pasta Plaza', 290, Y + 274, 34, { color: CREAM });
  img('trophy', 286, Y + 322, 70, 66);
  text('312', 364, Y + 330, 50, { color: '#ffd75a', ink: '#3a1a04' });
  text('Record 1.240', 980, Y + 336, 34, { color: CREAM, align: 1 });
  const tabs = ['Statistieken', 'Gevechten'];
  tabs.forEach((t, i) => {
    const active = i === tab;
    slice(active ? 'buttonBigGold' : 'buttonBigBlue', 76 + i * 474, Y + 446, 454, 126);
    text(t, 76 + i * 474 + 227, Y + 476, 50, { align: 0.5, ink: active ? '#3a1a04' : BLUE_INK });
  });
}

function profileStats() {
  const Y = 110;
  profileTop(Y, 0);
  const stats = [
    ['nav_battle', '48', 'Overwinningen'], ['crownBigOn', '12', '3-kroon winsten'],
    ['crownBigOff', '30', 'Verliezen'], ['medal', '61%', 'Winstpercentage'],
    ['nav_cards', '81', 'Gevechten'], ['trophy', '1.240', 'Hoogste trofeeën'],
  ];
  stats.forEach(([icon, value, label], i) => {
    const x = 76 + (i % 2) * 474, y = Y + 600 + Math.floor(i / 2) * 176;
    slice('panelDark', x, y, 454, 160);
    img(icon, x + 18, y + 18, 120, 112);
    text(value, x + 156, y + 24, 58);
    text(label, x + 156, y + 96, 30, { color: CREAM });
  });
  const fy = Y + 1140;
  slice('panelBlue', 76, fy, 928, 250);
  card(0, 100, fy + 22, 150);
  text('Favoriete kaart', 284, fy + 34, 34, { color: CREAM });
  text('Polpo Pizzaiolo', 284, fy + 84, 54);
  text('64 keer gespeeld', 284, fy + 156, 34, { color: CREAM });
  const dy = Y + 1412;
  text('Huidig deck', 96, dy, 34, { color: CREAM });
  for (let i = 0; i < 8; i++) card(i, 84 + i * 115, dy + 48, 104);
}

function historyRow(y, kind, opp, crowns, change, ago, open) {
  const h = open ? 520 : 160;
  slice(kind === 'Verlies' ? 'panelRed' : kind === 'Gelijkspel' ? 'panelSteel' : 'panelBlue', 76, y, 928, h);
  const ink = kind === 'Verlies' ? RED_INK : BLUE_INK;
  text(kind, 112, y + 24, 48, { ink });
  text(`tegen ${opp}`, 112, y + 90, 32, { color: CREAM, ink });
  img('crownBigOn', 520, y + 30, 84, 54);
  text(crowns, 616, y + 34, 50, { ink });
  const up = change.startsWith('+');
  img('trophy', 790, y + 24, 60, 56);
  text(change, 968, y + 30, 50, { align: 1, color: up ? '#ffd75a' : change === '0' ? WHITE : '#ffb3c0', ink: up ? '#3a1a04' : ink });
  text(ago, 968, y + 96, 28, { align: 1, color: CREAM, ink });
  if (open) {
    rect(100, y + 150, 880, 4, 'background:#1d2f8c;border-bottom:3px solid #8fb0ff;opacity:.7');
    text('Jouw deck', 112, y + 172, 30, { color: CREAM, ink });
    for (let i = 0; i < 8; i++) card(i, 104 + i * 110, y + 212, 96);
    text(`Deck van ${opp}`, 112, y + 360, 30, { color: CREAM, ink });
    for (let i = 0; i < 8; i++) card(i + 1, 104 + i * 110, y + 400, 96);
  }
  return h;
}

function profileHistory() {
  const Y = 110;
  profileTop(Y, 1);
  let y = Y + 600;
  const rows = [
    ['Overwinning', 'Kaasbaron', '3 - 1', '+30', '12m geleden', true],
    ['Verlies', 'Bot', '0 - 2', '-20', '40m geleden'],
    ['Overwinning', 'xX_Noodle_Xx', '1 - 0', '+30', '1u geleden'],
    ['Gelijkspel', 'Spaghettina', '1 - 1', '0', '3u geleden'],
  ];
  for (const r of rows) y += historyRow(y, ...r) + 14;
  text('Je laatste 20 gevechten', 540, Y + 1650, 30, { color: CREAM, align: 0.5 });
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 } });
  const tmp = path.join(os.tmpdir(), 'mock_menu.html');
  await page.goto('about:blank');
  await cropCards(page);
  const screens = { 'home-tandwiel': homeWithGear, instellingen: settings, 'profiel-statistieken': profileStats, 'profiel-gevechten': profileHistory };
  const files = [];
  for (const [name, fn] of Object.entries(screens)) {
    html = ''; z = 1;
    fn();
    fs.writeFileSync(tmp, `<html><head><meta charset="utf-8"><style>@font-face{font-family:Lilita;src:url(file://${FONT})} body{margin:0;width:1080px;height:1920px;position:relative;overflow:hidden;background:#14307e}</style></head><body>${html}</body></html>`);
    await page.goto('file://' + tmp);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(150);
    const file = path.join(OUT, `mockup-${name}-1080x1920.png`);
    await page.screenshot({ path: file });
    files.push(file);
  }
  // Overzicht naast elkaar (halve maat).
  const strip = files.map((f, i) => `<img src="${pngData(f)}" style="position:absolute;left:${i * 560}px;top:0;width:540px;height:960px;border-radius:18px">`).join('');
  await page.setViewportSize({ width: files.length * 560 - 20, height: 960 });
  fs.writeFileSync(tmp, `<html><body style="margin:0;background:#0b0f2e">${strip}</body></html>`);
  await page.goto('file://' + tmp);
  await page.waitForTimeout(200);
  await page.screenshot({ path: path.join(OUT, 'mockups-overzicht.png') });
  await browser.close();
  console.log('ok', OUT);
})();
