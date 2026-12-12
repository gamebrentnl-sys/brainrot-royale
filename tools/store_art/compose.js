// Maakt het game-icoon (512x512), de store-thumbnail (1920x1080) en het laadscherm-plaatje
// (loading_atlas.png, 1024x1024: logo boven, heldengroep onder) uit de Blender-renders.
// Draaien:  node tools/store_art/compose.js <render-map> <uit-map>
//   <render-map> moet group_crop.png en icon_crop.png bevatten (zie README.md).
// Stijl: dezelfde regels als de UI v3-kit (Lilita One, dikke inktrand, harde schaduw recht omlaag).
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const [, , RENDERS, OUT] = process.argv;
if (!RENDERS || !OUT) {
  console.error('gebruik: node compose.js <render-map> <uit-map>');
  process.exit(1);
}
fs.mkdirSync(OUT, { recursive: true });

// Titel van het spel (pas hier aan als de naam verandert).
const TITLE_TOP = 'AURA';
const TITLE_BOTTOM = 'ROYALE';
const TAGLINE = 'ANIME CARD BATTLES';

const INK = '#14112e';
const b64 = (f) => 'data:image/png;base64,' + fs.readFileSync(f).toString('base64');
const FONT = b64(path.join(__dirname, '..', 'ui_v3', 'fonts', 'LilitaOne-Regular.ttf')).replace('image/png', 'font/ttf');
const GROUP = b64(path.join(RENDERS, 'group_crop.png'));
const HERO = b64(path.join(RENDERS, 'icon_crop.png'));

const css = `
@font-face { font-family: Lilita; src: url(${FONT}); }
* { margin: 0; padding: 0; box-sizing: border-box; }
body { background: transparent; font-family: Lilita; overflow: hidden; }
.stage { position: relative; overflow: hidden; }
.bg { position: absolute; inset: 0;
  background: radial-gradient(circle at var(--cx) var(--cy), #ffd36b 0%, #ff7a3d 16%, #e63c8c 34%, #7b2bd6 58%, #2a1a6e 82%, #160f3d 100%); }
.rays { position: absolute; left: var(--cx); top: var(--cy); width: 300%; height: 300%; transform: translate(-50%, -50%);
  background: repeating-conic-gradient(from 0deg, rgba(255,255,255,0.13) 0deg 7deg, rgba(255,255,255,0) 7deg 20deg);
  -webkit-mask: radial-gradient(circle, #000 0%, #000 22%, transparent 55%); mask: radial-gradient(circle, #000 0%, #000 22%, transparent 55%); }
.vign { position: absolute; inset: 0; background: radial-gradient(ellipse at 50% 45%, transparent 55%, rgba(10,6,30,0.65) 100%); }
.spark { position: absolute; border-radius: 50%; background: radial-gradient(circle, #fff 0%, #ffe9ff 25%, rgba(255,140,255,0) 70%); }
.hero { position: absolute; filter:
  drop-shadow(5px 0 0 ${INK}) drop-shadow(-5px 0 0 ${INK}) drop-shadow(0 5px 0 ${INK}) drop-shadow(0 -5px 0 ${INK})
  drop-shadow(0 14px 0 rgba(20,17,46,0.55)); }
.glow { position: absolute; border-radius: 50%; background: radial-gradient(circle, rgba(255,235,160,0.95) 0%, rgba(255,140,220,0.55) 35%, rgba(160,80,255,0) 70%); }
/* logo */
.logo { position: absolute; display: flex; flex-direction: column; align-items: center; }
.word { position: relative; line-height: 0.86; letter-spacing: 0.01em; }
.word span { display: block; }
.word .shadow { position: absolute; left: 0; top: var(--sh); color: ${INK}; -webkit-text-stroke: var(--st) ${INK}; }
.word .stroke { position: absolute; left: 0; top: 0; color: ${INK}; -webkit-text-stroke: var(--st) ${INK}; }
.word .fill { position: relative; background: var(--fill); -webkit-background-clip: text; background-clip: text; color: transparent; }
.word .shine { position: absolute; left: 0; top: 0; background: linear-gradient(180deg, rgba(255,255,255,0.85) 0%, rgba(255,255,255,0.0) 45%);
  -webkit-background-clip: text; background-clip: text; color: transparent; }
.ribbon { position: relative; color: #fff; padding: 0.18em 0.9em 0.22em; border: var(--rb) solid ${INK}; border-radius: 0.35em;
  background: linear-gradient(180deg, #7fd0ff 0%, #3f8cff 55%, #2552c9 100%); box-shadow: 0 var(--rs) 0 ${INK};
  text-shadow: 0 0.09em 0 ${INK}, 0.05em 0 0 ${INK}, -0.05em 0 0 ${INK}, 0 -0.05em 0 ${INK}, 0.05em 0.05em 0 ${INK}, -0.05em 0.05em 0 ${INK}; white-space: nowrap; }
`;

