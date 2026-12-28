// Zet de figuur, de toestellen en de bewegingen om naar bestanden die de app kan lezen.
//   node app_uit.js ../../../../assets/figure      (daarna: python app_stil.py)
// Een beweging is een rij houdingen van boven naar onder. Per bot alleen een draaiing; de plaatsen volgen uit het skelet.
const fs = require('fs'), path = require('path'), zlib = require('zlib');
globalThis.window = globalThis; for (const f of ['beweeg', 'toestellen', 'houding', 'oefeningen', 'spieren', 'bewegingen', 'figuur']) require('./' + f + '.js');
const uit = process.argv[2], B = globalThis.FitBeweeg, F = globalThis.FitFiguur, info = JSON.parse(fs.readFileSync(path.join(__dirname, 'figuur.json'), 'utf8'));
fs.mkdirSync(uit, { recursive: true });
const totaal = [0, 0], zet = (n, b) => { fs.writeFileSync(path.join(uit, n), b); totaal[0] += b.length; totaal[1] += zlib.gzipSync(b, { level: 9 }).length; };
zet('figure.bin', fs.readFileSync(path.join(__dirname, 'figuur.bin')));

// Ouders eerst, zodat het skelet in een keer doorgerekend kan worden.
const orde = [], doe = (b) => { if (orde.includes(b)) return; if (info.ouder[b]) doe(info.ouder[b]); orde.push(b); }; info.bot.forEach(doe);
const G = globalThis.FitToestel.vormen(), KLEUR = { huid: 'skin', stof: 'cloth', schoen: 'shoe', zool: 'sole', staal: 'steel', schijf: 'plate', kussen: 'pad', haar: 'hair', spier: 'muscle' }, NAAM = { donker: 'dark', licht: 'light' }, kop = { vertices: info.punten, stride: info.stap, indices: info.index, muscles: info.spieren, order: orde.map((b) => info.bot.indexOf(b)), parent: info.bot.map((b) => (info.ouder[b] ? info.bot.indexOf(info.ouder[b]) : -1)), rest: info.bot.map((b) => info.rust[b][0]), equipmentVertices: G.f.length / 7, equipmentIndices: G.i.length, shapes: Object.fromEntries(Object.entries(G.vorm).map(([k, v]) => [k, [v.van, v.tot - v.van]])), themes: Object.fromEntries(Object.entries(F.THEMES).map(([k, t]) => [NAAM[k], Object.fromEntries(Object.entries(t).map(([a, v]) => [KLEUR[a] || a, v]))])) };
zet('figure.json', Buffer.from(JSON.stringify(kop)));
zet('equipment.bin', Buffer.concat([Buffer.from(G.f.buffer), Buffer.from(G.i.buffer)]));
// Dezelfde tekencode als in de browser; alleen de plaatsen komen hier als hele getallen binnen.
const om = (s) => s.replace('huid(p,n,b,w,P,N)', 'huid(p/16000.,n,b,w,P,N)').replace('vZ=p.y', 'vZ=uKind==0?p.y/16000.:p.y');
zet('shaders.json', Buffer.from(JSON.stringify({ ...Object.fromEntries(Object.entries(F.GLSL).map(([k, s]) => [k, om(s)])), DF: '#version 300 es\nprecision highp float; void main(){}' })));

