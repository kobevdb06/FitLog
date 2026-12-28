// Rekent elke beweging na: bereikt elke hand zijn greep, zakt er niets door de vloer of de kussens, en beweegt alles vloeiend?
//   node meet.js [beweging ...]
const fs = require('fs'), path = require('path'), D = __dirname;
for (const f of ['beweeg', 'toestellen', 'houding', 'oefeningen', 'spieren', 'bewegingen']) require('./' + f + '.js');
const info = JSON.parse(fs.readFileSync(path.join(D, 'figuur.json'))), B = globalThis.FitBeweeg, G = B.maak(info), M = globalThis.FitBewegingen(info, G), vormen = globalThis.FitToestel.vormen();
const buf = fs.readFileSync(path.join(D, 'figuur.bin')), st = info.stap, qc = (q) => [-q[0], -q[1], -q[2], q[3]], N = 3, P = [];
for (let i = 0; i < info.punten; i += N) { const o = i * st, w = []; for (let k = 0; k < 4; k++) if (buf[o + 16 + k]) w.push([info.bot[buf[o + 12 + k]], buf[o + 16 + k] / 255]); P.push({ p: [0, 1, 2].map((k) => buf.readInt16LE(o + k * 2) / 16000), w }); }
const huid = (S) => P.map(({ p, w }) => [w.reduce((a, [b, g]) => B.add(a, B.mul(S.punt(b, p), g)), [0, 0, 0]), w[0][0]]);
const vraag = process.argv.slice(2); let fout = 0;
for (const [id, m] of Object.entries(M)) { if (vraag.length && !vraag.includes(id)) continue;
  const meld = [], z = (t) => meld.push(t); let ruk = [0, '', 0], pp = null, mis = 0, voet = 0, pols = 0, vloer = [9, ''], sprong = 0, prev = null, kus = {};
  for (const d of [0, .1, .25, .4, .5, .6, .75, .9, 1]) { const S = m.pose(d);
    voet = Math.max(voet, S.voetmis || 0); if (S.arm && S.arm.l.g) for (const s of 'lr') { mis = Math.max(mis, S.arm[s].mis); if (S.arm[s].ga) pols = Math.max(pols, S.arm[s].pols); }
    if (![0, .5, 1].includes(d)) continue; const H = huid(S); for (const [p, b] of H) if (p[1] < vloer[0]) vloer = [p[1], b + ' bij ' + d];
    for (const t of S.ding) for (const [i, k] of vormen.vorm[t.v].dozen.entries()) { const c = B.add(t.p, B.rot(t.q, k.c)), q = B.qm(t.q, k.q); let diep = -9, wie = ''; for (const [p, b] of H) { const v = B.rot(qc(q), B.sub(p, c)), g = [0, 1, 2].map((a) => k.h[a] - Math.abs(v[a])), e = Math.min(...g); if (e > diep) { diep = e; wie = b; } } const n = t.v + i; if (!kus[n] || diep > kus[n][0]) kus[n] = [diep, wie + ' bij ' + d]; } }
  for (let i = 0; i <= 60; i++) { const S = m.pose(i / 60), nm = [...info.bot, ...S.ding.map((t) => t.v)], e = [...info.bot.map((b) => S.punt(b, info.rust[b][1])), ...S.ding.map((t) => t.p)]; if (pp) e.forEach((p, j) => { const v = B.len(B.sub(B.add(p, pp[j]), B.mul(prev[j], 2))); if (v > ruk[0]) ruk = [v, nm[j], i / 60]; }); pp = prev; if (e.some((p) => p.some((x) => !isFinite(x)))) z('geen getal'); if (prev) e.forEach((p, j) => { const v = B.len(B.sub(p, prev[j])); if (v > sprong) sprong = v; }); prev = e; }
  if (voet > .004) z('voet mist zijn plek ' + (voet * 1000).toFixed(0) + ' mm'); if (mis > .004) z('hand mist greep ' + (mis * 1000).toFixed(0) + ' mm'); if (pols > 56) z('pols ' + pols.toFixed(0) + ' gr'); if (vloer[0] < -.018) z('onder de vloer ' + (vloer[0] * 1000).toFixed(0) + ' mm ' + vloer[1]); if (sprong > .075) z('schokt ' + (sprong * 1000).toFixed(0) + ' mm');
  if (ruk[0] > .010) z(`ruk ${(ruk[0] * 1000).toFixed(0)} mm ${ruk[1]} bij ${ruk[2].toFixed(2)}`);
  for (const [n, [diep, wie]] of Object.entries(kus)) if (diep > .035 || diep < -.012) z(`${n} ${diep > 0 ? 'zit erin' : 'raakt niet'} ${(diep * 1000).toFixed(0)} mm ${wie}`);
  if (meld.length) { fout++; console.log(id.padEnd(24), meld.join(' | ')); } }
console.log(fout, 'met een opmerking');