function word(text, size, fill) {
  const st = Math.round(size * 0.2);
  const sh = Math.round(size * 0.1);
  return `<div class="word" style="font-size:${size}px;--st:${st}px;--sh:${sh}px;--fill:${fill}">
    <span class="shadow">${text}</span><span class="stroke">${text}</span><span class="fill">${text}</span><span class="shine">${text}</span></div>`;
}
const AURA_FILL = 'linear-gradient(180deg, #ffe0ff 0%, #ff8af0 35%, #c63cff 70%, #8a1fe0 100%)';
const GOLD_FILL = 'linear-gradient(180deg, #fffbe0 0%, #ffe66a 35%, #ffb326 70%, #f07a10 100%)';

function logo(scale, withTag = true) {
  const s = (v) => Math.round(v * scale);
  return `<div style="display:flex;flex-direction:column;align-items:center;transform:rotate(-4deg)">
    ${word(TITLE_TOP, s(170), AURA_FILL)}
    <div style="margin-top:${s(-6)}px">${word(TITLE_BOTTOM, s(128), GOLD_FILL)}</div>
    ${withTag ? `<div class="ribbon" style="font-size:${s(34)}px;--rb:${s(5)}px;--rs:${s(7)}px;margin-top:${s(18)}px">${TAGLINE}</div>` : ''}
  </div>`;
}
function sparks(list) {
  return list.map(([x, y, r]) => `<div class="spark" style="left:${x - r}px;top:${y - r}px;width:${r * 2}px;height:${r * 2}px"></div>`).join('');
}

