// Onderdelen voor het instellingenmenu en het spelersprofiel (ui_atlas5), in dezelfde v3-stijl als
// het homescherm: getinte donkere rand, dikke onderlip, licht van boven, 3D-iconen uit render3d.
const K = require('./kit.js');
const { svg, rr, slab, shadeHex, PAL, PAL3 } = K;

const PAL_MENU = {
  popup: { top: '#6f98ff', mid: '#4470e6', bot: '#2f4fc0', lip: '#1a2b78', rim: '#c4d6ff' },
  red: { top: '#ffa0ae', mid: '#f2566f', bot: '#c9304d', lip: '#7c1631', rim: '#ffd9df' },
  closeRed: { top: '#ff9a8a', mid: '#ff4a3d', bot: '#d42420', lip: '#7e0f12', rim: '#ffd8d0' },
  toggleOn: { top: '#b6ff8a', mid: '#5fd23f', bot: '#2f9a2a', lip: '#1c5c1a', rim: '#eaffd0' },
  toggleOff: { top: '#9aa6c8', mid: '#717ea6', bot: '#56618a', lip: '#30385c', rim: '#d8def2' },
  knob: { top: '#ffffff', mid: '#eef1fa', bot: '#c3cbe0', lip: '#6c7598', rim: '#ffffff' },
};

// Groot pop-upvlak (9-slice): zelfde opbouw als panel3, iets grotere ronding.
function popupFrame(w, h) {
  return K.panel3(w, h, PAL_MENU.popup, 34);
}
// Kopstrook bovenin de pop-up: lichter, met een harde lichte onderrand (9-slice).
function popupHead(w, h) {
  const gid = 'ph' + Math.random().toString(36).slice(2, 7);
  return svg(w, h, `<path d="M0,${h} V28 A28,28 0 0 1 28,0 H${w - 28} A28,28 0 0 1 ${w},28 V${h} Z" fill="url(#${gid})"/>
  <rect y="${h - 6}" width="${w}" height="6" fill="#1a2b78" opacity="0.55"/>
  <rect y="${h - 9}" width="${w}" height="3" fill="#c4d6ff" opacity="0.5"/>
  <path d="M14,${h * 0.5} V30 A16,16 0 0 1 30,14 H${w - 30} A16,16 0 0 1 ${w - 14},30 V${h * 0.5} Z" fill="#fff" opacity="0.18"/>`,
    `<linearGradient id="${gid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9cc0ff"/><stop offset="1" stop-color="#5f8cff"/></linearGradient>`);
}
// Ingezakt vak (lijst, schuifjes): donker blauw met binnenschaduw bovenaan (9-slice).
function inset(w, h) {
  const gid = 'in' + Math.random().toString(36).slice(2, 7);
  return svg(w, h, `<path d="${rr(3, 3, w - 6, h - 6, 24)}" fill="url(#${gid})" stroke="#13206a" stroke-width="5"/>
  <path d="${rr(7, 7, w - 14, 18, 12)}" fill="#000" opacity="0.25"/>
  <path d="${rr(12, h - 14, w - 24, 4, 2)}" fill="#a9c0ff" opacity="0.22"/>`,
    `<linearGradient id="${gid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#22318c"/><stop offset="1" stop-color="#2c3f9e"/></linearGradient>`);
}
// Rode sluitknop met wit kruis.
function closeButton(w, h) {
  const ink = shadeHex(PAL_MENU.closeRed.lip, 0.5);
  const s = slab(w, h, 22, PAL_MENU.closeRed, { lip: 9, outline: 6, glossA: 0.25, ink });
  const a = w * 0.32, b = w * 0.68, c = h * 0.28, d = h * 0.62;
  const X = `M${a},${c} L${b},${d} M${b},${c} L${a},${d}`;
  return svg(w, h, s.body + `<path d="${X}" stroke="${ink}" stroke-width="${w * 0.2}" stroke-linecap="round"/><path d="${X}" stroke="#fff" stroke-width="${w * 0.11}" stroke-linecap="round"/>`, s.defs);
}
// Ronde knop (schuifknop / schakelaar-knop).
function knob(w, h, pal) {
  return K.orb(w, h, pal);
}
// Schakelaar-baan (9-slice): groen = aan, grijs = uit.
function toggleTrack(w, h, pal) {
  const ink = shadeHex(pal.lip, 0.5);
  const s = slab(w, h, (h - 14) / 2, pal, { lip: 6, outline: 5, glossA: 0.2, ink });
  return svg(w, h, s.body + `<path d="${rr(12, 10, w - 24, 8, 4)}" fill="#000" opacity="0.15"/>`, s.defs);
}

const pieces3d = ['gear', 'note', 'speaker', 'bell', 'medal'];

module.exports = { PAL_MENU, popupFrame, popupHead, inset, closeButton, knob, toggleTrack, pieces3d };
