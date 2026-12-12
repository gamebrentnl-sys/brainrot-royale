// Brainrot Royale UI kit v3: painted-look pieces as SVG strings (1 unit = 1 mockup pixel at 1080 wide).
// Rules: tinted dark outline, chunky bottom lip, top-light gradient, inner top rim, gloss, inner bottom shade.
const INK = '#14112e';
let uid = 0;
const id = (p) => `${p}${++uid}`;

function rr(x, y, w, h, r) {
  r = Math.min(r, w / 2, h / 2);
  return `M${x + r},${y}H${x + w - r}A${r},${r} 0 0 1 ${x + w},${y + r}V${y + h - r}A${r},${r} 0 0 1 ${x + w - r},${y + h}H${x + r}A${r},${r} 0 0 1 ${x},${y + h - r}V${y + r}A${r},${r} 0 0 1 ${x + r},${y}Z`;
}
// rounded top only
function rrTop(x, y, w, h, r) {
  return `M${x + r},${y}H${x + w - r}A${r},${r} 0 0 1 ${x + w},${y + r}V${y + h}H${x}V${y + r}A${r},${r} 0 0 1 ${x + r},${y}Z`;
}
function grad(gid, stops, x2 = 0, y2 = 1) {
  return `<linearGradient id="${gid}" x1="0" y1="0" x2="${x2}" y2="${y2}">${stops
    .map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a ?? 1}"/>`)
    .join('')}</linearGradient>`;
}
function svg(w, h, body, defs = '') {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${defs}</defs>${body}</svg>`;
}

// Generic chunky slab: outline + lip + gradient + rim + gloss + inner shade.
function slab(w, h, r, c, opt = {}) {
  const o = opt.outline ?? 5, lip = opt.lip ?? 5;
  const x = o / 2 + 1, y = o / 2 + 1, iw = w - o - 2, ih = h - o - 2 - lip;
  const g = id('g'), cl = id('c');
  const defs =
    grad(g, [[0, c.top], [0.45, c.mid], [1, c.bot]]) +
    `<clipPath id="${cl}"><path d="${rr(x, y, iw, ih, r)}"/></clipPath>`;
  const body = `
  <path d="${rr(x, y + lip, iw, ih, r)}" fill="${c.lip}" stroke="${opt.ink ?? INK}" stroke-width="${o}"/>
  <path d="${rr(x, y, iw, ih, r)}" fill="url(#${g})" stroke="${opt.ink ?? INK}" stroke-width="${o}"/>
  <g clip-path="url(#${cl})">
    <path d="${rr(x, y + ih - (opt.shade ?? 7), iw, 40, r)}" fill="${c.bot}" opacity="0.55"/>
    <path d="${rr(x + 3, y + 3, iw - 6, ih - 6, r - 3)}" fill="none" stroke="${c.rim}" stroke-width="${opt.rimW ?? 3}" opacity="0.9" stroke-dasharray="${opt.rimTopOnly ? `${iw * 1.4} 9999` : 'none'}"/>
    ${opt.gloss === false ? '' : `<ellipse cx="${x + iw * 0.3}" cy="${y + ih * 0.14}" rx="${iw * 0.32}" ry="${ih * 0.13}" fill="#fff" opacity="${opt.glossA ?? 0.28}"/>`}
  </g>`;
  return { defs, body };
}

