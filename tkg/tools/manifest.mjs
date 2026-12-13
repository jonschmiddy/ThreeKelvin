//! THE YARD MANIFEST: every part and card in the game, on one page.
//!
//!     godot --headless --path tkg -- content json
//!     node tkg/tools/manifest.mjs [out.html]
//!
//! Then publish the HTML as an artifact. See docs/catalogue.md for the rules the
//! page is used to check, and for why it is generated rather than written.
//!
//! GENERATED, NEVER TYPED. The whole point of this file is that the catalogue is
//! read out of `-- content json` — a hand-copied catalogue is wrong the day after
//! it is copied, and the two duplicates that survived longest were only ever
//! visible because a page put them next to each other. A page that has drifted
//! from the game is worse than no page: it costs a review that finds problems
//! which are already fixed, which is exactly what happened once.
//!
//! It also runs the duplicate check itself, over the export, rather than quoting
//! holdtest's verdict. Two independent implementations of one rule disagreeing is
//! information; a page repeating what the test said is not.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const NL = String.fromCharCode(10);

// Where Godot writes `user://`. One platform each, because the alternative is a
// dependency for four lines of string joining.
function exportPath() {
	const app = 'Three Kelvin';
	if (process.platform === 'win32') {
		return path.join(process.env.APPDATA || '', 'Godot', 'app_userdata', app, 'modules.json');
	}
	if (process.platform === 'darwin') {
		return path.join(os.homedir(), 'Library', 'Application Support', 'Godot',
			'app_userdata', app, 'modules.json');
	}
	return path.join(os.homedir(), '.local', 'share', 'godot', 'app_userdata', app, 'modules.json');
}

const SRC = process.env.MANIFEST_JSON || exportPath();
if (!fs.existsSync(SRC)) {
	console.error('no export at ' + SRC);
	console.error('run:  godot --headless --path tkg -- content json');
	process.exit(1);
}
const OUT = process.argv[2] || 'parts-manifest.html';
const D = JSON.parse(fs.readFileSync(SRC, 'utf8'));
const MODS = D.modules, JUNK = D.malfunctions, WORDS = D.keywords || [];

// THE PAGE REFUSES DATA IT DOES NOT UNDERSTAND.
//
// PASSIVE_AXIS values became arrays upstream while the exporter still called
// String() on one, so a gauge arrived as the four characters ["hull"]. The JSON
// stayed valid, this file kept rendering, and every gauge chip silently vanished
// — a page that looked finished and was wrong, which is the exact failure the
// manifest is generated to avoid.
//
// An unknown gauge is a CRASH now, not a blank cell. Rendering nothing is how a
// broken contract gets to look like an empty catalogue.
function vet(mods) {
  const gauges = new Set(Object.keys(GAUGE));
  for (const m of mods) {
    for (const a of (m.axes || [])) {
      if (!gauges.has(a)) {
        throw new Error('unknown gauge ' + JSON.stringify(a) + ' on ' + m.name
          + ' — the export and this page disagree about what a gauge is');
      }
    }
    if (m.cost_axis && !gauges.has(m.cost_axis)) {
      throw new Error('unknown cost gauge ' + JSON.stringify(m.cost_axis)
        + ' on ' + m.name);
    }
    if (!m.cards || !m.cards.length) throw new Error(m.name + ' has no cards');
  }
}

const MANUFACTURER_ORDER = ['Graevor Heavy Works','Pyrath Foundry','Orvaken Combine',
  'Rasken Industries','Heskard Dynamics','Elitaris Atelier','Vitrene Biosystems','Unbranded'];
const SHORT = {'Graevor Heavy Works':'Graevor','Pyrath Foundry':'Pyrath',
  'Orvaken Combine':'Orvaken','Rasken Industries':'Rasken',
  'Heskard Dynamics':'Heskard','Elitaris Atelier':'Elitaris',
  'Vitrene Biosystems':'Vitrene','Unbranded':'Unbranded'};
const TARGET = {'Graevor Heavy Works':40,'Unbranded':20,'Pyrath Foundry':40,
  'Orvaken Combine':40,'Rasken Industries':40,'Heskard Dynamics':40,
  'Elitaris Atelier':40,'Vitrene Biosystems':40};
