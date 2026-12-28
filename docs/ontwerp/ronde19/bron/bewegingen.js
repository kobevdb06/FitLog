// FitLog, ronde 19: alle bewegingen samen, met hun spieren uit de oefeningenlijst van de app en een camera die past.
(function (W) {
  'use strict';
  W.FitBewegingen = function (info, G) {
    const B = W.FitBeweeg, M = {}, vormen = W.FitToestel.vormen(), rust = [0, 0, 0, 1];
    for (const [id, m] of Object.entries(G.MOVES)) { const f = m.pose; M[id] = { ...m, pose: (d) => { const S = f(d); S.ding = [{ v: 'stang', p: S.stang, q: rust }]; if (m.bank) S.ding.push({ v: 'bank', p: [0, 0, 0], q: rust }); return S; } }; }
    Object.assign(M, W.FitOefening.maak(info, G));
    // De torens en rekken mogen buiten beeld vallen; het lichaam en wat hij vasthoudt niet.
    const MAG = /^(toren|kuittoren|kabel|katrol|roeibank|latbank|mat|rek|vlinder|smith|paal|loopband|kooi|muur|landmijn|hoogband|zwaartouw)$/;
    for (const [id, m] of Object.entries(M)) { m.spier = (W.FitSpieren || {})[id] || m.spier || {}; if (m.vloer) continue;
      const yaw = B.rad(m.cam.yaw), pit = B.rad(m.cam.pitch), dir = [-Math.sin(yaw) * Math.cos(pit), -Math.sin(pit), -Math.cos(yaw) * Math.cos(pit)], rechts = B.nrm(B.cross(dir, [0, 1, 0])), op = B.cross(rechts, dir), P = [];
      for (const d of [0, .25, .5, .75, 1]) { const S = m.pose(d); for (const b of info.bot) { const r = /head|spine|pelvis|thigh/.test(b) ? .11 : .06; for (const p of [S.p[b], S.punt(b, info.rust[b][1])]) for (const [x, y, z] of [[r, 0, 0], [-r, 0, 0], [0, r, 0], [0, -r, 0], [0, 0, r], [0, 0, -r]]) P.push([p[0] + x, Math.max(0, p[1] + y), p[2] + z]); } for (const t of S.ding) if (!MAG.test(t.v)) { const v = vormen.vorm[t.v]; for (let i = v.punten[0]; i < v.punten[1]; i += 3) P.push(B.add(t.p, B.rot(t.q, [vormen.f[i * 7] * (t.s || 1), vormen.f[i * 7 + 1], vormen.f[i * 7 + 2]]))); } }
      // Het midden en de breedte van het beeld: in enkele stappen, want wat dichtbij is lijkt groter.
      const dist = 5.2; let at = [0, .8, 0], half = 1;
      for (let i = 0; i < 6; i++) { let l = 9, h = -9, b = 9, t = -9; const oog = B.sub(at, B.mul(dir, dist)); for (const p of P) { const v = B.sub(p, oog), z = B.dot(v, dir), x = B.dot(v, rechts) / z, y = B.dot(v, op) / z; l = Math.min(l, x); h = Math.max(h, x); b = Math.min(b, y); t = Math.max(t, y); } at = B.add(at, B.add(B.mul(rechts, (l + h) / 2 * dist), B.mul(op, (b + t) / 2 * dist))); half = Math.max((h - l) / 2 / 1.333, (t - b) / 2); }
      const S0 = m.pose(0), S1 = m.pose(1), X = [], Z = []; for (const S of [S0, S1]) for (const b of info.bot) { X.push(S.p[b][0]); Z.push(S.p[b][2]); }
      const cx = (Math.min(...X) + Math.max(...X)) / 2, cz = (Math.min(...Z) + Math.max(...Z)) / 2;
      Object.assign(m.cam, { at: at.map((x) => +x.toFixed(3)), dist, fov: +(2 * Math.atan(Math.max(half * 1.07, .16)) / B.rad(1)).toFixed(2) }); m.vloer = [+cx.toFixed(2), +cz.toFixed(2), +Math.max(.95, (Math.max(...Z) - Math.min(...Z)) / 2 + .35, (Math.max(...X) - Math.min(...X)) / 2 + .35).toFixed(2)];
    }
    return M;
  };
})(typeof window === 'undefined' ? globalThis : window);