const PAL = {
  blue: { top: '#8fd0ff', mid: '#3f8cff', bot: '#2552c9', lip: '#1a3590', rim: '#c9ecff' },
  red: { top: '#ffa3b6', mid: '#ff4a6e', bot: '#c81e4a', lip: '#85102f', rim: '#ffd6df' },
  aura: { top: '#ffb6ff', mid: '#e64cff', bot: '#9c1fd6', lip: '#5c0f8c', rim: '#ffe0ff' },
  gold: { top: '#fff2a0', mid: '#ffc93a', bot: '#e98a12', lip: '#9c4b06', rim: '#fffbe0' },
  common: { top: '#ffffff', mid: '#c9d3e8', bot: '#8794b4', lip: '#4b5678', rim: '#ffffff' },
  rare: { top: '#ffe0a6', mid: '#ff9c2e', bot: '#d9590c', lip: '#86300a', rim: '#fff0d0' },
  epic: { top: '#f3b8ff', mid: '#b84dff', bot: '#7520d1', lip: '#3f0f80', rim: '#f8dcff' },
  legend: { top: '#ffffff', mid: '#ffe6a8', bot: '#9ee8ff', lip: '#5a6aa8', rim: '#ffffff' },
  tray: { top: '#7f86ff', mid: '#5150e0', bot: '#3430a8', lip: '#1f1b6e', rim: '#b8bcff' },
  green: { top: '#c6ff8a', mid: '#6ad84a', bot: '#2f9a2a', lip: '#1c5c1a', rim: '#eaffd0' },
  dark: { top: '#3a3566', mid: '#262249', bot: '#1a1736', lip: '#0e0c22', rim: '#5a5490' },
};

// ---------- pieces ----------
// Card frame (9-slice): colored ring, transparent window.
function cardFrame(w, h, pal, opt = {}) {
  const o = 5, ring = opt.ring ?? 11, r = opt.r ?? 18, lip = 6;
  const x = o / 2 + 1, y = o / 2 + 1, iw = w - o - 2, ih = h - o - 2 - lip;
  const g = id('g'), m = id('m'), gl = id('gl');
  const win = rr(x + ring, y + ring, iw - ring * 2, ih - ring * 2, r - ring * 0.6);
  const legend = pal === PAL.legend;
  const defs =
    (legend
      ? grad(g, [[0, '#fff6b0'], [0.3, '#ffb8e8'], [0.55, '#b8a4ff'], [0.8, '#8ff0ff'], [1, '#c8ffb0']], 1, 1)
      : grad(g, [[0, pal.top], [0.4, pal.mid], [1, pal.bot]])) +
    grad(gl, [[0, '#fff', 0.55], [0.5, '#fff', 0]]) +
    `<mask id="${m}"><rect width="${w}" height="${h}" fill="#fff"/><path d="${win}" fill="#000"/></mask>`;
  const body = `
  <g mask="url(#${m})">
   <path d="${rr(x, y + lip, iw, ih, r)}" fill="${pal.lip}" stroke="${INK}" stroke-width="${o}"/>
   <path d="${rr(x, y, iw, ih, r)}" fill="url(#${g})" stroke="${INK}" stroke-width="${o}"/>
   <path d="${rr(x + 3, y + 3, iw - 6, ih - 6, r - 3)}" fill="none" stroke="${pal.rim}" stroke-width="2.5" opacity="0.95"/>
   <path d="${rr(x, y, iw, ih * 0.5, r)}" fill="url(#${gl})"/>
  </g>
  <path d="${win}" fill="none" stroke="${INK}" stroke-width="4"/>
  <path d="${rr(x + ring + 2, y + ring + 2, iw - ring * 2 - 4, ih - ring * 2 - 4, r - ring * 0.6 - 2)}" fill="none" stroke="#000" stroke-opacity="0.25" stroke-width="3"/>`;
  return svg(w, h, body, defs);
}

// Card inner background (behind art), per rarity tint.
function cardBack(w, h, pal) {
  const g = id('g');
  return svg(w, h, `<rect width="${w}" height="${h}" rx="10" fill="url(#${g})"/>`,
    `<radialGradient id="${g}" cx="0.5" cy="0.35" r="0.8"><stop offset="0" stop-color="${pal.top}"/><stop offset="1" stop-color="${pal.bot}"/></radialGradient>`);
}