// The gauge names as the block prints them. An axis IS a gauge now — THERMAL is
// one entry that moves both how much heat you hold and how fast you lose it,
// MANEUVER is one entry that moves dodge and initiative — so there is nothing
// left to explain in brackets after the number.
// REACTOR is a LEVEL now, and the level decides the cells and the energy both.
// A coupling grants two of them, which the game's table turns into six cells and
// — where the step falls — a point of energy. The part carries the same number
// the bar shows, so there is nothing for this page to convert.
const REACTOR_CELLS = 3;
const GAUGE = {
  hull: 'HULL', thermal: 'THERMAL', maneuver: 'MANEUVER',
  sensors: 'SENSORS', stealth: 'STEALTH',
};
// WHAT A CARD IS WORTH, roughly, so grades can be compared at all.
//
// A CRUDE NUMBER AND IT HAS TO SAY SO. The first version of this scored six real
// cards at zero — Brace from heat, Negate, both drone verbs, Evoke, and discard
// for credits — because it only knew the effects it had been taught. That is not
// "those cards are weak", it is "this cannot read them", and the difference
// matters because the first reading nearly drove a retune of cards that were
// fine.
//
// So every verb the catalogue prints has a line here, and anything it does not
// recognise is COUNTED, not ignored: `unread` is on the chart, and a bar with
// unread cards under it is a bar you should not trust.
//
// The weights are judgement. Draw is worth 4 because a card is worth about a
// card; salvo is 3 because it pays out over a turn; a persistent drone is 3 a
// point because it keeps paying. Nobody should tune to two decimal places off
// this — it exists to answer "does a grade buy more than the one below it",
// which is a question about shape, not about numbers.
const SCORE = [
  [/Deal (\d+)(?: × (\d+))?/, (m) => (+m[1]) * (+(m[2] || 1))],
  [/Damage from heat/, () => 8],
  [/Heat scaling per (\d+)/, () => 4],
  // Pays only over the heat cap, so half its face, and per hit unseen here.
  [/Flashpoint \+(\d+)/, (m) => (+m[1]) * 1.5],
  [/Charge (\d+)/, () => 0],
  [/Grows \+(\d+)/, (m) => (+m[1]) * 3],
  [/Salvo \+(\d+)/, (m) => (+m[1]) * 3],
  [/Brace (\d+)/, (m) => +m[1]],
  [/Brace from heat/, () => 6],
  [/Block (\d+)/, (m) => (+m[1]) * 0.8],
  [/Feedback (\d+)/, (m) => (+m[1]) * 1.5],
  [/Negate next attack/, () => 8],
  [/Emergency repair (\d+)/, (m) => (+m[1]) * 1.2 + 4],
  [/Heal (\d+)/, (m) => (+m[1]) * 1.2],
  [/Vent (\d+)/, (m) => (+m[1]) * 0.8],
  [/Vent all/, () => 6],
  [/Lock on \+(\d+)/, (m) => +m[1]],
  [/Draw (\d+)/, (m) => (+m[1]) * 4],
  [/\+(\d+) energy/, (m) => (+m[1]) * 6],
  // SCRAP (Orvaken, Dec 3). A scrap is a third of a credit at the Exchange; a Cut is about one a
  // hit. Judgement, like every weight here: these are read, not tuned.
  [/^Cut$/, () => 1],
  [/Spend (\d+) scrap/, (m) => -(+m[1]) * 0.5],
  [/Spend up to (\d+) scrap/, (m) => -(+m[1]) * 0.25],
  [/(?:Deal|Brace) (\d+) for each/, (m) => (+m[1]) * 4],
  [/^(?:Deal|Block|Brace) 1 per (\d+) scrap you hold(?:, up to (\d+))?$/, (m) => m[2] ? (+m[2]) * 0.4 : 12 / (+m[1])],
  [/, \+1 per (\d+) scrap you hold/, (m) => 12 / (+m[1])],
  [/Your Cuts pay (\d+) more this turn/, (m) => (+m[1]) * 2],
  [/This fight, your Cuts pay (\d+) more/, (m) => (+m[1]) * 4],
  [/^\+(\d+) scrap$/, (m) => (+m[1]) * 0.5],
  [/Attack drone (\d+)/, (m) => (+m[1]) * 3],
  [/Screen drone (\d+)/, (m) => (+m[1]) * 3],
  [/Evoke (\d+) per drone/, (m) => (+m[1]) * 2],
  [/Discard your hand/, () => 3],
  [/Discard (\d+)/, (m) => (+m[1]) * 2],
  [/Decommission (\d+)/, (m) => (+m[1]) * 2],
  [/^Decommission$/, () => 0],
  [/Purge/, () => 0],
];

// Every sentence a card prints, so the ones nothing scored can be counted.
function sentences(text) {
  return text.split('.').map(x => x.trim()).filter(Boolean);
}

function score(card) {
  let p = 0;
  let unread = 0;
  for (const part of sentences(card.text)) {
    let hit = false;
    for (const [re, f] of SCORE) {
      const m = part.match(re);
      if (m) { p += f(m); hit = true; }
    }
    if (!hit) unread++;
  }
  // Heat is a real price and cheaper than energy, because you choose when to pay
  // it and a vent card buys it back.
  return {power: p, cost: card.energy + card.heat * 0.7, unread};
}
const RAR = ['Common','Uncommon','Rare','Epic','Legendary','Exotic','Artifact','Contraband'];
const esc = s => String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
const slug = s => String(s).toLowerCase().replace(/[^a-z0-9]+/g,'-');

// ---- the audit, run over the real export rather than asserted ----
// Two cards are the same card when they PRINT the same words for the same
// price. That is the player's definition, and it is the one that caught
// Bolt On / Brace by eye.
const byEffect = new Map(), byName = new Map();
for (const m of MODS) {
  for (const c of m.cards) {
    const sig = c.energy + 'e/' + c.heat + 'h ' + c.text;
    if (!byEffect.has(sig)) byEffect.set(sig, new Set());
    byEffect.get(sig).add(c.name);
    if (!byName.has(c.name)) byName.set(c.name, new Set());
    byName.get(c.name).add(sig);
  }
}
const twins = [...byEffect].filter(([, n]) => n.size > 1)
  .map(([sig, n]) => ({sig, names: [...n].sort()}));
const forks = [...byName].filter(([, s]) => s.size > 1)
  .map(([n, s]) => ({name: n, sigs: [...s].sort()}));

// Every unique card, once, with who hands it over.
const CARDS = [];
{
  const seen = new Map();
  for (const m of MODS) for (const c of m.cards) {
    const k = c.name + '|' + c.text + '|' + c.energy + '|' + c.heat;
    if (!seen.has(k)) {
      const e = {name: c.name, text: c.text, energy: c.energy, heat: c.heat,
        rarities: new Set(), manufacturers: new Set(), parts: new Set()};
      seen.set(k, e); CARDS.push(e);
    }
    const e = seen.get(k);
    e.rarities.add(c.rarity || '—');
    e.manufacturers.add(m.manufacturer_name); e.parts.add(m.name);
  }
}
CARDS.sort((a, b) => a.text.localeCompare(b.text) || a.name.localeCompare(b.name));
const SHARED = CARDS.filter(c => c.parts.size > 1);

