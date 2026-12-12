// Emote-gezichtjes in anime-stijl (chibi): grote glanzende ogen, blosjes, expressieve monden en
// typische anime-tekens (boos-kruisje, zweetdruppel, tranenstroompjes, sterogen).
// Eén eigen figuurtje ("Aura-kid", paars haar in de kleur van de Aura) zodat alle emotes één set zijn.
// Elke functie geeft een SVG van S x S pixels. Zelfde regels als kit.js: getinte donkere rand (#14112e),
// licht van boven, geen puur zwart.
const K = require('./kit.js');

const S = 240;
const INK = K.INK;
const SKIN = { light: '#fff1e6', mid: '#ffd9c2', shade: '#f2b29a' };
const HAIR = { top: '#d98bff', mid: '#a64dff', bot: '#6a1fc9', shine: '#f3d2ff' };
let uid = 0;
const nid = (p) => `${p}e${++uid}`;

// --- Hoofd en haar ---------------------------------------------------------------------------
const HEAD = 'M120,50 C176,50 204,86 204,128 C204,178 168,214 120,214 C72,214 36,178 36,128 C36,86 64,50 120,50Z';

function hairBack() {
  return `<path d="M30,128 C24,70 66,28 120,28 C174,28 216,70 210,128 C214,160 206,186 194,198 L182,150 L58,150 L46,198 C34,186 26,160 30,128Z" fill="${HAIR.bot}" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>`;
}
function hairFront(g) {
  // Pony met scherpe punten (typisch anime), plus twee plukken opzij.
  const bangs = 'M34,118 C30,64 70,30 120,30 C170,30 210,64 206,118 L194,100 L186,114 L170,86 L158,106 L142,78 L127,102 L112,76 L98,104 L84,84 L72,112 L60,96 L48,116 Z';
  const ahoge = 'M118,34 C110,14 128,4 142,10 C130,12 124,20 126,34Z';
  return `<path d="${ahoge}" fill="url(#${g})" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>
  <path d="${bangs}" fill="url(#${g})" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>
  <path d="M70,54 C88,42 108,40 124,42" fill="none" stroke="${HAIR.shine}" stroke-width="7" stroke-linecap="round" opacity="0.9"/>
  <path d="M138,44 C146,45 152,47 157,50" fill="none" stroke="${HAIR.shine}" stroke-width="6" stroke-linecap="round" opacity="0.75"/>
  <path d="M40,120 C36,150 42,176 50,192 L60,152Z" fill="url(#${g})" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>
  <path d="M200,120 C204,150 198,176 190,192 L180,152Z" fill="url(#${g})" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>`;
}
function head(g, tint) {
  const cl = nid('hc');
  return {
    defs: `<clipPath id="${cl}"><path d="${HEAD}"/></clipPath>`,
    body: `<path d="${HEAD}" fill="url(#${g})" stroke="${INK}" stroke-width="7"/>
    <g clip-path="url(#${cl})">
      <path d="M36,104 C70,128 170,128 204,104 L204,40 L36,40Z" fill="${SKIN.shade}" opacity="0.55"/>
      ${tint ? `<rect x="30" y="40" width="180" height="${tint.h}" fill="${tint.color}" opacity="${tint.a}"/>` : ''}
    </g>`,
  };
}

// --- Ogen ------------------------------------------------------------------------------------
const EYE_L = 84, EYE_R = 156, EYE_Y = 146;