// Aura drop (cost / bar icon).
function dropPath(cx, top, r) {
  // teardrop: point at top, circle bottom
  const cy = top + r * 1.55;
  return `M${cx},${top} C${cx + r * 0.35},${top + r * 0.55} ${cx + r},${cy - r * 0.55} ${cx + r},${cy} A${r},${r} 0 1 1 ${cx - r},${cy} C${cx - r},${cy - r * 0.55} ${cx - r * 0.35},${top + r * 0.55} ${cx},${top}Z`;
}
function auraDrop(w, h, pal = PAL.aura) {
  const r = w * 0.4, cx = w / 2, top = 3;
  const g = id('g'), cl = id('c');
  const p = dropPath(cx, top, r);
  const pl = dropPath(cx, top + 4, r);
  const cy = top + r * 1.55;
  return svg(w, h, `
  <path d="${pl}" fill="${pal.lip}" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
  <path d="${p}" fill="url(#${g})" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
  <g clip-path="url(#${cl})">
   <ellipse cx="${cx}" cy="${cy + r * 0.95}" rx="${r * 1.1}" ry="${r * 0.5}" fill="${pal.bot}" opacity="0.7"/>
   <ellipse cx="${cx - r * 0.38}" cy="${cy - r * 0.35}" rx="${r * 0.22}" ry="${r * 0.36}" transform="rotate(25 ${cx - r * 0.38} ${cy - r * 0.35})" fill="#fff" opacity="0.75"/>
   <circle cx="${cx - r * 0.12}" cy="${cy - r * 0.85}" r="${r * 0.08}" fill="#fff" opacity="0.8"/>
  </g>`,
    `<radialGradient id="${g}" cx="0.38" cy="0.42" r="0.75"><stop offset="0" stop-color="${pal.top}"/><stop offset="0.5" stop-color="${pal.mid}"/><stop offset="1" stop-color="${pal.bot}"/></radialGradient><clipPath id="${cl}"><path d="${p}"/></clipPath>`);
}