// ---- per-manufacturer tallies ----
// A card counts ONCE, toward the first manufacturer that uses it, walking the parts in
// the game's own order. Counting it in every manufacturer that grants it would inflate
// the totals by the eight shared cards and make this page disagree with what
// `-- content` prints, which is the one thing a page generated from the export
// must never do.
const owner = new Map();
for (const m of MODS) for (const c of m.cards) {
  if (!owner.has(c.name)) owner.set(c.name, m.manufacturer_name);
}
const manufacturers = MANUFACTURER_ORDER.map(h => {
  const parts = MODS.filter(m => m.manufacturer_name === h);
  const names = new Set();
  for (const m of parts) for (const c of m.cards) {
    if (owner.get(c.name) === h) names.add(c.name);
  }
  const pairs = parts.filter(m => new Set(m.cards.map(c => c.name)).size === 1
    && m.cards.length > 1).length;
  return {name: h, short: SHORT[h], parts, cards: names.size, want: TARGET[h], pairs};
});
const totalCards = new Set(MODS.flatMap(m => m.cards.map(c => c.name))).size;
const shortfall = manufacturers.reduce((n, h) => n + Math.max(0, h.want - h.cards), 0);

// ---- rendering ----
function plate(m) {
  const cells = [];
  for (let i = 0; i < m.w * m.h; i++) cells.push('<i></i>');
  return '<div class="plate r-' + slug(m.rarity) + '" style="grid-template-columns:repeat('
    + m.w + ',var(--cell))" aria-label="' + m.w + ' by ' + m.h + '">' + cells.join('') + '</div>';
}
function cardLine(c) {
  const r = c.rarity
    ? '<span class="cr r-' + slug(c.rarity) + '">' + esc(c.rarity.slice(0, 2)) + '</span>'
    : '<span class="cr"></span>';
  // ENERGY THEN HEAT, and NOT "1+1", which reads as arithmetic on one quantity
  // when it is two different ones. The game's own card face never puts them
  // adjacent — energy is a corner gem and heat is a pip on the other side — so
  // squashing them into a sum was this page's invention, and somebody read a
  // Ripple Fire as costing two of something.
  const cost = '<span class="cost">' + c.energy
    + (c.heat ? '<i>|</i><b>' + c.heat + '°</b>' : '') + '</span>';
  return '<li>' + r + cost + '<span class="cn">' + esc(c.name) + '</span>'
    + '<span class="ct">' + esc(c.text) + '</span></li>';
}
// WHAT THE PART DOES TO THE SHIP, as opposed to what it puts in the deck.
//
// Printed even when it is zero, on any part that HAS an axis: a common plate
// reading "HULL +0" is the ladder being legible rather than a bug, and leaving
// the line off would make the same part look like one that moves nothing at all.
// Those are different facts about a Hull Plating.
function passiveLine(m) {
  const bits = [];
  // ONE CHIP PER GAUGE. A part may name two and is worth the full bump on both,
  // so printing only the first would understate exactly the parts worth finding.
  for (const a of (m.axes || (m.axis ? [m.axis] : []))) {
    bits.push('<span class="' + (m.pips ? 'gain' : 'nil') + '">' + GAUGE[a]
      + ' ' + (m.pips >= 0 ? '+' : '') + m.pips + '</span>');
  }
  if (m.cost_axis) {
    bits.push('<span class="loss">' + GAUGE[m.cost_axis] + ' −' + m.cost_pips
      + '</span>');
  }
  // THE PIP AND THE ROOM, in that order. Every coupling raises REACTOR by the
  // same +2, so that is what the part IS; the cells left over after it powers
  // itself are what you get to spend, and they differ because the parts are
  // different sizes. Printing only the gross grant made a 2x2 armature read as
  // three times a 1-cell cable when both move the gauge identically.
  // JUST THE PIP. The cells a part leaves free after powering itself is real and
  // useful, and it is in the table below where the detail belongs — on a plate
  // beside a name, a slot and a footprint it was a fourth number competing with
  // three that are already there.
  if (m.reactor) {
    bits.push('<span class="gain">REACTOR +' + m.reactor + '</span>');
  }
  return bits.length ? '<p class="passive">' + bits.join('') + '</p>' : '';
}

function partCard(m) {
  const dupe = new Set(m.cards.map(c => c.name)).size === 1 && m.cards.length > 1;
  return '<article class="part" data-manufacturer="' + esc(m.manufacturer_name) + '" data-rarity="'
    + esc(m.rarity) + '" data-slot="' + esc(m.slot) + '" data-cells="' + m.cells + '">'
    + '<header>' + plate(m)
    + '<div class="ph"><h3>' + esc(m.name) + '</h3>'
    + '<p class="meta"><span class="r-' + slug(m.rarity) + '">' + esc(m.rarity.toUpperCase())
    + '</span> &middot; ' + esc(m.slot.toUpperCase()) + ' &middot; ' + m.w + '&times;' + m.h
    + ' &middot; ' + m.cells + (m.cells === 1 ? ' cell' : ' cells')
    + (dupe ? ' &middot; <span class="pair">pair</span>' : '') + '</p>'
    + passiveLine(m) + '</div></header>'
    + (m.flavour ? '<p class="flav">' + esc(m.flavour) + '</p>' : '')
    + '<ul class="cards">' + m.cards.map(cardLine).join('') + '</ul>'
    + '</article>';
}

const manufacturerSections = manufacturers.map(h =>
  '<section class="manufacturer" data-manufacturer="' + esc(h.name) + '">'
  + '<h2><span class="swatch m-' + slug(h.short) + '"></span>'
  + esc(h.name.toUpperCase()) + '<span class="hcount">' + h.parts.length + ' parts &middot; '
  + h.cards + ' cards' + (h.cards < h.want ? ' &middot; <em>' + (h.want - h.cards)
  + ' short of ' + h.want + '</em>' : '') + '</span></h2>'
  + '<div class="grid">' + h.parts.map(partCard).join('') + '</div></section>').join(NL);

// THE SAME PARTS, GROUPED BY SIZE. A second rendering rather than a re-sort of
// the first: the manufacturer view is a set of sections and a flat sort would have to
// dismantle them, and 68 cards of duplicated markup is cheaper than the CSS that
// would keep one list in two orders.
//
// Grouped and not merely sorted, because the question a size view answers is
// "what can I fit in three cells", and that is a bucket rather than a position.
// After GAUGE is defined, which is what it is checked against.
vet(MODS);