const pages = {
  // Game-icoon: held groot, logo onderaan. Roblox snijdt niets af, maar hoeken worden rond: belangrijke dingen in het midden.
  icon_512: {
    w: 512, h: 512, transparent: false,
    html: `<div class="stage" style="width:512px;height:512px;--cx:50%;--cy:38%">
      <div class="bg"></div><div class="rays"></div>
      <div class="glow" style="left:96px;top:30px;width:320px;height:320px"></div>
      ${sparks([[70, 90, 10], [450, 70, 13], [430, 250, 8], [90, 270, 7], [250, 24, 6]])}
      <img class="hero" src="${HERO}" style="left:118px;top:22px;height:430px">
      <div class="vign"></div>
      <div class="logo" style="left:0;right:0;bottom:10px">${logo(0.62, false)}</div>
    </div>`,
  },
  // Store-thumbnail 16:9.
  thumbnail_1920x1080: {
    w: 1920, h: 1080, transparent: false,
    html: `<div class="stage" style="width:1920px;height:1080px;--cx:62%;--cy:46%">
      <div class="bg"></div><div class="rays"></div>
      <div class="glow" style="left:780px;top:60px;width:820px;height:820px"></div>
      ${sparks([[600, 160, 16], [1820, 140, 20], [1780, 760, 12], [700, 900, 10], [1250, 60, 9], [980, 980, 14]])}
      <img class="hero" src="${GROUP}" style="left:570px;top:236px;height:800px">
      <div class="vign"></div>
      <div class="logo" style="left:60px;top:90px;width:700px">${logo(1.55)}</div>
      <div class="ribbon" style="position:absolute;left:150px;bottom:110px;font-size:58px;--rb:7px;--rs:10px;transform:rotate(-3deg);
        background:linear-gradient(180deg,#c6ff8a 0%,#6ad84a 55%,#2f9a2a 100%)">1V1 LIVE PVP</div>
    </div>`,
  },
  // Laadscherm-atlas (doorzichtig): logo in (0,0)-(1024,400), heldengroep in (0,400)-(1024,1024).
  loading_atlas: {
    w: 1024, h: 1024, transparent: true,
    html: `<div class="stage" style="width:1024px;height:1024px">
      <div class="logo" style="left:0;top:14px;width:1024px;height:386px;justify-content:center">${logo(1.0)}</div>
      <img class="hero" src="${GROUP}" style="position:absolute;left:${(1024 - 600 * (1147 / 689)) / 2 + 2}px;top:412px;height:600px">
    </div>`,
  },
  // Voorbeeld van het laadscherm op een telefoon (1080x1920), zelfde indeling als LoadingScreen.client.luau.
  loading_preview: {
    w: 1080, h: 1920, transparent: false,
    html: `<div class="stage" style="width:1080px;height:1920px;--cx:50%;--cy:42%">
      <div class="bg"></div><div class="rays"></div><div class="vign"></div>
      <div style="position:absolute;left:0;top:115px;width:1080px;height:422px;display:flex;justify-content:center">${logo(1.05)}</div>
      <img class="hero" src="${GROUP}" style="position:absolute;left:${(1080 - 691 * (1147 / 689)) / 2}px;top:600px;height:691px">
      <div style="position:absolute;left:65px;top:1325px;width:950px;height:192px;border-radius:34px;background:rgba(26,22,58,0.85);border:5px solid ${INK}">
        <div class="ribbon" style="position:absolute;left:38px;top:-34px;font-size:44px;--rb:5px;--rs:0px;padding:4px 30px;transform:rotate(-3deg);
          background:linear-gradient(180deg,#ffe66a,#f07a10)">TIP</div>
        <div style="position:absolute;inset:44px 40px 20px;color:#f2ece6;font-size:42px;text-align:center;font-family:Lilita;line-height:1.15">
          Zet een tank vooraan en schutters erachter: samen zijn ze veel sterker!</div></div>
      <div style="position:absolute;left:0;width:1080px;top:1575px;text-align:center;color:#f2ece6;font-size:56px;
        text-shadow:0 5px 0 ${INK},3px 0 0 ${INK},-3px 0 0 ${INK},0 -3px 0 ${INK}">LADEN... 63%</div>
      <div style="position:absolute;left:108px;top:1661px;width:864px;height:62px;border-radius:31px;background:#1a163a;border:5px solid ${INK};overflow:hidden">
        <div style="width:63%;height:100%;border-radius:31px;background:linear-gradient(180deg,#fff096,#ffc432,#ec8010);position:relative">
          <div style="position:absolute;left:3%;top:14%;width:94%;height:28%;border-radius:20px;background:rgba(255,255,255,0.5)"></div></div></div>
      <div style="position:absolute;left:0;width:1080px;top:1855px;text-align:center;color:#beb4e6;opacity:0.7;font-size:36px">1v1 anime card battles</div>
    </div>`,
  },
};

(async () => {
  const browser = await chromium.launch();
  for (const [name, p] of Object.entries(pages)) {
    const page = await browser.newPage({ viewport: { width: p.w, height: p.h }, deviceScaleFactor: 1 });
    await page.setContent(`<html><head><style>${css}</style></head><body>${p.html}</body></html>`);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(150);
    await page.screenshot({ path: path.join(OUT, name + '.png'), omitBackground: p.transparent, clip: { x: 0, y: 0, width: p.w, height: p.h } });
    console.log('geschreven', name);
    await page.close();
  }
  await browser.close();
})();