// Level shield badge (team color).
function shield(w, h, pal) {
  const o = 4;
  const sp = (dy) => `M${w / 2},${h - 4 + dy} C${w * 0.2},${h * 0.8 + dy} ${o},${h * 0.55 + dy} ${o},${h * 0.3 + dy} V${o + 6 + dy} Q${o},${o + dy} ${o + 6},${o + dy} H${w - o - 6} Q${w - o},${o + dy} ${w - o},${o + 6 + dy} V${h * 0.3 + dy} C${w - o},${h * 0.55 + dy} ${w * 0.8},${h * 0.8 + dy} ${w / 2},${h - 4 + dy}Z`;
  const g = id('g'), cl = id('c');
  return svg(w, h, `
  <path d="${sp(0)}" transform="translate(0,3)" fill="${pal.lip}" stroke="${INK}" stroke-width="${o}" stroke-linejoin="round"/>
  <path d="${sp(0)}" fill="url(#${g})" stroke="${INK}" stroke-width="${o}" stroke-linejoin="round"/>
  <g clip-path="url(#${cl})"><rect x="0" y="0" width="${w}" height="${h * 0.42}" fill="#fff" opacity="0.18"/></g>
  <path d="${sp(0)}" transform="translate(${w * 0.09},${h * 0.07}) scale(0.82)" fill="none" stroke="${pal.rim}" stroke-width="2.5" opacity="0.8"/>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]) + `<clipPath id="${cl}"><path d="${sp(0)}"/></clipPath>`);
}

// HP bar track (9-slice) and fill (9-slice).
function barTrack(w, h) {
  const g = id('g');
  return svg(w, h, `
  <path d="${rr(2, 2, w - 4, h - 4, 5)}" fill="url(#${g})" stroke="${INK}" stroke-width="4"/>
  <path d="${rr(4, 4, w - 8, 4, 2)}" fill="#000" opacity="0.35"/>`,
    grad(g, [[0, '#1b1838'], [1, '#2f2a55']]));
}
function barFill(w, h, pal) {
  const g = id('g');
  return svg(w, h, `
  <rect x="0" y="0" width="${w}" height="${h}" rx="3" fill="url(#${g})"/>
  <rect x="2" y="1.5" width="${w - 4}" height="${h * 0.28}" rx="2" fill="#fff" opacity="0.45"/>
  <rect x="0" y="${h * 0.7}" width="${w}" height="${h * 0.3}" rx="2" fill="${pal.bot}" opacity="0.6"/>`,
    grad(g, [[0, pal.top], [0.35, pal.mid], [1, pal.bot]]));
}

// Dark translucent HUD box (timer), 9-slice.
function hudBox(w, h) {
  const g = id('g');
  return svg(w, h, `
  <path d="${rr(2, 2, w - 4, h - 4, 16)}" fill="url(#${g})" stroke="#0b0a1c" stroke-opacity="0.85" stroke-width="3"/>
  <path d="${rr(5, 5, w - 10, h - 10, 13)}" fill="none" stroke="#fff" stroke-opacity="0.12" stroke-width="2" stroke-dasharray="${w * 1.2} 9999"/>`,
    grad(g, [[0, '#2a2650', 0.82], [1, '#120f28', 0.82]]));
}

// Tray panel (9-slice) with subtle swirl pattern.
function tray(w, h) {
  const g = id('g'), pat = id('p'), cl = id('c');
  const r = 30;
  return svg(w, h, `
  <path d="${rrTop(3, 3, w - 6, h, r)}" fill="url(#${g})" stroke="${INK}" stroke-width="6"/>
  <g clip-path="url(#${cl})">
   <rect width="${w}" height="${h}" fill="url(#${pat})"/>
   <path d="${rrTop(8, 8, w - 16, h, r - 5)}" fill="none" stroke="#c4c6ff" stroke-width="4" opacity="0.9"/>
   <rect x="0" y="${h - 60}" width="${w}" height="60" fill="#1d1970" opacity="0.5"/>
  </g>`,
    grad(g, [[0, '#6c70ff'], [0.25, '#4c49dc'], [1, '#2d2a9a']]) +
    `<pattern id="${pat}" width="40" height="40" patternUnits="userSpaceOnUse" patternTransform="rotate(30)"><rect width="20" height="40" fill="#fff" opacity="0.045"/></pattern>` +
    `<clipPath id="${cl}"><path d="${rrTop(3, 3, w - 6, h, r)}"/></clipPath>`);
}

// Aura bar track with 10 segments + fill.
function auraTrack(w, h) {
  const g = id('g');
  let segs = '';
  for (let i = 1; i < 10; i++) {
    const sx = 6 + ((w - 12) * i) / 10;
    segs += `<rect x="${sx - 1.5}" y="7" width="3" height="${h - 14}" fill="#000" opacity="0.35"/><rect x="${sx + 1.5}" y="7" width="1.5" height="${h - 14}" fill="#fff" opacity="0.07"/>`;
  }
  return svg(w, h, `
  <path d="${rr(2, 2, w - 4, h - 4, 12)}" fill="url(#${g})" stroke="${INK}" stroke-width="4"/>
  <path d="${rr(5, 5, w - 10, 7, 4)}" fill="#000" opacity="0.35"/>${segs}`,
    grad(g, [[0, '#1a0f33'], [1, '#33205e']]));
}
function auraFill(w, h) {
  const g = id('g');
  return svg(w, h, `
  <rect x="0" y="0" width="${w}" height="${h}" rx="8" fill="url(#${g})"/>
  <rect x="4" y="3" width="${w - 8}" height="${h * 0.3}" rx="4" fill="#fff" opacity="0.5"/>
  <rect x="0" y="${h * 0.68}" width="${w}" height="${h * 0.32}" rx="6" fill="#8a12c4" opacity="0.55"/>`,
    grad(g, [[0, '#ffb0ff'], [0.4, '#f25cff'], [1, '#b42ae8']]));
}

// Aura track without segment lines (lines are drawn in code so they stay exactly 1/10 apart).
function auraTrackPlain(w, h) {
  const g = id('g');
  return svg(w, h, `
  <path d="${rr(2, 2, w - 4, h - 4, 12)}" fill="url(#${g})" stroke="${INK}" stroke-width="4"/>
  <path d="${rr(5, 5, w - 10, 7, 4)}" fill="#000" opacity="0.35"/>`,
    grad(g, [[0, '#1a0f33'], [1, '#33205e']]));
}

// Soft dark shadow blob (9-slice) for under cards.
function softShadow(w, h) {
  const f = id('f');
  return svg(w, h, `<rect x="12" y="12" width="${w - 24}" height="${h - 24}" rx="10" fill="#0b0920" opacity="0.55" filter="url(#${f})"/>`,
    `<filter id="${f}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter>`);
}

// Crown (on/off) icon.
function crown(w, h, on) {
  const pal = on ? PAL.gold : { top: '#6d6a96', mid: '#4d4a78', bot: '#38355e', lip: '#1d1b3a', rim: '#8e8bb8' };
  const g = id('g');
  const P = (dy) => `M${w * 0.1},${h * 0.32 + dy} L${w * 0.3},${h * 0.55 + dy} L${w * 0.5},${h * 0.18 + dy} L${w * 0.7},${h * 0.55 + dy} L${w * 0.9},${h * 0.32 + dy} L${w * 0.84},${h * 0.86 + dy} Q${w * 0.5},${h * 0.94 + dy} ${w * 0.16},${h * 0.86 + dy}Z`;
  const ball = (cx, cy) => `<circle cx="${cx}" cy="${cy}" r="${w * 0.07}" fill="${pal.top}" stroke="${INK}" stroke-width="3.5"/>`;
  return svg(w, h, `
  <path d="${P(3)}" fill="${pal.lip}" stroke="${INK}" stroke-width="4.5" stroke-linejoin="round"/>
  <path d="${P(0)}" fill="url(#${g})" stroke="${INK}" stroke-width="4.5" stroke-linejoin="round"/>
  ${ball(w * 0.1, h * 0.27)}${ball(w * 0.5, h * 0.12)}${ball(w * 0.9, h * 0.27)}
  <path d="M${w * 0.2},${h * 0.7} Q${w * 0.5},${h * 0.62} ${w * 0.8},${h * 0.7}" stroke="${pal.lip}" stroke-width="3" fill="none" opacity="0.6"/>
  ${on ? `<circle cx="${w * 0.5}" cy="${h * 0.66}" r="${w * 0.06}" fill="#ff4a6e" stroke="${INK}" stroke-width="2.5"/>` : ''}
  <path d="M${w * 0.2},${h * 0.4} L${w * 0.3},${h * 0.5}" stroke="#fff" stroke-width="3" opacity="0.6" stroke-linecap="round"/>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]));
}

// Round badge (x2 etc.)
function orb(w, h, pal) {
  const g = id('g'), cl = id('c'), r = w / 2 - 4;
  return svg(w, h, `
  <circle cx="${w / 2}" cy="${h / 2 + 3}" r="${r}" fill="${pal.lip}" stroke="${INK}" stroke-width="5"/>
  <circle cx="${w / 2}" cy="${h / 2}" r="${r}" fill="url(#${g})" stroke="${INK}" stroke-width="5"/>
  <g clip-path="url(#${cl})"><ellipse cx="${w * 0.42}" cy="${h * 0.26}" rx="${r * 0.6}" ry="${r * 0.3}" fill="#fff" opacity="0.35"/></g>
  <circle cx="${w / 2}" cy="${h / 2}" r="${r - 4}" fill="none" stroke="${pal.rim}" stroke-width="2.5" opacity="0.7" stroke-dasharray="${r * 3} 999" transform="rotate(170 ${w / 2} ${h / 2})"/>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]) + `<clipPath id="${cl}"><circle cx="${w / 2}" cy="${h / 2}" r="${r}"/></clipPath>`);
}