const sizeSections = [1, 2, 3, 4].map(n => {
  const parts = MODS.filter(m => m.cells === n)
    .sort((a, b) => a.w - b.w || a.name.localeCompare(b.name));
  if (!parts.length) return '';
  const shapes = [...new Set(parts.map(m => m.w + '×' + m.h))].join(', ');
  return '<section class="manufacturer size" data-manufacturer="">'
    + '<h2><span class="swatch cells"></span>' + n + (n === 1 ? ' CELL' : ' CELLS')
    + '<span class="hcount">' + parts.length + ' parts &middot; ' + shapes + '</span></h2>'
    + '<div class="grid">' + parts.map(partCard).join('') + '</div></section>';
}).join(NL);

const passiveRows = MODS.filter(m => (m.axes && m.axes.length) || m.cost_axis || m.reactor)
  .sort((a, b) => (b.pips + (b.power_cap ? 1 : 0)) - (a.pips + (a.power_cap ? 1 : 0))
    || a.name.localeCompare(b.name))
  .map(m => {
    return '<tr><td class="c-name">' + esc(m.name) + '</td>'
      + '<td class="c-rar"><span class="r-' + slug(m.rarity) + '">'
      + esc(m.rarity) + '</span></td>'
      + '<td class="c-text">' + ((m.axes && m.axes.length)
        ? m.axes.map(a => GAUGE[a]).join(' <em>+</em> ')
        : (m.reactor ? 'REACTOR <em>cells</em>' : '—')) + '</td>'
      + '<td class="c-cnt">' + (m.reactor
        ? '+' + m.reactor + ' <em>(' + (m.reactor * REACTOR_CELLS - m.cells)
          + ' cells free)</em>'
        : (m.pips ? '+' + m.pips : '0')) + '</td>'
      + '<td class="c-from">' + (m.cost_axis
        ? GAUGE[m.cost_axis] + ' −' + m.cost_pips : '') + '</td></tr>';
  }).join(NL);

// POWER BY GRADE. The question is whether a grade buys more than the one below
// it, so the chart is bars and not a table of decimals — a ladder either climbs
// when you look at it or it does not.
const GRADE_STATS = RAR.map(r => {
  const cards = CARDS.filter(c => c.rarities.has(r));
  if (!cards.length) return null;
  const s = cards.map(c => score(c));
  const sum = (f) => s.reduce((a, x) => a + f(x), 0);
  return {
    grade: r, n: cards.length,
    power: sum(x => x.power) / s.length,
    cost: sum(x => x.cost) / s.length,
    unread: sum(x => x.unread),
  };
}).filter(Boolean);
const PEAK = Math.max(...GRADE_STATS.map(g => g.power));

const gradeChart = GRADE_STATS.map(g => {
  const eff = g.power / Math.max(0.5, g.cost);
  return '<tr>'
    + '<th class="g-name"><span class="r-' + slug(g.grade) + '">' + g.grade + '</span></th>'
    + '<td class="g-bar"><span class="r-' + slug(g.grade) + '" style="width:'
      + (100 * g.power / PEAK).toFixed(1) + '%"></span></td>'
    + '<td class="n">' + g.power.toFixed(1) + '</td>'
    + '<td class="n">' + g.cost.toFixed(2) + '</td>'
    + '<td class="n">' + eff.toFixed(1) + '</td>'
    + '<td class="n">' + g.n + '</td>'
    + '<td class="n' + (g.unread ? ' gap' : '') + '">' + (g.unread || '—') + '</td>'
    + '</tr>';
}).join(NL);

const cardRows = CARDS.map(c =>
  '<tr>'
  + '<td class="c-name">' + esc(c.name)
  + (c.parts.size > 1 ? '<span class="tag">' + c.parts.size + ' parts</span>' : '') + '</td>'
  + '<td class="c-cost">' + c.energy
    + (c.heat ? ' <i>|</i> <b>' + c.heat + '°</b>' : '') + '</td>'
  + '<td class="c-text">' + esc(c.text) + '</td>'
  + '<td class="c-rar">' + [...c.rarities].map(r =>
      '<span class="r-' + slug(r) + '">' + esc(r) + '</span>').join(' / ') + '</td>'
  + '<td class="c-from">' + esc([...c.parts].join(', ')) + '</td></tr>').join(NL);

// EVERY WORD A CARD CAN PRINT, with the game's own explanation of it. Read out
// of the export rather than written here, because CardData.keywords() is the only
// place a keyword is defined and a second copy goes stale the first time somebody
// adds one.
const wordRows = WORDS.map(k =>
  '<tr><td class="c-name kw-word">' + esc(k.word) + '</td>'
  + '<td class="c-text">' + esc(k.text) + '</td></tr>').join(NL);

const junkRows = JUNK.map(j =>
  '<tr><td class="c-name">' + esc(j.name) + '</td>'
  + '<td class="c-text">' + esc(j.text) + '</td>'
  + '<td class="c-kw">'
  + (j.corrode ? '<span class="kw corrode">Corrode ' + j.corrode + '</span>' : '')
  + (j.smoulder ? '<span class="kw smoulder">Smoulder ' + j.smoulder + '</span>' : '')
  + (j.fused ? '<span class="kw fused">Fused</span>' : '')
  + (!j.corrode && !j.smoulder && !j.fused ? '<span class="kw dead">inert</span>' : '')
  + '</td></tr>').join(NL);

const auditVerdict = (twins.length === 0 && forks.length === 0)
  ? '<p class="verdict pass"><b>Clean.</b> No two names share one effect, and no two '
    + 'effects share one name — checked across all ' + CARDS.length
    + ' cards the catalogue can hand you, by comparing what each one prints and costs.</p>'
  : '<p class="verdict fail"><b>' + (twins.length + forks.length) + ' collisions.</b></p>'
    + '<ul class="collisions">'
    + twins.map(t => '<li>' + esc(t.names.join(' = ')) + ' <span class="ct">all do '
        + esc(t.sig) + '</span></li>').join('')
    + forks.map(f => '<li>' + esc(f.name) + ' <span class="ct">is '
        + f.sigs.length + ' different cards</span></li>').join('')
    + '</ul>';