function openEye(cx, cy, o = {}) {
  const g = nid('ir');
  const w = o.w ?? 22, h = o.h ?? 30, look = o.look ?? 0;
  const iris = o.iris ?? ['#ffb3ff', '#b84dff', '#3f0f80'];
  const defs = `<linearGradient id="${g}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${iris[2]}"/><stop offset="0.55" stop-color="${iris[1]}"/><stop offset="1" stop-color="${iris[0]}"/></linearGradient>`;
  const ix = cx + look;
  const body = `
  <ellipse cx="${cx}" cy="${cy}" rx="${w}" ry="${h}" fill="#fff" stroke="${INK}" stroke-width="5"/>
  <ellipse cx="${ix}" cy="${cy + 3}" rx="${w * 0.78}" ry="${h * 0.84}" fill="url(#${g})"/>
  <ellipse cx="${ix}" cy="${cy + 5}" rx="${w * 0.36}" ry="${h * 0.4}" fill="#1e0b3d"/>
  <circle cx="${ix - w * 0.32}" cy="${cy - h * 0.32}" r="${w * 0.34}" fill="#fff"/>
  <circle cx="${ix + w * 0.38}" cy="${cy + h * 0.42}" r="${w * 0.15}" fill="#fff" opacity="0.9"/>
  <path d="M${cx - w - 5},${cy - h * 0.55} Q${cx},${cy - h - 12} ${cx + w + 5},${cy - h * 0.62}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>
  ${o.lashOut !== false ? `<path d="M${cx + (cx < 120 ? -w - 3 : w + 3)},${cy - h * 0.58} l${cx < 120 ? -8 : 8},-6" stroke="${INK}" stroke-width="6" stroke-linecap="round"/>` : ''}`;
  return { defs, body };
}
function eyes(fn) {
  const a = fn(EYE_L, EYE_Y, 'L'), b = fn(EYE_R, EYE_Y, 'R');
  return { defs: (a.defs || '') + (b.defs || ''), body: a.body + b.body };
}
const happyArc = (cx, cy) => ({ body: `<path d="M${cx - 20},${cy + 6} Q${cx},${cy - 22} ${cx + 20},${cy + 6}" fill="none" stroke="${INK}" stroke-width="9" stroke-linecap="round"/>` });
const squeeze = (cx, cy, side) => {
  const d = side === 'L' ? 1 : -1;
  return { body: `<path d="M${cx - 18 * d},${cy - 14} L${cx + 14 * d},${cy} L${cx - 18 * d},${cy + 14}" fill="none" stroke="${INK}" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>` };
};
function star(cx, cy, r, fill) {
  let d = '';
  for (let i = 0; i < 10; i++) {
    const a = -Math.PI / 2 + (i * Math.PI) / 5, rr = i % 2 === 0 ? r : r * 0.45;
    d += `${i ? 'L' : 'M'}${(cx + Math.cos(a) * rr).toFixed(1)},${(cy + Math.sin(a) * rr).toFixed(1)}`;
  }
  return `<path d="${d}Z" fill="${fill}" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>`;
}
function heart(cx, cy, s, fill, stroke = 5) {
  return `<path d="M${cx},${cy + s * 0.9} C${cx - s * 1.4},${cy} ${cx - s},${cy - s} ${cx},${cy - s * 0.35} C${cx + s},${cy - s} ${cx + s * 1.4},${cy} ${cx},${cy + s * 0.9}Z" fill="${fill}" stroke="${INK}" stroke-width="${stroke}" stroke-linejoin="round"/>`;
}

// --- Extra's ---------------------------------------------------------------------------------
const blush = (a = 0.75) =>
  `<ellipse cx="62" cy="178" rx="17" ry="9" fill="#ff7fa8" opacity="${a}"/><ellipse cx="178" cy="178" rx="17" ry="9" fill="#ff7fa8" opacity="${a}"/>
  <path d="M54,176 l6,-6 M62,177 l6,-6 M170,176 l6,-6 M178,177 l6,-6" stroke="#ff4f86" stroke-width="3" stroke-linecap="round" opacity="${a}"/>`;
const brows = (l, r) =>
  `<path d="${l}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/><path d="${r}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>`;