// Chunky button (9-slice)
function button(w, h, pal) {
  const s = slab(w, h, 18, pal, { lip: 8, outline: 5 });
  return svg(w, h, s.body, s.defs);
}

// Trophy icon
function trophy(w, h) {
  const pal = PAL.gold, g = id('g');
  return svg(w, h, `
  <path d="M${w * 0.22},${h * 0.1} H${w * 0.78} V${h * 0.38} Q${w * 0.78},${h * 0.66} ${w * 0.5},${h * 0.66} Q${w * 0.22},${h * 0.66} ${w * 0.22},${h * 0.38}Z" fill="url(#${g})" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
  <path d="M${w * 0.22},${h * 0.18} Q${w * 0.04},${h * 0.18} ${w * 0.08},${h * 0.34} Q${w * 0.12},${h * 0.48} ${w * 0.26},${h * 0.5}" fill="none" stroke="${INK}" stroke-width="7"/>
  <path d="M${w * 0.22},${h * 0.18} Q${w * 0.04},${h * 0.18} ${w * 0.08},${h * 0.34} Q${w * 0.12},${h * 0.48} ${w * 0.26},${h * 0.5}" fill="none" stroke="${pal.mid}" stroke-width="3"/>
  <path d="M${w * 0.78},${h * 0.18} Q${w * 0.96},${h * 0.18} ${w * 0.92},${h * 0.34} Q${w * 0.88},${h * 0.48} ${w * 0.74},${h * 0.5}" fill="none" stroke="${INK}" stroke-width="7"/>
  <path d="M${w * 0.78},${h * 0.18} Q${w * 0.96},${h * 0.18} ${w * 0.92},${h * 0.34} Q${w * 0.88},${h * 0.48} ${w * 0.74},${h * 0.5}" fill="none" stroke="${pal.mid}" stroke-width="3"/>
  <rect x="${w * 0.42}" y="${h * 0.64}" width="${w * 0.16}" height="${h * 0.14}" fill="${pal.bot}" stroke="${INK}" stroke-width="3.5"/>
  <path d="${rr(w * 0.26, h * 0.76, w * 0.48, h * 0.18, 4)}" fill="url(#${g})" stroke="${INK}" stroke-width="4"/>
  <path d="M${w * 0.32},${h * 0.18} V${h * 0.4}" stroke="#fff" stroke-width="4" opacity="0.6" stroke-linecap="round"/>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]));
}


// ======================= v2 (na diep onderzoek) =======================
// Panelen, kaarten en balken: vlak en strak. Dikke randen en "lip" alleen op kleine iconen (druppels, schildjes).
const INK_RED = '#2a0614', INK_BLUE = '#061a3a', INK_CARD = '#1b1730';

// Kaartlijst: dunne donkere rand (6 px), hoek 10, plaatje vult de kaart. 9-slice.
function cardFrame2(w, h) {
  const m = id('m');
  const o = 6, r = 10;
  const win = rr(o, o, w - 2 * o, h - 2 * o, r - 4);
  return svg(w, h, `
  <mask id="${m}"><rect width="${w}" height="${h}" fill="#fff"/><path d="${win}" fill="#000"/></mask>
  <path d="${rr(0.5, 0.5, w - 1, h - 1, r)}" fill="${INK_CARD}" mask="url(#${m})"/>
  <path d="${rr(o + 0.75, o + 0.75, w - 2 * o - 1.5, h - 2 * o - 1.5, r - 4)}" fill="none" stroke="#fff" stroke-opacity="0.22" stroke-width="1.5"/>`);
}
// Zachte donkere hoeken over het kaartplaatje (9-slice).
function cardVignette(w, h) {
  const g = id('g');
  return svg(w, h, `<rect width="${w}" height="${h}" rx="6" fill="url(#${g})"/>`,
    `<radialGradient id="${g}" cx="0.5" cy="0.45" r="0.75"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.35"/></radialGradient>`);
}
// Witte gloed rond de gekozen kaart (9-slice): 9 px rand + zachte gloed.
function cardHalo(w, h) {
  const f = id('f');
  const pad = 14;
  return svg(w, h, `
  <path d="${rr(pad - 4, pad - 4, w - 2 * pad + 8, h - 2 * pad + 8, 16)}" fill="none" stroke="#e8e6ff" stroke-width="12" opacity="0.5" filter="url(#${f})"/>
  <path d="${rr(pad - 4.5, pad - 4.5, w - 2 * pad + 9, h - 2 * pad + 9, 15)}" fill="none" stroke="#f4f2ff" stroke-width="9" opacity="0.95"/>`,
    `<filter id="${f}" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="5"/></filter>`);
}
// Zeldzaamheidsstreepje (4 px) bovenop de kaart.
function rarityStrip(w, h, top, bot) {
  const g = id('g');
  return svg(w, h, `<rect width="${w}" height="${h}" rx="2" fill="url(#${g})"/>`, grad(g, [[0, top], [1, bot]], 1, 0));
}

// Bak: vlak, verzadigd, harde lichte bovenband; alleen linksboven rond, rechts recht tegen de rand.
function tray2(w, h) {
  const r = 24;
  const shape = `M0,${r} A${r},${r} 0 0 1 ${r},0 H${w} V${h} H0 Z`;
  const g = id('g');
  return svg(w, h, `
  <path d="${shape}" fill="url(#${g})"/>
  <path d="M0,${r} A${r},${r} 0 0 1 ${r},0 H${w} V12 H6 Q0,12 0,${r}Z" fill="#7d7cff"/>
  <rect x="0" y="12" width="${w}" height="3" fill="#2b2794" opacity="0.6"/>`,
    grad(g, [[0, '#4d48e6'], [0.55, '#433ed4'], [1, '#2e2a9e']]));
}
// Verzonken vak achter de kaarten (9-slice).
function well(w, h) {
  return svg(w, h, `
  <path d="${rr(0, 0, w, h, 12)}" fill="#15113f"/>
  <path d="${rr(0, 0, w, 10, 6)}" fill="#000" opacity="0.35"/>
  <path d="${rr(1, 1, w - 2, h - 2, 11)}" fill="none" stroke="#fff" stroke-opacity="0.08" stroke-width="2" stroke-dasharray="0 ${w * 1.6} 9999"/>`);
}

// Druppel v2: bijna rond met een kort puntje.
function drop2(w, h, pal = PAL.aura, ink = INK) {
  const r = w * 0.43, cx = w / 2, cy = h - r - 5;
  const tip = 3;
  const p = (dy) => `M${cx},${tip + dy} C${cx + r * 0.25},${cy - r * 1.05 + dy} ${cx + r},${cy - r * 0.6 + dy} ${cx + r},${cy + dy} A${r},${r} 0 1 1 ${cx - r},${cy + dy} C${cx - r},${cy - r * 0.6 + dy} ${cx - r * 0.25},${cy - r * 1.05 + dy} ${cx},${tip + dy}Z`;
  const g = id('g'), cl = id('c');
  const sw = Math.max(3, w * 0.07);
  return svg(w, h, `
  <path d="${p(3)}" fill="${pal.lip}" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round"/>
  <path d="${p(0)}" fill="url(#${g})" stroke="${ink}" stroke-width="${sw}" stroke-linejoin="round"/>
  <g clip-path="url(#${cl})">
   <ellipse cx="${cx}" cy="${cy + r * 1.0}" rx="${r * 1.2}" ry="${r * 0.45}" fill="${pal.bot}" opacity="0.8"/>
   <ellipse cx="${cx - r * 0.42}" cy="${cy - r * 0.3}" rx="${r * 0.2}" ry="${r * 0.34}" transform="rotate(25 ${cx - r * 0.42} ${cy - r * 0.3})" fill="#fff" opacity="0.8"/>
  </g>`,
    `<radialGradient id="${g}" cx="0.4" cy="0.45" r="0.7"><stop offset="0" stop-color="${pal.top}"/><stop offset="0.55" stop-color="${pal.mid}"/><stop offset="1" stop-color="${pal.bot}"/></radialGradient><clipPath id="${cl}"><path d="${p(0)}"/></clipPath>`);
}
const PAL_GREY = { top: '#d0d0d0', mid: '#9a9a9a', bot: '#6e6e6e', lip: '#4a4a4a', rim: '#eee' };

// HP-balk v2: 2 px getinte rand, harde lichte streep bovenin (1/3), verzadigde vulling.
function barTrack2(w, h, ink) {
  return svg(w, h, `<path d="${rr(1, 1, w - 2, h - 2, 4)}" fill="#1a1426" fill-opacity="0.85" stroke="${ink}" stroke-width="2"/>
  <rect x="3" y="3" width="${w - 6}" height="3" fill="#000" opacity="0.35"/>`);
}
function barFill2(w, h, light, mid, edge) {
  return svg(w, h, `<rect width="${w}" height="${h}" rx="2" fill="${mid}"/>
  <rect width="${w}" height="${Math.round(h * 0.36)}" rx="2" fill="${light}"/>
  <rect y="${h - 2}" width="${w}" height="2" fill="${edge}"/>`);
}
// Levelschildje v2 (2.5 px rand), getekend op 2x.
function shield2(w, h, pal, ink) {
  const o = w * 0.08;
  const sp = `M${w / 2},${h - o} C${w * 0.22},${h * 0.82} ${o},${h * 0.58} ${o},${h * 0.32} V${o + w * 0.12} Q${o},${o} ${o + w * 0.12},${o} H${w - o - w * 0.12} Q${w - o},${o} ${w - o},${o + w * 0.12} V${h * 0.32} C${w - o},${h * 0.58} ${w * 0.78},${h * 0.82} ${w / 2},${h - o}Z`;
  const g = id('g'), cl = id('c');
  return svg(w, h, `
  <path d="${sp}" fill="url(#${g})" stroke="${ink}" stroke-width="${w * 0.08}" stroke-linejoin="round"/>
  <g clip-path="url(#${cl})"><rect x="0" y="0" width="${w}" height="${h * 0.38}" fill="#fff" opacity="0.22"/></g>`,
    grad(g, [[0, pal.top], [0.5, pal.mid], [1, pal.bot]]) + `<clipPath id="${cl}"><path d="${sp}"/></clipPath>`);
}

// Klokvak: tegen de rand rechtsboven, alleen linksonder rond, zwart 62%, geen rand.
function timerBox(w, h) {
  const r = 18;
  return svg(w, h, `<path d="M0,0 H${w} V${h} H${r} A${r},${r} 0 0 1 0,${h - r} Z" fill="#000" fill-opacity="0.62"/>`);
}
// Aura-balk v2: donker spoor (9-slice) en vulling met harde tweekleur (9-slice).
function auraTrack2(w, h) {
  return svg(w, h, `<path d="${rr(1.5, 1.5, w - 3, h - 3, 10)}" fill="#0f0b2e" stroke="#08061c" stroke-width="3"/>
  <rect x="5" y="4" width="${w - 10}" height="5" rx="2" fill="#000" opacity="0.4"/>`);
}
function auraFill2(w, h) {
  return svg(w, h, `<rect width="${w}" height="${h}" rx="7" fill="#d21ee0"/>
  <rect width="${w}" height="${Math.round(h * 0.4)}" rx="5" fill="#f08cf5"/>
  <rect y="${h - 3}" width="${w}" height="3" rx="1" fill="#8e0f9e"/>`);
}
if (typeof module !== 'undefined') {
  module.exports = { PAL, INK, svg, rr, cardFrame, cardBack, auraDrop, shield, barTrack, barFill, hudBox, tray, auraTrack, auraFill, crown, orb, button, trophy, auraTrackPlain, softShadow, INK_RED, INK_BLUE, INK_CARD, cardFrame2, cardVignette, cardHalo, rarityStrip, tray2, well, drop2, PAL_GREY, barTrack2, barFill2, shield2, timerBox, auraTrack2, auraFill2 };
}