const sharedRows = SHARED.slice().sort((a, b) => b.parts.size - a.parts.size).map(c =>
  '<tr><td class="c-name">' + esc(c.name) + '</td><td class="c-text">' + esc(c.text)
  + '</td><td class="c-cnt">' + c.parts.size + '</td>'
  + '<td class="c-from">' + esc([...c.parts].join(', ')) + '</td></tr>').join(NL);

const tally = manufacturers.map(h =>
  '<tr><td><span class="swatch m-' + slug(h.short) + '"></span>' + esc(h.short) + '</td>'
  + '<td class="n">' + h.parts.length + '</td>'
  + '<td class="n">' + h.cards + '</td>'
  + '<td class="n">' + h.want + '</td>'
  + '<td class="n ' + (h.cards >= h.want ? 'done' : 'gap') + '">'
  + (h.cards >= h.want ? '—' : (h.want - h.cards)) + '</td>'
  + '<td class="bar"><span style="width:' + Math.round(100 * Math.min(1, h.cards / h.want))
  + '%"></span></td></tr>').join(NL);

const CSS = [
':root{',
'  --void:#0b1017; --panel:#141c26; --panel-2:#101720; --line:#243244;',
'  --ice:#c3d2e2; --chill:#8195aa; --cold:#61738a; --ember:#d97b2e;',
'  --common:#98a0a8; --uncommon:#4fbf82; --rare:#6a9ad4; --epic:#8b4fd4;',
'  --legendary:#d99b29; --exotic:#e05fa8; --artifact:#e0402e;',
'  --contraband:#05070a; --contraband-ink:#b9b3a6;',
'  --graevor:#8ea6c0; --pyrath:#d98c3a; --orvaken:#7f8fa8; --rasken:#c9584a;',
'  --heskard:#5fb2c4; --elitaris:#c9b06a; --vitrene:#7fbf7a; --unbranded:#6d7f95;',
'  --cell:11px;',
'}',
'*{box-sizing:border-box}',
'html{scroll-behavior:smooth}',
'body{background:var(--void);color:var(--ice);',
'  font-family:"IBM Plex Sans",system-ui,sans-serif;font-size:15px;line-height:1.55;',
'  margin:0;padding:clamp(20px,4vw,52px) clamp(14px,4vw,36px) 96px}',
'.wrap{max-width:1160px;margin:0 auto}',
'h1{font-family:Oxanium,system-ui,sans-serif;font-weight:700;',
'  font-size:clamp(30px,5vw,46px);letter-spacing:.01em;line-height:1.02;',
'  margin:0 0 4px;text-wrap:balance}',
'.sub{font-family:"IBM Plex Mono",monospace;font-size:11.5px;letter-spacing:.16em;',
'  text-transform:uppercase;color:var(--cold);margin:0 0 26px}',
'h2{font-family:Oxanium,system-ui,sans-serif;font-weight:700;font-size:15px;',
'  letter-spacing:.13em;text-transform:uppercase;margin:42px 0 12px;',
'  display:flex;align-items:center;gap:9px;flex-wrap:wrap;',
'  border-bottom:1px solid var(--line);padding-bottom:8px}',
'.hcount{font-family:"IBM Plex Mono",monospace;font-size:11px;letter-spacing:.06em;',
'  text-transform:none;color:var(--cold);font-weight:400;margin-left:auto}',
'.hcount em{color:var(--ember);font-style:normal}',
'h3{font-family:Oxanium,system-ui,sans-serif;font-weight:700;font-size:14.5px;',
'  margin:0;letter-spacing:.01em;line-height:1.2}',
'.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(112px,1fr));',
'  gap:8px;margin:0 0 22px}',
'.tile{background:var(--panel-2);border:1px solid var(--line);padding:10px 12px}',
'.tile b{display:block;font-family:Oxanium,sans-serif;font-size:24px;line-height:1.1}',
'.tile span{font-family:"IBM Plex Mono",monospace;font-size:10px;letter-spacing:.11em;',
'  text-transform:uppercase;color:var(--cold)}',
'.tile.warn b{color:var(--ember)}',
'.verdict{background:var(--panel-2);border-left:3px solid var(--uncommon);',
'  padding:12px 15px;margin:0 0 10px;font-size:14px}',
'.verdict.fail{border-left-color:var(--artifact)}',
'.verdict b{font-family:Oxanium,sans-serif;letter-spacing:.02em}',
'.collisions{margin:0 0 18px;padding-left:18px;font-family:"IBM Plex Mono",monospace;',
'  font-size:12.5px}',
'.filters{display:flex;flex-wrap:wrap;gap:14px;margin:0 0 8px;',
'  padding:11px 13px;background:var(--panel-2);border:1px solid var(--line)}',
'.set{display:flex;flex-wrap:wrap;align-items:center;gap:5px}',
'.lbl{font-family:"IBM Plex Mono",monospace;font-size:10px;letter-spacing:.13em;',
'  text-transform:uppercase;color:var(--cold);margin-right:3px}',
'button{font-family:"IBM Plex Mono",monospace;font-size:11.5px;background:transparent;',
'  color:var(--chill);border:1px solid var(--line);padding:3px 9px;cursor:pointer;',
'  letter-spacing:.03em}',
'button:hover{color:var(--ice);border-color:var(--cold)}',
'button[data-on]{background:var(--ice);color:var(--void);border-color:var(--ice)}',
'button:focus-visible{outline:2px solid var(--ember);outline-offset:2px}',
'.showing{font-family:"IBM Plex Mono",monospace;font-size:11px;color:var(--cold);',
'  letter-spacing:.06em;margin:0 0 20px}',
'.showing b{color:var(--ice)}',
'.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(292px,1fr));gap:9px}',
'.part{background:var(--panel);border:1px solid var(--line);padding:11px 12px 10px;',
'  display:flex;flex-direction:column;gap:7px}',
'.part header{display:flex;gap:11px;align-items:flex-start}',
'.ph{min-width:0;flex:1}',
'.meta{font-family:"IBM Plex Mono",monospace;font-size:10px;letter-spacing:.05em;',
'  color:var(--cold);margin:3px 0 0}',
'.pair{color:var(--ember)}',
'.passive{display:flex;flex-wrap:wrap;gap:4px;margin:4px 0 0}',
'.passive span{font-family:"IBM Plex Mono",monospace;font-size:9.5px;'
  + 'letter-spacing:.07em;text-transform:uppercase;border:1px solid currentColor;'
  + 'padding:0 4px;line-height:1.6}',
'.passive em{font-style:normal;opacity:.7}',
'.passive .gain{color:var(--ice)}',
'.passive .nil{color:var(--cold);border-style:dashed}',
'.passive .loss{color:var(--artifact)}',
'.flav{font-size:12.5px;color:var(--chill);font-style:italic;margin:0;line-height:1.45}',
'.plate{display:grid;gap:1px;flex:0 0 auto;padding:2px;border:1px solid currentColor;',
'  align-self:flex-start;margin-top:2px}',
'.plate i{width:var(--cell);height:var(--cell);background:currentColor;opacity:.34;display:block}',
'ul.cards{list-style:none;margin:0;padding:7px 0 0;border-top:1px solid var(--line);',
'  display:flex;flex-direction:column;gap:5px}',
'ul.cards li{display:grid;grid-template-columns:22px 26px 1fr;gap:6px;',
'  align-items:baseline;font-size:12.5px}',
'.cr{font-family:"IBM Plex Mono",monospace;font-size:9px;letter-spacing:.05em;',
'  text-transform:uppercase;text-align:center;border:1px solid currentColor;line-height:1.6}',
'.cost{font-family:"IBM Plex Mono",monospace;font-size:11px;color:var(--cold);text-align:right}',
'.cost b{color:var(--ember);font-weight:500}',
'.cost i,.c-cost i{color:var(--line);font-style:normal;padding:0 2px}',
'.cn{font-weight:500;grid-column:3}',
'.ct{color:var(--chill);font-size:12px;grid-column:3;margin-top:-3px}',
'.scroll{overflow-x:auto;border:1px solid var(--line);background:var(--panel-2)}',
'table{border-collapse:collapse;width:100%;font-size:13px;font-variant-numeric:tabular-nums}',
'th{font-family:"IBM Plex Mono",monospace;font-size:10px;letter-spacing:.12em;',
'  text-transform:uppercase;color:var(--cold);text-align:left;font-weight:400;',
'  padding:9px 11px;border-bottom:1px solid var(--line);white-space:nowrap}',
'td{padding:7px 11px;border-bottom:1px solid rgba(36,50,68,.5);vertical-align:top}',
'tr:last-child td{border-bottom:none}',
'tbody tr:hover{background:rgba(255,255,255,.025)}',
'.c-name{font-weight:500;white-space:nowrap}',
'.c-cost,.c-cnt,.n{font-family:"IBM Plex Mono",monospace;text-align:right;',
'  color:var(--chill);white-space:nowrap}',
'.c-cost b{color:var(--ember);font-weight:500}',
'.c-text{color:var(--chill)}',
'.c-from,.c-rar{font-family:"IBM Plex Mono",monospace;font-size:11px;color:var(--cold)}',
'td em{font-style:normal;opacity:.65}',
'.n.gap{color:var(--ember)}',
'.n.done{color:var(--uncommon)}',
'.bar{width:120px;min-width:90px}',
'.bar span{display:block;height:5px;background:var(--cold)}',
'table.chart td.g-bar{width:46%;min-width:150px;padding-right:14px}',
'table.chart .g-bar span{display:block;height:11px;background:currentColor;'
  + 'min-width:2px;opacity:.85}',
'table.chart th.g-name{text-align:left;font-family:Oxanium,sans-serif;'
  + 'font-size:11px;letter-spacing:.1em;padding-right:12px}',
'.tag{font-family:"IBM Plex Mono",monospace;font-size:9.5px;letter-spacing:.08em;',
'  text-transform:uppercase;border:1px solid var(--line);padding:0 4px;margin-left:7px;',
'  color:var(--cold)}',
'.kw{font-family:"IBM Plex Mono",monospace;font-size:10px;letter-spacing:.07em;',
'  text-transform:uppercase;border:1px solid currentColor;padding:1px 5px;margin-right:5px;',
'  white-space:nowrap}',
'.kw.corrode{color:var(--artifact)}',
'.kw.smoulder{color:var(--legendary)}',
'.kw.fused{color:var(--epic)}',
'.kw.dead{color:var(--cold)}',
'td.kw-word{font-family:Oxanium,sans-serif;font-weight:700;font-size:12px;'
  + 'letter-spacing:.06em;color:var(--ice);white-space:nowrap}',
'.note{background:var(--panel-2);border-left:2px solid var(--line);padding:10px 14px;',
'  margin:0 0 10px;font-size:13.5px;color:var(--chill);max-width:78ch}',
'.note b{color:var(--ice)}',
'.note code{font-family:"IBM Plex Mono",monospace;font-size:12px;color:var(--ice)}',
'.swatch{width:4px;height:14px;display:inline-block;flex:0 0 auto}',
'.m-graevor{background:var(--graevor)} .m-pyrath{background:var(--pyrath)}',
'.m-orvaken{background:var(--orvaken)} .m-rasken{background:var(--rasken)}',
'.m-heskard{background:var(--heskard)} .m-elitaris{background:var(--elitaris)}',
'.m-vitrene{background:var(--vitrene)} .m-unbranded{background:var(--unbranded)}',
'.swatch.cells{background:var(--cold)}',
'.r-common{color:var(--common)} .r-uncommon{color:var(--uncommon)}',
'.r-rare{color:var(--rare)} .r-epic{color:var(--epic)}',
'.r-legendary{color:var(--legendary)} .r-exotic{color:var(--exotic)}',
'.r-artifact{color:var(--artifact)} .r-contraband{color:var(--contraband-ink)}',
'.ladder{display:flex;flex-wrap:wrap;gap:7px;margin:0 0 10px}',
'.rung{border:1px solid currentColor;padding:5px 11px;font-family:"IBM Plex Mono",monospace;',
'  font-size:11px;letter-spacing:.09em;text-transform:uppercase}',
'.rung.contra{background:var(--contraband);color:var(--contraband-ink)}',
'.hide{display:none!important}',
'@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}}'
].join(NL);