const M = globalThis.FitBewegingen(info, B.maak(info)), rond = (x) => +x.toFixed(5);
// Snelle sprongen en wissels: met 32 standen gaan de handen of voeten er merkbaar naast.
const FIJN = new Set('alternate_leg_bound atlas_trainer bear_crawl_sled bench_jump bench_sprint box_jump_multi box_shuffle box_skip carioca circus_bell clock_pushup db_seated_box_jump depth_jump_leap double_leg_butt_kick drop_push frog_hops front_box_jump front_cone_hops hurdle_hops inchworm incline_depth_jump kb_pass_legs keg_load kipping_muscle_up kneeling_jump_squat lateral_bound lateral_box_jump lateral_cone_hops linear_depth_jump london_bridges looking_at_ceiling lunge_pass_through lunge_sprint med_kneeling_push one_arm_open_palm_clean open_palm_clean plyo_kb_pushup quick_leap rope_climb sandbag_load scissors_jump side_hop_sprint side_long_jump single_leg_butt_kick single_leg_hop single_leg_lateral_hop single_leg_pushoff sled_overhead_walk sledgehammer split_jump split_squat_jumps standing_long_jump step_mill stride_jump stride_jump_crossover tire_flip turkish_getup_lunge turkish_getup_squat'.split(' '));
// Met een derde woord als 1/4 maakt hij alleen dat deel van de bewegingen; zo kunnen er vier naast elkaar lopen.
const [deel, delen] = (process.argv[3] || '1/1').split('/').map(Number);
for (const [naam, m] of Object.entries(M).filter((_, i) => i % delen === deel - 1)) {
  // Een lange ronde (om de beurt links en rechts) heeft twee keer zoveel standen nodig.
  const N = FIJN.has(naam) || (m.tijd.length === 1 && m.duur > 2) ? 64 : 32, K = [], vast = [], dingen = [];
  for (let i = 0; i <= N; i++) { const S = m.pose(i / N); K.push(info.bot.map((b, j) => { let q = S.q[b]; if (i && B.dot(q, K[i - 1][j]) + q[3] * K[i - 1][j][3] < 0) q = q.map((x) => -x); return q; })); vast.push(S.p.pelvis); S.ding.forEach((t, j) => { let q = t.q; const v = dingen[j] = dingen[j] || { shape: t.v, at: [] }, w = v.at[i - 1]; if (w && q.reduce((a, x, c) => a + x * w[3 + c], 0) < 0) q = q.map((x) => -x); v.at.push([...t.p, ...q, t.s || 1].map(rond)); }); }
  for (const t of dingen) if (t.at.every((v) => v.every((x, c) => Math.abs(x - t.at[0][c]) < 1e-5))) t.at = [t.at[0]];
  const I = new Int16Array((N + 1) * info.bot.length * 4); let k = 0;
  for (let j = 0; j < info.bot.length; j++) for (let c = 0; c < 4; c++) for (let i = 0; i <= N; i++) I[k++] = Math.round(K[i][j][c] * 32000);
  // De nekspier kwam er later bij: ze staat alleen in de bestanden die haar gebruiken, dan blijven de andere gelijk.
  const werk = info.spieren.map((s) => m.spier[s] || 0); while (werk.length > 16 && !werk[werk.length - 1]) werk.pop();
  const kopje = Buffer.from(JSON.stringify({ name: m.naam, steps: N + 1, seconds: m.tijd, muscles: werk, camera: m.cam, floor: m.vloer, things: dingen, pelvis: vast.map((v) => v.map(rond)) }));
  const l = Buffer.alloc(4); l.writeUInt32LE(kopje.length + (kopje.length % 2)); zet(naam + '.move', Buffer.concat([l, kopje, Buffer.from(kopje.length % 2 ? ' ' : ''), Buffer.from(I.buffer)]));
  // Hoe ver wijkt de versie voor de app af van de regels zelf?
  let ergst = [0]; for (let t = 0; t <= 200; t++) { const d = t / 200, S = m.pose(d), f = Math.min(N - 1, Math.floor(d * N)), u = d * N - f, q = info.bot.map((b, j) => { const v = K[f][j].map((x, c) => x * (1 - u) + K[f + 1][j][c] * u), l = Math.hypot(...v); return v.map((x) => x / l); }), p = {};
    for (const b of orde) { const j = info.bot.indexOf(b), o = info.ouder[b], r = info.rust[b][0]; p[b] = o ? B.add(p[o], B.rot(q[info.bot.indexOf(o)], B.sub(r, info.rust[o][0]))) : [0, 1, 2].map((c) => vast[f][c] * (1 - u) + vast[f + 1][c] * u); const e = B.len(B.sub(p[b], S.p[b])); if (e > ergst[0]) ergst = [e, b, d]; } }
  if (ergst[0] > .004) console.log(naam, 'grootste afwijking mm', (ergst[0] * 1000).toFixed(2), ergst[1], ergst[2]);
}
console.log(Object.keys(M).length, 'bewegingen, bytes', totaal[0], 'ingepakt', totaal[1]);