function vein(cx, cy, s = 1) {
  // Het anime "boos-kruisje": vier gebogen hoekjes.
  const p = (rot) => `<path transform="rotate(${rot} ${cx} ${cy})" d="M${cx - 4 * s},${cy - 22 * s} Q${cx - 6 * s},${cy - 6 * s} ${cx - 22 * s},${cy - 4 * s}" fill="none" stroke="#e8173f" stroke-width="${9 * s}" stroke-linecap="round"/>`;
  const q = (rot) => `<path transform="rotate(${rot} ${cx} ${cy})" d="M${cx - 4 * s},${cy - 22 * s} Q${cx - 6 * s},${cy - 6 * s} ${cx - 22 * s},${cy - 4 * s}" fill="none" stroke="${INK}" stroke-width="${15 * s}" stroke-linecap="round"/>`;
  return [0, 90, 180, 270].map(q).join('') + [0, 90, 180, 270].map(p).join('');
}
function sweat(cx, cy, s = 1) {
  return `<path d="M${cx},${cy - 22 * s} C${cx + 14 * s},${cy - 2 * s} ${cx + 14 * s},${cy + 14 * s} ${cx},${cy + 14 * s} C${cx - 14 * s},${cy + 14 * s} ${cx - 14 * s},${cy - 2 * s} ${cx},${cy - 22 * s}Z" fill="#8fe0ff" stroke="${INK}" stroke-width="5"/>
  <ellipse cx="${cx - 4 * s}" cy="${cy + 2 * s}" rx="${3 * s}" ry="${6 * s}" fill="#fff"/>`;
}
function tearStream(x, top, len) {
  return `<path d="M${x - 9},${top} C${x - 12},${top + len * 0.5} ${x - 6},${top + len} ${x},${top + len + 6} C${x + 6},${top + len} ${x + 12},${top + len * 0.5} ${x + 9},${top}Z" fill="#7fd6ff" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
  <path d="M${x - 2},${top + 8} V${top + len * 0.7}" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity="0.85"/>`;
}
function sparkle(cx, cy, r, color = '#fff6a8') {
  return `<path d="M${cx},${cy - r} Q${cx + r * 0.18},${cy - r * 0.18} ${cx + r},${cy} Q${cx + r * 0.18},${cy + r * 0.18} ${cx},${cy + r} Q${cx - r * 0.18},${cy + r * 0.18} ${cx - r},${cy} Q${cx - r * 0.18},${cy - r * 0.18} ${cx},${cy - r}Z" fill="${color}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>`;
}
function thumb(x, y, s = 1) {
  // Vuistje met duim omhoog.
  return `<g transform="translate(${x} ${y}) scale(${s})">
  <path d="M8,26 C4,8 14,-4 24,0 C30,2 30,12 28,22 L46,22 C56,22 58,32 52,36 C58,40 56,48 50,50 C54,54 52,62 44,64 L12,64 C4,64 0,58 0,50 L0,34 C0,28 4,26 8,26Z" fill="${SKIN.mid}" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>
  <path d="M28,36 H50 M28,50 H48" stroke="${INK}" stroke-width="4" stroke-linecap="round" opacity="0.7"/>
  <path d="M12,10 C14,4 20,2 23,4" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity="0.8" fill="none"/>
  </g>`;
}
function word(text, x, y, size, fill, rot = 0) {
  return `<g transform="rotate(${rot} ${x} ${y})"><text x="${x}" y="${y}" font-family="Lilita" font-size="${size}" text-anchor="middle" fill="${fill}" stroke="${INK}" stroke-width="${size * 0.22}" stroke-linejoin="round" paint-order="stroke">${text}</text></g>`;
}
function flame(cx, base, h) {
  return `<path d="M${cx},${base - h} C${cx + h * 0.15},${base - h * 0.6} ${cx + h * 0.45},${base - h * 0.55} ${cx + h * 0.35},${base - h * 0.15} C${cx + h * 0.3},${base} ${cx - h * 0.3},${base} ${cx - h * 0.35},${base - h * 0.15} C${cx - h * 0.45},${base - h * 0.5} ${cx - h * 0.1},${base - h * 0.55} ${cx},${base - h}Z" fill="#ff7a1a" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
  <path d="M${cx},${base - h * 0.62} C${cx + h * 0.2},${base - h * 0.35} ${cx + h * 0.18},${base - h * 0.08} ${cx},${base - h * 0.06} C${cx - h * 0.18},${base - h * 0.08} ${cx - h * 0.2},${base - h * 0.3} ${cx},${base - h * 0.62}Z" fill="#ffe14a"/>`;
}