const JS = [
'(function(){',
'  var f={manufacturer:"all",rarity:"all",slot:"all",sort:"manufacturer"};',
'  var parts=[].slice.call(document.querySelectorAll(".part"));',
'  var shown=document.getElementById("shown");',
'  function apply(){',
'    var n=0;',
'    parts.forEach(function(p){',
'      var ok=(f.manufacturer==="all"||p.dataset.manufacturer===f.manufacturer)',
'        &&(f.rarity==="all"||p.dataset.rarity===f.rarity)',
'        &&(f.slot==="all"||p.dataset.slot===f.slot);',
'      p.classList.toggle("hide",!ok); if(ok)n++;',
'    });',
'    document.querySelectorAll(".manufacturer").forEach(function(s){',
'      s.classList.toggle("hide",!s.querySelector(".part:not(.hide)"));',
'    });',
'    shown.textContent=n;',
'  }',
'  var byManufacturer=document.getElementById("by-manufacturer");',
'  var byCells=document.getElementById("by-cells");',
'  document.querySelectorAll(".filters .set").forEach(function(set){',
'    set.addEventListener("click",function(e){',
'      var b=e.target.closest("button"); if(!b)return;',
'      set.querySelectorAll("button").forEach(function(x){x.removeAttribute("data-on")});',
'      b.setAttribute("data-on","1");',
'      if(set.dataset.k==="sort"){',
'        byManufacturer.classList.toggle("hide",b.dataset.v!=="manufacturer");',
'        byCells.classList.toggle("hide",b.dataset.v!=="cells");',
'      }',
'      f[set.dataset.k]=b.dataset.v; apply();',
'    });',
'  });',
'  apply();',
'})();'
].join(NL);

