// Anime-thema voor de UI (na de overstap van brainrots naar anime-helden).
// Zelfde Supercell-regels als kit.js (dikke getinte rand, lip, licht van boven, vlakke strakke panelen),
// maar met een eigen anime-palet en motieven:
//  - palet "sakura-schemer": diep indigo, sakura-roze, vermiljoen (toriirood), goud als accent;
//  - seigaiha-golfjes (Japans patroon) heel zacht in vlakken;
//  - gouden hoekbeslag op panelen en kaarten;
//  - Aura als geestvlam (hitodama) in plaats van een druppel;
//  - manga-snelheidslijnen achter grote momenten (winst, kist open).
// Alle onderdelen hebben dezelfde maat als in kit.js, zodat de atlassen dezelfde indeling houden.
const K = require('./kit.js');
const { svg, rr, slab, shadeHex } = K;

let uid = 0;
const id = (p) => `a${p}${++uid}`;
function grad(gid, stops, x2 = 0, y2 = 1) {
  return `<linearGradient id="${gid}" x1="0" y1="0" x2="${x2}" y2="${y2}">${stops
    .map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a ?? 1}"/>`)
    .join('')}</linearGradient>`;
}

// ---------- palet ----------
const A = {
  ink: '#1a0f33',
  indigo: { top: '#8f8cff', mid: '#5d55e6', bot: '#3d2fb4', lip: '#241a72', rim: '#d4d2ff' },
  night: { top: '#3d3384', mid: '#2c2470', bot: '#1f1958', lip: '#120d3a', rim: '#6a5fc8' },
  sakura: { top: '#ffe0ee', mid: '#ff96c4', bot: '#e85a97', lip: '#992b5e', rim: '#fff2f8' },
  shu: { top: '#ffb48c', mid: '#ff5a3e', bot: '#d62b34', lip: '#7c0f1f', rim: '#ffe2d0' }, // vermiljoen
  gold: { top: '#fff4ae', mid: '#ffcb3c', bot: '#ec9414', lip: '#9a4c08', rim: '#fffbe2' },
  jade: { top: '#c8ffd8', mid: '#4ed98c', bot: '#1f9e62', lip: '#0f5a38', rim: '#ecfff2' },
  steel: { top: '#c8c6ec', mid: '#9894c8', bot: '#6f6aa2', lip: '#3d3970', rim: '#f2f0ff' },
  aura: { top: '#ffe6ff', mid: '#f065ff', bot: '#9a2bea', lip: '#4f1293', rim: '#fff0ff' },
  // zeldzaamheden (kaartranden)
  common: { edge: '#aab4d8', dark: '#4a5378', glow: '#e8eeff' },
  rare: { edge: '#ff9b3d', dark: '#8a3a0a', glow: '#ffe2b8' },
  epic: { edge: '#c15cff', dark: '#4a1480', glow: '#f2d6ff' },
  legend: { edge: '#7ff0ff', dark: '#1e5f8a', glow: '#ffffff' },
};

// ---------- motieven ----------
// Seigaiha (golfjes) als <pattern>. s = grootte van één golf.
// Seigaiha: rijen cirkels met 3 ringen; latere (lagere) rijen bedekken de vorige (via een masker).
// Geeft { defs, body } voor een vlak van w x h, met lijnen in `color`.
function seigaiha(w, h, s, color, opacity) {
  const R = s / 2, mid = id('m');
  let circles = '';
  const sw = Math.max(1.2, s * 0.045);
  for (let row = -1, y = -R; y < h + R * 2; row++, y += R / 2) {
    const off = row % 2 ? R : 0;
    for (let x = -s + off; x < w + s; x += s) {
      circles += `<circle cx="${x}" cy="${y}" r="${R - sw / 2}" fill="#000" stroke="#fff" stroke-width="${sw}"/>`;
      for (const k of [0.68, 0.36]) circles += `<circle cx="${x}" cy="${y}" r="${(R - sw / 2) * k}" fill="none" stroke="#fff" stroke-width="${sw}"/>`;
    }
  }
  return {
    defs: `<mask id="${mid}" maskUnits="userSpaceOnUse" x="0" y="0" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="#000"/>${circles}</mask>`,
    body: `<rect width="${w}" height="${h}" fill="${color}" opacity="${opacity}" mask="url(#${mid})"/>`,
  };
}
// Gouden hoekbeslag (L-vormige hoekjes met een ruitje), binnen een kader van w x h met marge m.
function cornerFittings(w, h, m, len, color, ink, sw = 3) {
  const c = (x, y, sx, sy) => {
    const p = `M${x + sx * len},${y} H${x} V${y + sy * len}`;
    const d = len * 0.28;
    return `<path d="${p}" fill="none" stroke="${ink}" stroke-width="${sw + 3}" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="${p}" fill="none" stroke="${color}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M${x + sx * len * 0.42},${y + sy * len * 0.42 - d} l${d},${d} l${-d},${d} l${-d},${-d}z" fill="${color}" stroke="${ink}" stroke-width="1.5"/>`;
  };
  return c(m, m, 1, 1) + c(w - m, m, -1, 1) + c(m, h - m, 1, -1) + c(w - m, h - m, -1, -1);
}
// Sakura-bloesem (5 hartvormige blaadjes).
function blossomPath(cx, cy, r) {
  let d = '';
  for (let i = 0; i < 5; i++) {
    const a = (i * 2 * Math.PI) / 5 - Math.PI / 2;
    const tip = [cx + Math.cos(a) * r, cy + Math.sin(a) * r];
    const l = [cx + Math.cos(a - 0.5) * r * 0.62, cy + Math.sin(a - 0.5) * r * 0.62];
    const rr2 = [cx + Math.cos(a + 0.5) * r * 0.62, cy + Math.sin(a + 0.5) * r * 0.62];
    const notch = [cx + Math.cos(a) * r * 0.78, cy + Math.sin(a) * r * 0.78];
    const tl = [cx + Math.cos(a - 0.18) * r * 1.05, cy + Math.sin(a - 0.18) * r * 1.05];
    const tr = [cx + Math.cos(a + 0.18) * r * 1.05, cy + Math.sin(a + 0.18) * r * 1.05];
    d += `M${cx},${cy} Q${l[0]},${l[1]} ${tl[0]},${tl[1]} L${notch[0]},${notch[1]} L${tr[0]},${tr[1]} Q${rr2[0]},${rr2[1]} ${cx},${cy}Z`;
    void tip;
  }
  return d;
}
function blossom(w, h, opt = {}) {
  const cx = w / 2, cy = h / 2 + 1, r = Math.min(w, h) / 2 - 4;
  const g = id('g');
  return svg(w, h, `
  <path d="${blossomPath(cx, cy + 2, r)}" fill="${opt.lip ?? '#c23f78'}" stroke="${opt.ink ?? '#5a1235'}" stroke-width="3" stroke-linejoin="round"/>
  <path d="${blossomPath(cx, cy, r)}" fill="url(#${g})" stroke="${opt.ink ?? '#5a1235'}" stroke-width="3" stroke-linejoin="round"/>
  <circle cx="${cx}" cy="${cy}" r="${r * 0.22}" fill="#ffd84a" stroke="#a0461a" stroke-width="1.5"/>`,
    `<radialGradient id="${g}" cx="0.5" cy="0.45" r="0.6"><stop offset="0" stop-color="#ffffff"/><stop offset="0.5" stop-color="#ffc2dc"/><stop offset="1" stop-color="#ff7fb2"/></radialGradient>`);
}
// Los blaadje (voor dwarrelende bloesem), zacht roze met lichte kant.
function petal(w, h) {
  const g = id('g');
  const p = `M${w * 0.5},${h * 0.96} C${w * 0.05},${h * 0.7} ${w * 0.02},${h * 0.28} ${w * 0.32},${h * 0.06} L${w * 0.5},${h * 0.2} L${w * 0.68},${h * 0.06} C${w * 0.98},${h * 0.28} ${w * 0.95},${h * 0.7} ${w * 0.5},${h * 0.96}Z`;
  return svg(w, h, `<path d="${p}" fill="url(#${g})"/><path d="M${w * 0.5},${h * 0.9} Q${w * 0.46},${h * 0.5} ${w * 0.5},${h * 0.22}" stroke="#ff8ab8" stroke-width="1.5" fill="none" opacity="0.6"/>`,
    grad(g, [[0, '#ffffff'], [0.55, '#ffc6de'], [1, '#ff8cbc']], 0.4, 1));
}
// Manga-snelheidslijnen (focuslijnen) rond een leeg midden. Wit, in code te kleuren.
function speedLines(w, h, n = 72) {
  let p = '';
  let seed = 7;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const cx = w / 2, cy = h / 2, R = Math.hypot(w, h) / 2;
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 + rnd() * 0.05;
    const inner = R * (0.34 + rnd() * 0.18);
    const half = 0.006 + rnd() * 0.014;
    const x0 = cx + Math.cos(a) * inner, y0 = cy + Math.sin(a) * inner;
    const x1 = cx + Math.cos(a - half) * R, y1 = cy + Math.sin(a - half) * R;
    const x2 = cx + Math.cos(a + half) * R, y2 = cy + Math.sin(a + half) * R;
    p += `<path d="M${x0.toFixed(1)},${y0.toFixed(1)} L${x1.toFixed(1)},${y1.toFixed(1)} L${x2.toFixed(1)},${y2.toFixed(1)}Z"/>`;
  }
  const g = id('g');
  return svg(w, h, `<g fill="url(#${g})">${p}</g>`,
    `<radialGradient id="${g}" gradientUnits="userSpaceOnUse" cx="${cx}" cy="${cy}" r="${R}"><stop offset="0.3" stop-color="#fff" stop-opacity="0"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.9"/><stop offset="1" stop-color="#fff" stop-opacity="1"/></radialGradient>`);
}
// Tegel met seigaiha (naadloos, wit; in code getint en heel doorzichtig gemaakt).
function waveTile(w, h) {
  const p = seigaiha(w, h, w / 2, '#ffffff', 1);
  return svg(w, h, p.body, p.defs);
}