// --- Monden ----------------------------------------------------------------------------------
const M = {
  smile: `<path d="M106,186 Q120,198 134,186" fill="none" stroke="${INK}" stroke-width="7" stroke-linecap="round"/>`,
  grin: `<path d="M98,180 Q120,214 142,180 Z" fill="#8a1d3a" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>
    <path d="M108,196 Q120,208 132,196 Q120,190 108,196Z" fill="#ff7c92"/><path d="M101,181 H139" stroke="#fff" stroke-width="5" stroke-linecap="round"/>`,
  laugh: `<path d="M88,174 Q120,232 152,174 Q120,182 88,174Z" fill="#8a1d3a" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>
    <path d="M104,204 Q120,222 136,204 Q120,194 104,204Z" fill="#ff7c92"/>`,
  wail: `<path d="M92,196 C96,168 144,168 148,196 Q134,190 120,196 Q106,190 92,196Z" fill="#8a1d3a" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>
    <path d="M104,192 Q120,182 136,192" fill="none" stroke="#ff7c92" stroke-width="6" stroke-linecap="round"/>`,
  shout: `<path d="M96,200 L104,176 Q120,168 136,176 L144,200 Q120,192 96,200Z" fill="#8a1d3a" stroke="${INK}" stroke-width="7" stroke-linejoin="round"/>
    <path d="M104,178 L108,186 L114,176 L120,186 L126,176 L132,186 L136,178" fill="#fff" stroke="${INK}" stroke-width="2" stroke-linejoin="round"/>`,
  o: `<ellipse cx="120" cy="190" rx="12" ry="16" fill="#8a1d3a" stroke="${INK}" stroke-width="6"/><ellipse cx="120" cy="196" rx="6" ry="5" fill="#ff7c92"/>`,
  tongue: `<path d="M102,184 Q120,196 138,184" fill="none" stroke="${INK}" stroke-width="7" stroke-linecap="round"/>
    <path d="M122,190 C122,208 140,210 140,194 L138,186Z" fill="#ff6b8a" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/><path d="M131,192 V201" stroke="#c43a5c" stroke-width="3" stroke-linecap="round"/>`,
  cat: `<path d="M100,184 Q110,196 120,186 Q130,196 140,184" fill="none" stroke="${INK}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>`,
  smug: `<path d="M104,190 Q126,196 140,180" fill="none" stroke="${INK}" stroke-width="7" stroke-linecap="round"/>`,
  wobble: `<path d="M102,192 q6,-8 12,0 q6,8 12,0 q6,-8 12,0" fill="none" stroke="${INK}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>`,
  flat: `<path d="M110,190 H130" stroke="${INK}" stroke-width="7" stroke-linecap="round"/>`,
};

// --- Samenstellen ----------------------------------------------------------------------------
function face(parts) {
  const hg = nid('hair'), sg = nid('skin');
  const defs =
    `<linearGradient id="${hg}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${HAIR.top}"/><stop offset="0.5" stop-color="${HAIR.mid}"/><stop offset="1" stop-color="${HAIR.bot}"/></linearGradient>` +
    `<radialGradient id="${sg}" cx="0.45" cy="0.4" r="0.7"><stop offset="0" stop-color="${SKIN.light}"/><stop offset="0.7" stop-color="${SKIN.mid}"/><stop offset="1" stop-color="${SKIN.shade}"/></radialGradient>`;
  const h = head(sg, parts.tint);
  const e = parts.eyes || { body: '', defs: '' };
  const body = `
  ${parts.behind || ''}
  ${hairBack()}
  ${h.body}
  ${parts.blush === false ? '' : blush(parts.blushA)}
  ${e.body}
  ${parts.brows || ''}
  ${parts.mouth || ''}
  ${hairFront(hg)}
  ${parts.front || ''}`;
  return K.svg(S, S, body, defs + h.defs + (e.defs || ''));
}