const HTML = [
'<title>Yard Manifest</title>',
'<link rel="preconnect" href="https://fonts.googleapis.com">',
'<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>',
'<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Oxanium:wght@500;700&family=IBM+Plex+Mono:wght@400;500&family=IBM+Plex+Sans:wght@400;500&display=swap">',
'<style>' + CSS + '</style>',
'<div class="wrap">',
'<h1>Yard Manifest</h1>',
'<p class="sub">Every part in Three Kelvin &middot; exported from the game, not retyped</p>',

'<div class="tiles">',
'<div class="tile"><b>' + MODS.length + '</b><span>parts</span></div>',
'<div class="tile"><b>' + totalCards + '</b><span>unique cards</span></div>',
'<div class="tile"><b>' + JUNK.length + '</b><span>malfunctions</span></div>',
'<div class="tile"><b>' + SHARED.length + '</b><span>shared cards</span></div>',
'<div class="tile warn"><b>' + shortfall + '</b><span>still to write</span></div>',
'</div>',

'<h2>The duplicate check</h2>',
auditVerdict,
'<p class="note">Four duplicates were found by <b>reading a list</b>: Bolt On was Brace, '
+ 'Sight In was Load was Lay the Guns, Range Finding was Range, and a card called Hold Fast '
+ 'sat beside a different card called Hold Fast. This page runs the same comparison the game '
+ 'now runs in <code>-- holdtest</code> — two cards are the same card when they print the '
+ 'same words for the same price — so the list checks itself instead of waiting to be read.</p>',

'<h2>The grade ladder</h2>',
'<div class="ladder">' + RAR.map(function(r){
  return '<span class="rung r-' + slug(r) + (r === 'Contraband' ? ' contra' : '') + '">'
    + r + '</span>';
}).join('') + '</div>',
'<p class="note"><b>Exotic is pink and Artifact is red</b> — the only warm hues on the '
+ 'ladder, so its top separates from its middle before a word is read. Exotic used to be a '
+ 'teal sitting two steps from Rare’s blue.</p>',
'<p class="note"><b>Contraband is black, and has no parts yet.</b> It is the one grade that '
+ 'is a fact about who sold you the thing rather than how well it was made, and it comes only '
+ 'from Orvaken Combine, Rasken and Heskard — the scrappers, the hackers and the '
+ 'technologists, the three manufacturers with a reason to move something off the manifest. Black is '
+ 'darker than the screen it is drawn on, so a contraband plate has no visible ground at all: '
+ 'only a bone edge, the shape of a part with nothing filled in.</p>',

'<h2>Keywords</h2>',
'<p class="note">Every word a card can print, and what the game says it means. '
+ 'Collected from the cards themselves — <code>CardData.keywords()</code> is the '
+ 'only place a keyword is defined, so this cannot drift from what a player is '
+ 'told. A keyword no card uses yet does not appear here, because nothing has '
+ 'asked for its explanation.</p>',
'<div class="scroll"><table><thead><tr><th>Keyword</th><th>What it does</th>'
+ '</tr></thead><tbody>' + wordRows + '</tbody></table></div>',

'<h2>What each manufacturer owes</h2>',
'<div class="scroll"><table><thead><tr><th>Manufacturer</th><th class="n">Parts</th>'
+ '<th class="n">Cards</th><th class="n">Want</th><th class="n">Short</th><th>Progress</th>'
+ '</tr></thead><tbody>' + tally + '</tbody></table></div>',

'<h2>Every part</h2>',
'<div class="filters">',
'<div class="set" data-k="manufacturer"><span class="lbl">Manufacturer</span>'
+ '<button data-v="all" data-on="1">All</button>'
+ manufacturers.map(function(h){
    return '<button data-v="' + esc(h.name) + '">' + esc(h.short) + '</button>';
  }).join('') + '</div>',
'<div class="set" data-k="rarity"><span class="lbl">Grade</span>'
+ '<button data-v="all" data-on="1">All</button>'
+ RAR.slice(0, 7).map(function(r){
    return '<button data-v="' + r + '">' + r + '</button>';
  }).join('') + '</div>',
'<div class="set" data-k="slot"><span class="lbl">Slot</span>'
+ '<button data-v="all" data-on="1">All</button>'
+ ['weapon','system','utility'].map(function(s){
    return '<button data-v="' + s + '">' + s.charAt(0).toUpperCase() + s.slice(1) + '</button>';
  }).join('') + '</div>',
'<div class="set" data-k="sort"><span class="lbl">Sort</span>'
+ '<button data-v="manufacturer" data-on="1">By manufacturer</button>'
+ '<button data-v="cells">By cells</button></div></div>',
'<p class="note"><b>The number beside a card is what it costs</b> — energy on '
+ 'the left, heat on the right in orange. <code>1 | 1°</code> is one energy and '
+ 'one heat; a card with nothing on the right costs no heat at all, which for '
+ 'Graevor ballistics is most of them.</p>',
'<p class="note"><b>Pair</b> on a plate means the part grants <b>two copies of '
+ 'one card</b> rather than two different ones — how a part says <i>this is the '
+ 'only thing I do, and I do it twice</i>. It is right for the parts whose flavour '
+ 'already says so, and the target is about one in four. <b>REACTOR +2</b> is what '
+ 'a coupling raises the reactor LEVEL by, and the level decides everything — '
+ 'three cells per level, and a point of energy where the step falls. The cells it '
+ 'leaves free after powering itself are in the table further down.</p>',
'<p class="showing"><b id="shown">' + MODS.length + '</b> of ' + MODS.length
+ ' showing &middot; the plate is the part’s real footprint in the hold</p>',
'<div id="by-manufacturer">' + manufacturerSections + '</div>',
'<div id="by-cells" class="hide">' + sizeSections + '</div>',

'<h2>Power by grade</h2>',
'<p class="note">Does a grade buy more than the one below it? Bars are average '
+ 'power, scored off what each card PRINTS. <b>Efficiency</b> is power per point '
+ 'of cost (energy, plus heat at seven tenths) — a flat column there means a '
+ 'grade buys more <i>and</i> costs more, which is the healthy shape.</p>',
'<div class="scroll"><table class="chart"><thead><tr><th>Grade</th><th></th>'
+ '<th class="n">Power</th><th class="n">Cost</th><th class="n">Per cost</th>'
+ '<th class="n">Cards</th><th class="n">Unread</th></tr></thead><tbody>'
+ gradeChart + '</tbody></table></div>',
'<p class="note"><b>Unread is the honesty column.</b> It counts sentences the '
+ 'scorer did not recognise. An earlier version had no such column and scored six '
+ 'real cards at zero — Brace from heat, Negate, both drone verbs, Evoke, and '
+ 'discard for credits — which reads as <i>those cards are weak</i> when it means '
+ '<i>this cannot read them</i>. A bar with unread cards under it is a bar not to '
+ 'trust. The weights are judgement and this is a shape check, not a tuning '
+ 'instrument.</p>',
'<h2>What each part does to the ship</h2>',
'<p class="note">A part’s <b>grade</b> decides how far it moves a gauge and its '
+ '<b>name</b> decides which one — common and uncommon move nothing, rare +1, epic '
+ '+2, legendary +3, exotic +3 and a price elsewhere, artifact +4, contraband +2.</p>',
'<p class="note"><b>A gauge is one number.</b> THERMAL raises how much heat you '
+ 'hold and how fast you lose it. MANEUVER raises dodge and initiative. A part '
+ 'says +1 and both halves move, because those are not two things you weigh '
+ 'separately while reading one bar. Reactor capacity is the exception and keeps '
+ 'its own rule, being the gauge that decides how much you can install at all.</p>',
'<div class="scroll"><table><thead><tr><th>Part</th><th>Grade</th><th>Gauge</th>'
+ '<th class="n">Pips</th><th>Price</th></tr></thead><tbody>' + passiveRows
+ '</tbody></table></div>',

'<h2>Every card, sorted by what it does</h2>',
'<p class="note">Sorted by <b>effect</b>, not by name — so two cards that do the same '
+ 'thing sit next to each other instead of eleven screens apart, which is the only reason the '
+ 'earlier duplicates were ever visible at all. Cost is energy, with heat after it in orange.</p>',
'<div class="scroll"><table><thead><tr><th>Card</th><th class="n">Cost</th><th>Effect</th>'
+ '<th>Grade</th><th>Granted by</th></tr></thead><tbody>' + cardRows + '</tbody></table></div>',

'<h2>Cards more than one part hands you</h2>',
'<p class="note">A shared vocabulary is the point — it is what lets a part be a '
+ '<b>combination</b> rather than a verb with a name on it. These are deliberate. The '
+ 'duplicates above were not.</p>',
'<div class="scroll"><table><thead><tr><th>Card</th><th>Effect</th><th class="n">Parts</th>'
+ '<th>Granted by</th></tr></thead><tbody>' + sharedRows + '</tbody></table></div>',

'<h2>Malfunctions</h2>',
'<p class="note">Not modules — that was a bug once. They arrive unasked, cost a hand '
+ 'slot, and charge you at the <b>end of your turn</b>, which makes them a question rather '
+ 'than a tax: you are holding something that will cost you, and you have a turn to find a '
+ 'way to throw it away.</p>',
'<div class="scroll"><table><thead><tr><th>Malfunction</th><th>Effect</th><th>Keywords</th>'
+ '</tr></thead><tbody>' + junkRows + '</tbody></table></div>',
'</div>',
'<script>' + JS + '</scr' + 'ipt>'
].join(NL);

fs.writeFileSync(OUT, HTML, 'utf8');
console.log('wrote ' + OUT + ' (' + HTML.length + ' bytes) from ' + SRC);
console.log('twins', twins.length, '| forks', forks.length, '| unique cards', CARDS.length,
  '| shared', SHARED.length, '| shortfall', shortfall);