// ---------- vervangers voor bestaande onderdelen (zelfde maat) ----------
// Aura als geestvlam: ronde onderkant, gekrulde punt, witte kern.
function flamePath(cx, cy, r, tipY, dy = 0) {
  const y = (v) => v + dy;
  const T = tipY;
  return `M${cx + r},${y(cy)}` +
    ` C${cx + r},${y(cy - r * 0.55)} ${cx + r * 1.02},${y(cy - r * 0.8)} ${cx + r * 0.86},${y(cy - r * 1.18)}` + // rechter vlammetje
    ` C${cx + r * 0.66},${y(cy - r * 0.92)} ${cx + r * 0.5},${y(cy - r * 0.9)} ${cx + r * 0.42},${y(cy - r * 0.86)}` +
    ` C${cx + r * 0.5},${y(T + (cy - T) * 0.45)} ${cx + r * 0.3},${y(T + (cy - T) * 0.15)} ${cx + r * 0.12},${y(T)}` + // hoofdpunt
    ` C${cx - r * 0.05},${y(T + (cy - T) * 0.3)} ${cx - r * 0.55},${y(T + (cy - T) * 0.42)} ${cx - r * 0.46},${y(cy - r * 0.9)}` +
    ` C${cx - r * 0.6},${y(cy - r * 0.9)} ${cx - r * 0.78},${y(cy - r * 1.0)} ${cx - r * 0.84},${y(cy - r * 1.1)}` + // linker vlammetje
    ` C${cx - r * 1.04},${y(cy - r * 0.7)} ${cx - r},${y(cy - r * 0.4)} ${cx - r},${y(cy)}` +
    ` A${r},${r} 0 0 0 ${cx + r},${y(cy)}Z`;
}
function auraFlame(w, h, pal = A.aura, ink = A.ink) {
  const r = w * 0.4, cx = w / 2, cy = h - r - 6, tip = 4;
  const g = id('g'), cl = id('c'), core = id('k');
  const sw = Math.max(3, w * 0.07);
  const P = (dy) => flamePath(cx, cy, r, tip, dy);
  return svg(w, h, `
  <path d="${P(3)}" fill="${pal.lip}" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round"/>
  <path d="${P(0)}" fill="url(#${g})" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round"/>
  <g clip-path="url(#${cl})">
   <ellipse cx="${cx}" cy="${cy + r * 1.0}" rx="${r * 1.2}" ry="${r * 0.42}" fill="${pal.bot}" opacity="0.75"/>
   <ellipse cx="${cx + r * 0.05}" cy="${cy + r * 0.12}" rx="${r * 0.46}" ry="${r * 0.5}" fill="url(#${core})"/>
   <ellipse cx="${cx - r * 0.45}" cy="${cy - r * 0.25}" rx="${r * 0.16}" ry="${r * 0.3}" transform="rotate(25 ${cx - r * 0.45} ${cy - r * 0.25})" fill="#fff" opacity="0.85"/>
  </g>`,
    `<radialGradient id="${g}" cx="0.45" cy="0.6" r="0.7"><stop offset="0" stop-color="${pal.top}"/><stop offset="0.5" stop-color="${pal.mid}"/><stop offset="1" stop-color="${pal.bot}"/></radialGradient>
     <radialGradient id="${core}"><stop offset="0" stop-color="#fff" stop-opacity="0.95"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
     <clipPath id="${cl}"><path d="${P(0)}"/></clipPath>`);
}
// Gevechtsbak: diep indigo, golfjes, harde sakura-bovenband met een gouden draad.
function tray(w, h) {
  const r = 24;
  const shape = `M0,${r} A${r},${r} 0 0 1 ${r},0 H${w} V${h} H0 Z`;
  const g = id('g'), pid = id('p'), cl = id('c');
  return svg(w, h, `
  <path d="${shape}" fill="url(#${g})"/>
  <path d="M0,${r} A${r},${r} 0 0 1 ${r},0 H${w} V12 H6 Q0,12 0,${r}Z" fill="#ff9cc8"/>
  <rect x="0" y="12" width="${w}" height="2" fill="#ffd56a"/>
  <rect x="0" y="14" width="${w}" height="3" fill="#1d1250" opacity="0.6"/>`,
    grad(g, [[0, '#4a33c8'], [0.55, '#3b28ad'], [1, '#291a80']]));
}
// Verzonken vak achter de kaarten.
function well(w, h) {
  return svg(w, h, `
  <path d="${rr(0, 0, w, h, 12)}" fill="#160d40"/>
  <path d="${rr(0, 0, w, 10, 6)}" fill="#000" opacity="0.35"/>
  <path d="${rr(1, 1, w - 2, h - 2, 11)}" fill="none" stroke="#ffb8d8" stroke-opacity="0.12" stroke-width="2" stroke-dasharray="0 ${w * 1.6} 9999"/>`);
}
// Aura-balk: indigo spoor; vulling sakura-magenta met harde lichte band.
function auraTrack(w, h) {
  return svg(w, h, `<path d="${rr(1.5, 1.5, w - 3, h - 3, 10)}" fill="#130a36" stroke="#0a051e" stroke-width="3"/>
  <rect x="5" y="4" width="${w - 10}" height="5" rx="2" fill="#000" opacity="0.4"/>`);
}
function auraFill(w, h) {
  return svg(w, h, `<rect width="${w}" height="${h}" rx="7" fill="#e02ad8"/>
  <rect width="${w}" height="${Math.round(h * 0.4)}" rx="5" fill="#ff9ce6"/>
  <rect y="${h - 3}" width="${w}" height="3" rx="1" fill="#8a0f8e"/>`);
}
// Klok: zwart 62% met dunne sakura-onderrand.
function timerBox(w, h) {
  const r = 18;
  return svg(w, h, `<path d="M0,0 H${w} V${h} H${r} A${r},${r} 0 0 1 0,${h - r} Z" fill="#0d0820" fill-opacity="0.66"/>
  <path d="M${r},${h - 1.5} H${w}" stroke="#ff9cc8" stroke-width="3" opacity="0.8"/>`);
}
// Kaartlijst: dunne donkere rand met zachte indigo binnenrand.
function cardFrame(w, h) {
  const m = id('m');
  const o = 6, r = 10;
  const win = rr(o, o, w - 2 * o, h - 2 * o, r - 4);
  return svg(w, h, `
  <mask id="${m}"><rect width="${w}" height="${h}" fill="#fff"/><path d="${win}" fill="#000"/></mask>
  <path d="${rr(0.5, 0.5, w - 1, h - 1, r)}" fill="#1c1238" mask="url(#${m})"/>
  <path d="${rr(o + 0.75, o + 0.75, w - 2 * o - 1.5, h - 2 * o - 1.5, r - 4)}" fill="none" stroke="#ffd6ea" stroke-opacity="0.25" stroke-width="1.5"/>`);
}
// Kaartrand per zeldzaamheid (nieuw, 9-slice): gekleurde rand + gouden hoekbeslag vanaf episch.
function cardFrameRarity(w, h, rar) {
  const R = A[rar];
  const m = id('m'), g = id('g');
  const o = 7, r = 11;
  const win = rr(o, o, w - 2 * o, h - 2 * o, r - 4);
  const fittings = rar === 'epic' || rar === 'legend' ? cornerFittings(w, h, 4, 13, rar === 'legend' ? '#fff3b0' : '#ffcf4a', '#3a1a06', 2.5) : '';
  return svg(w, h, `
  <mask id="${m}"><rect width="${w}" height="${h}" fill="#fff"/><path d="${win}" fill="#000"/></mask>
  <path d="${rr(0.5, 0.5, w - 1, h - 1, r)}" fill="${R.dark}" mask="url(#${m})"/>
  <path d="${rr(2.5, 2.5, w - 5, h - 5, r - 1)}" fill="none" stroke="url(#${g})" stroke-width="3.5" mask="url(#${m})"/>
  <path d="${rr(o + 0.75, o + 0.75, w - 2 * o - 1.5, h - 2 * o - 1.5, r - 4)}" fill="none" stroke="${R.glow}" stroke-opacity="0.45" stroke-width="1.5"/>
  ${fittings}`, grad(g, [[0, R.glow], [0.35, R.edge], [1, R.dark]]));
}
// Paneel (lobby): als panel3, met zacht golfpatroon bovenin en gouden hoekjes (optioneel).
function panel(w, h, pal, r = 22, opt = {}) {
  const ink = shadeHex(pal.lip, 0.45);
  const s = slab(w, h, r, pal, { lip: 10, outline: 5, glossA: 0, rimTopOnly: true, ink });
  const g = id('g'), pid = id('p'), cl = id('c');
  const inner = rr(8, 8, w - 16, h - 26, r - 6);
  return svg(w, h, s.body + `
  <path d="${rr(10, 10, w - 20, (h - 20) * 0.42, r - 8)}" fill="url(#${g})"/>
  <path d="${inner}" fill="none" stroke="${shadeHex(pal.bot, 0.75)}" stroke-width="2" opacity="0.55"/>
  ${opt.fittings ? cornerFittings(w, h - 10, 10, 16, '#ffd65a', shadeHex(pal.lip, 0.4), 3.5) : ''}`,
    s.defs +
      `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.28"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>`);
}
// Leeg kistvak: ingezakt indigo met een vage bloesem in het midden.
function slotEmpty(w, h) {
  const g = id('g');
  return svg(w, h, `<path d="${rr(3, 3, w - 6, h - 6, 20)}" fill="url(#${g})" stroke="#0e0730" stroke-width="5"/>
  <path d="${rr(7, 7, w - 14, 22, 14)}" fill="#000" opacity="0.28"/>
  <path d="${rr(10, h - 16, w - 20, 5, 3)}" fill="#ffb0d4" opacity="0.14"/>`, grad(g, [[0, '#1a1050'], [1, '#2a1a70']]));
}
// Lint: vermiljoen voorkant, zwaluwstaart-uiteinden, gouden boorden, gestikte draad.
function ribbon(w, h, pal) {
  const g = id('g'), ink = shadeHex(pal.lip, 0.5), e = h * 0.42, drop = h * 0.2;
  const tail = (dir) => {
    const x0 = dir < 0 ? 2 : w - 2, x1 = dir < 0 ? e + 10 : w - e - 10;
    const mid = dir < 0 ? e * 0.5 : w - e * 0.5;
    return `<path d="M${x0},${drop + 6} H${x1} V${h + drop - 4} H${x0} L${mid},${(drop + h) / 2 + 2} Z" fill="${shadeHex(pal.bot, 0.78)}" stroke="${ink}" stroke-width="5" stroke-linejoin="round"/>
    <path d="M${x1},${h - 6} L${x1 + (dir < 0 ? 12 : -12)},${h - 6} L${x1},${h + drop - 4}Z" fill="${shadeHex(pal.lip, 0.8)}" stroke="${ink}" stroke-width="4" stroke-linejoin="round"/>`;
  };
  return svg(w, h + drop, tail(-1) + tail(1) + `
  <path d="M${e},4 H${w - e} V${h - 6} H${e} Z" fill="url(#${g})" stroke="${ink}" stroke-width="5" stroke-linejoin="round"/>
  <rect x="${e + 2.5}" y="7" width="${w - 2 * e - 5}" height="5" fill="#ffd65a"/>
  <rect x="${e + 2.5}" y="${h - 14}" width="${w - 2 * e - 5}" height="5" fill="#ffd65a" opacity="0.9"/>
  <rect x="${e + 5}" y="12" width="${w - 2 * e - 10}" height="${(h - 16) * 0.3}" fill="#fff" opacity="0.2"/>
  <path d="M${e + 9},18 H${w - e - 9} M${e + 9},${h - 19} H${w - e - 9}" stroke="${pal.rim}" stroke-width="2" stroke-dasharray="8 6" opacity="0.45"/>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]));
}
// Pil: donker indigo glas met gouden haarlijn onderaan.
function pill(w, h) {
  const r = (h - 4) / 2;
  return svg(w, h, `<path d="${rr(2, 2, w - 4, h - 4, r)}" fill="#120a3a" fill-opacity="0.84" stroke="#080420" stroke-width="3"/>
  <path d="${rr(5, 4, w - 10, h * 0.32, r * 0.6)}" fill="#000" opacity="0.3"/>
  <path d="${rr(10, h - 10, w - 20, 3, 1.5)}" fill="#ffd65a" opacity="0.35"/>`);
}
// Grote knop: zelfde vorm als bigButton3, met een smalle glansband.
function bigButton(w, h, pal) {
  const ink = shadeHex(pal.lip, 0.5);
  const s = slab(w, h, 28, pal, { lip: 16, outline: 6, glossA: 0, ink });
  const g = id('g');
  return svg(w, h, s.body + `<path d="${rr(16, 13, w - 32, (h - 34) * 0.42, 18)}" fill="url(#${g})"/>
  <path d="${rr(12, h - 40, w - 24, 10, 5)}" fill="${pal.bot}" opacity="0.6"/>`,
    s.defs + `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.6"/><stop offset="1" stop-color="#fff" stop-opacity="0.1"/></linearGradient>`);
}
// Navigatiebalk: nachtindigo, golfjes, sakura-lijn met gouden draad bovenaan.
function navBar(w, h) {
  const g = id('g'), pid = id('p');
  return svg(w, h, `<rect width="${w}" height="${h}" fill="url(#${g})"/>
  <rect width="${w}" height="6" fill="#0d0628"/><rect y="6" width="${w}" height="3" fill="#ff9cc8" opacity="0.85"/>`,
    grad(g, [[0, '#33228e'], [1, '#150c4a']]));
}
function navActive(w, h) {
  const g = id('g');
  return svg(w, h, `<path d="${rr(3, 3, w - 6, h + 30, 26)}" fill="url(#${g})" stroke="#3a0f40" stroke-width="5"/>
  <path d="${rr(12, 10, w - 24, 14, 7)}" fill="#fff" opacity="0.45"/>
  <path d="${rr(8, 8, w - 16, h + 20, 21)}" fill="none" stroke="#ffd65a" stroke-width="2.5" opacity="0.7"/>`,
    grad(g, [[0, '#ffc6e0'], [0.35, '#ff7fb6'], [1, '#c43d86']]));
}

module.exports = {
  A, seigaiha, cornerFittings, blossom, petal, speedLines, waveTile, auraFlame, tray, well, auraTrack, auraFill, timerBox,
  cardFrame, cardFrameRarity, panel, slotEmpty, ribbon, pill, bigButton, navBar, navActive,
};