const EMOTES = {
  thumbsUp: () => face({
    eyes: { ...(() => { const a = openEye(EYE_L, EYE_Y); return { defs: a.defs, body: a.body + happyArc(EYE_R, EYE_Y + 2).body }; })() },
    brows: brows('M66,108 Q82,100 98,106', 'M142,104 Q158,98 174,104'),
    mouth: M.grin,
    front: thumb(162, 160, 1.15) + sparkle(36, 46, 14),
  }),
  angry: () => face({
    tint: { color: '#ff2b4a', h: 70, a: 0.28 },
    eyes: eyes((cx, cy, s) => {
      const e = openEye(cx, cy + 4, { h: 22, w: 20, lashOut: false, iris: ['#ff9aa8', '#e8173f', '#5a0418'] });
      const lid = s === 'L' ? `M${cx - 30},${cy - 26} L${cx + 26},${cy - 2} L${cx + 26},${cy - 40} L${cx - 30},${cy - 40}Z` : `M${cx + 30},${cy - 26} L${cx - 26},${cy - 2} L${cx - 26},${cy - 40} L${cx + 30},${cy - 40}Z`;
      return { defs: e.defs, body: e.body + `<path d="${lid}" fill="${SKIN.mid}"/>` };
    }),
    brows: brows('M60,112 L104,134', 'M180,112 L136,134'),
    mouth: M.shout,
    front: vein(186, 66, 0.9),
    blushA: 0.4,
  }),
  laughing: () => face({
    eyes: eyes(squeeze),
    brows: brows('M66,112 Q82,104 98,112', 'M142,112 Q158,104 174,112'),
    mouth: M.laugh,
    front: tearStream(52, 138, 22) + tearStream(188, 138, 22) + word('HA', 206, 76, 40, '#ffe14a', 14) + word('HA', 34, 64, 30, '#ffe14a', -14),
  }),
  crying: () => face({
    eyes: eyes((cx, cy) => {
      const e = openEye(cx, cy, { h: 26, iris: ['#bfe8ff', '#4aa8ff', '#173a8c'] });
      return { defs: e.defs, body: e.body + `<path d="M${cx - 22},${cy + 18} Q${cx},${cy + 30} ${cx + 22},${cy + 18}" fill="none" stroke="#7fd6ff" stroke-width="6" stroke-linecap="round"/>` };
    }),
    brows: brows('M64,118 Q80,104 100,108', 'M140,108 Q160,104 176,118'),
    mouth: M.wail,
    front: tearStream(70, 170, 46) + tearStream(170, 170, 46),
    blushA: 0.5,
  }),
  goodGame: () => face({
    eyes: eyes(happyArc),
    brows: brows('M66,110 Q82,102 98,108', 'M142,108 Q158,102 174,110'),
    mouth: M.smile,
    front: `<g transform="rotate(-8 180 196)"><path d="${K.rr(132, 168, 100, 60, 18)}" fill="#ffc93a" stroke="${INK}" stroke-width="6"/><path d="${K.rr(138, 172, 88, 22, 10)}" fill="#fff" opacity="0.35"/></g>` + word('GG', 182, 214, 46, '#fff', -8) + sparkle(36, 52, 12),
  }),
  wow: () => face({
    eyes: eyes((cx, cy) => {
      const e = openEye(cx, cy, { w: 24, h: 30, iris: ['#fff3a8', '#ffc93a', '#b8650a'] });
      return { defs: e.defs, body: `<ellipse cx="${cx}" cy="${cy}" rx="24" ry="30" fill="#fff" stroke="${INK}" stroke-width="5"/>` + star(cx, cy + 2, 21, '#ffd84a') + `<circle cx="${cx - 6}" cy="${cy - 4}" r="4" fill="#fff"/>` };
    }),
    brows: brows('M62,98 Q82,86 100,96', 'M140,96 Q158,86 178,98'),
    mouth: M.o,
    front: sparkle(30, 70, 16) + sparkle(212, 58, 13) + sparkle(204, 186, 10),
  }),
  oops: () => face({
    eyes: { ...(() => { const a = squeeze(EYE_L, EYE_Y, 'L'); const b = openEye(EYE_R, EYE_Y, { h: 26 }); return { defs: b.defs, body: a.body + b.body }; })() },
    brows: brows('M66,114 Q82,108 98,116', 'M142,110 Q158,100 174,108'),
    mouth: M.tongue,
    front: sweat(196, 84, 1.1) + sweat(40, 100, 0.7),
  }),
  thanks: () => face({
    eyes: eyes((cx, cy) => ({ body: `<path d="M${cx - 18},${cy - 2} Q${cx},${cy + 14} ${cx + 18},${cy - 2}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/><path d="M${cx - 18},${cy - 2} l-6,4 M${cx + 18},${cy - 2} l6,4" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>` })),
    brows: brows('M66,112 Q82,106 98,112', 'M142,112 Q158,106 174,112'),
    mouth: M.cat,
    front: heart(204, 60, 20, '#ff5c8a') + heart(36, 88, 14, '#ff8fb0') + heart(214, 112, 10, '#ffb3c9', 4),
  }),
  // --- Extra emotes (winkel / battle pass) ---
  fired: () => face({
    eyes: eyes((cx, cy) => {
      const e = openEye(cx, cy, { iris: ['#ffe14a', '#ff7a1a', '#8c1a04'] });
      return { defs: e.defs, body: e.body + flame(cx, cy + 20, 26) };
    }),
    brows: brows('M60,110 L102,126', 'M180,110 L138,126'),
    mouth: M.grin,
    front: flame(38, 116, 48) + flame(204, 104, 56),
  }),
  sleepy: () => face({
    eyes: eyes((cx, cy) => ({ body: `<path d="M${cx - 20},${cy + 2} Q${cx},${cy + 12} ${cx + 20},${cy + 2}" fill="none" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>` })),
    brows: brows('M66,116 Q82,112 98,116', 'M142,116 Q158,112 174,116'),
    mouth: `<ellipse cx="120" cy="192" rx="9" ry="7" fill="#8a1d3a" stroke="${INK}" stroke-width="5"/>`,
    front: word('Z', 184, 84, 34, '#9ecbff', 10) + word('Z', 208, 52, 26, '#9ecbff', 14) + word('z', 222, 28, 20, '#9ecbff', 18) +
      `<path d="M150,200 C150,222 170,222 170,208 C170,196 160,192 150,200Z" fill="#cdeeff" stroke="${INK}" stroke-width="4" opacity="0.95"/>`,
    blushA: 0.45,
  }),
  hearts: () => face({
    eyes: eyes((cx, cy) => ({ body: heart(cx, cy + 2, 22, '#ff4f86', 6) + `<circle cx="${cx - 9}" cy="${cy - 6}" r="5" fill="#fff"/>` })),
    brows: brows('M66,108 Q82,100 98,108', 'M142,108 Q158,100 174,108'),
    mouth: M.grin,
    front: heart(30, 64, 14, '#ff8fb0') + heart(212, 72, 18, '#ff5c8a'),
  }),
  cool: () => face({
    eyes: { body: `<path d="M50,128 H190 L184,148 C182,170 154,172 146,152 L136,138 H104 L94,152 C86,172 58,170 56,148Z" fill="#2a2450" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>
      <path d="M60,134 L84,134 L70,160Z M150,134 L174,134 L160,160Z" fill="#fff" opacity="0.35"/>` },
    brows: brows('M64,110 Q82,102 100,110', 'M140,110 Q158,102 176,110'),
    mouth: M.smug,
    front: sparkle(206, 118, 14),
    blushA: 0.35,
  }),
  thinking: () => face({
    eyes: eyes((cx, cy) => openEye(cx, cy, { look: 7, h: 28 })),
    brows: brows('M66,112 Q82,108 98,112', 'M142,100 Q158,92 174,104'),
    mouth: M.flat,
    front: thumb(52, 176, 0.75).replace('<g', '<g opacity="1"') + word('?', 200, 74, 64, '#fff3a8', 12),
    blush: false,
  }),
  shocked: () => face({
    tint: { color: '#5a6aa8', h: 60, a: 0.35 },
    eyes: eyes((cx, cy) => ({ body: `<circle cx="${cx}" cy="${cy}" r="22" fill="#fff" stroke="${INK}" stroke-width="6"/><circle cx="${cx}" cy="${cy}" r="5" fill="${INK}"/>` })),
    brows: brows('M62,100 Q82,92 100,100', 'M140,100 Q158,92 178,100'),
    mouth: `<path d="M100,208 Q120,166 140,208 Q120,200 100,208Z" fill="#8a1d3a" stroke="${INK}" stroke-width="6" stroke-linejoin="round"/>`,
    front: word('!!', 206, 84, 52, '#ff5c5c', 12) + sweat(36, 118, 0.8),
    blush: false,
  }),
  smug: () => face({
    eyes: eyes((cx, cy) => {
      const e = openEye(cx, cy + 6, { h: 20, look: -4, lashOut: false });
      return { defs: e.defs, body: e.body + `<path d="M${cx - 28},${cy - 16} H${cx + 28} V${cy + 2} H${cx - 28}Z" fill="${SKIN.mid}"/><path d="M${cx - 26},${cy + 2} H${cx + 26}" stroke="${INK}" stroke-width="8" stroke-linecap="round"/>` };
    }),
    brows: brows('M66,114 Q82,106 98,110', 'M142,104 Q158,98 174,106'),
    mouth: M.smug,
    front: `<path d="M150,204 q10,-10 22,-2" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round" opacity="0.6"/>` + word('hehe', 196, 60, 30, '#fff3a8', 14),
  }),
  nervous: () => face({
    eyes: eyes((cx, cy) => {
      const e = openEye(cx, cy, { w: 20, h: 24, look: -5 });
      return e;
    }),
    brows: brows('M64,116 Q80,104 100,110', 'M140,110 Q160,104 176,116'),
    mouth: M.wobble,
    front: sweat(198, 92, 1.2) + sweat(176, 60, 0.7) + sweat(40, 110, 0.8),
    blushA: 0.5,
  }),
};

module.exports = { S, EMOTES, INK, sparkle, heart };
