// FitLog, ronde 19: bewegingen voor de figuur, berekend uit regels.
// Meters. x = opzij, y = omhoog, z = waar de figuur naar kijkt. Elke pose geeft per bot een draaiing en een plaats.
(function (W) {
  'use strict';
  const V = (x, y, z) => [x, y, z], add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
  const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], len = (a) => Math.sqrt(dot(a, a));
  const nrm = (a) => mul(a, 1 / (len(a) || 1)), cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const mix = (a, b, t) => a + (b - a) * t, rad = (d) => d * Math.PI / 180, perp = (a, n) => sub(a, mul(n, dot(a, n)));
  // Draaiingen als quaternion [x, y, z, w].
  const qm = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
  const qc = (q) => [-q[0], -q[1], -q[2], q[3]], as = (n, a) => { n = nrm(n); const s = Math.sin(a / 2); return [n[0] * s, n[1] * s, n[2] * s, Math.cos(a / 2)]; };
  const rot = (q, v) => { const u = q.slice(0, 3), t = mul(cross(u, v), 2); return add(add(v, mul(t, q[3])), cross(u, t)); };
  // Draaiing die het assenstelsel (d, h) naar (D, H) brengt; h en H worden haaks gemaakt.
  function frame(d, h, D, H) {
    const A = [nrm(d), nrm(perp(h, nrm(d)))], B = [nrm(D), nrm(perp(H, nrm(D)))]; A.push(cross(A[0], A[1])); B.push(cross(B[0], B[1]));
    const m = (r, c) => B[0][r] * A[0][c] + B[1][r] * A[1][c] + B[2][r] * A[2][c], t = m(0, 0) + m(1, 1) + m(2, 2); let q;
    if (t > 0) { const s = 2 * Math.sqrt(t + 1); q = [(m(2, 1) - m(1, 2)) / s, (m(0, 2) - m(2, 0)) / s, (m(1, 0) - m(0, 1)) / s, s / 4]; }
    else { const i = m(0, 0) > m(1, 1) && m(0, 0) > m(2, 2) ? 0 : m(1, 1) > m(2, 2) ? 1 : 2, j = (i + 1) % 3, k = (i + 2) % 3, s = 2 * Math.sqrt(1 + m(i, i) - m(j, j) - m(k, k)); q = [0, 0, 0, (m(k, j) - m(j, k)) / s]; q[i] = s / 4; q[j] = (m(j, i) + m(i, j)) / s; q[k] = (m(k, i) + m(i, k)) / s; }
    return q;
  }
  /// Het deel van draaiing [q] rond as [n].
  function twist(q, n) { const p = dot(q, n), l = Math.hypot(p, q[3]); let a = 2 * Math.atan2(p / l, q[3] / l); if (a > Math.PI) a -= 2 * Math.PI; if (a < -Math.PI) a += 2 * Math.PI; return a; }

  function maak(info) {
    const R = info.rust, K = {}, SX = { l: 1, r: -1 };
    const L = { dij: len(sub(R.calf_l[0], R.thigh_l[0])), scheen: len(sub(R.foot_l[0], R.calf_l[0])), boven: len(sub(R.lowerarm_l[0], R.upperarm_l[0])), onder: len(sub(R.hand_l[0], R.lowerarm_l[0])) };
    for (const s of 'lr') {
      const w = R['hand_' + s][0], d = nrm(sub(R['middle_01_' + s][0], w)), a = nrm(perp(sub(R['pinky_01_' + s][0], R['index_01_' + s][0]), d));
      let n = cross(d, a); const tip = perp(sub(R['middle_03_' + s][1], R['middle_01_' + s][0]), d); if (dot(n, tip) < 0) n = mul(n, -1);
      K[s] = { d, a, n, g: len(sub(R['middle_01_' + s][0], w)) };
    }
    // Eén skelet in één houding opbouwen.
    function skelet() {
      const q = {}, p = {}, S = { q, p };
      S.zet = (b, Q, P) => { q[b] = Q; p[b] = P || add(p[info.ouder[b]], rot(q[info.ouder[b]], sub(R[b][0], R[info.ouder[b]][0]))); };
      S.punt = (b, v) => add(p[b], rot(q[b], sub(v, R[b][0])));
      return S;
    }
    function knik(a, c, l1, l2, pool) {
      let d = sub(c, a); const D = Math.min(len(d), (l1 + l2) * 0.9998); d = nrm(d);
      const x = (l1 * l1 - l2 * l2 + D * D) / (2 * D), h = Math.sqrt(Math.max(0, l1 * l1 - x * x)), z = nrm(perp(pool, d));
      return { m: add(add(a, mul(d, x)), mul(z, h)), as: cross(z, d) };
    }
    function been(S, s, an, teen, pool) {
      const h = S.punt('pelvis', R['thigh_' + s][0]), k = knik(h, an, L.dij, L.scheen, pool), r = [R['thigh_' + s][0], R['calf_' + s][0], R['foot_' + s][0]], hr = V(1, 0, 0);
      S.zet('thigh_' + s, frame(sub(r[1], r[0]), hr, sub(k.m, h), k.as), h);
      S.zet('calf_' + s, frame(sub(r[2], r[1]), hr, sub(an, k.m), k.as), k.m);
      const vr = sub(R['ball_' + s][0], r[2]); S.zet('foot_' + s, frame(V(0, 1, 0), V(vr[0], 0, vr[2]), V(0, 1, 0), teen), an); S.zet('ball_' + s, S.q['foot_' + s]);
      S.knie = S.knie || {}; S.knie[s] = [h, k.m, an];
    }
    // De arm van de schouder naar een stang op [g]; de hand wijst naar [hd], de handpalm naar [hn].
    function arm(S, s, g, hd, hn, pool, krul) {
      const H = K[s], sh = S.p['upperarm_' + s] || S.punt('clavicle_' + s, R['upperarm_' + s][0]);
      hd = nrm(hd); hn = nrm(perp(hn, hd)); const w = sub(sub(g, mul(hd, H.g * .80)), mul(hn, .0375)), k = knik(sh, w, L.boven, L.onder, pool);
      const u0 = sub(R['lowerarm_' + s][0], R['upperarm_' + s][0]), f0 = sub(R['hand_' + s][0], R['lowerarm_' + s][0]), h0 = nrm(cross(nrm(u0), nrm(f0)));
      S.zet('upperarm_' + s, frame(u0, h0, sub(k.m, sh), k.as), sh);
      const ub = nrm(sub(k.m, sh)), qr = S.q['clavicle_' + s], ts = twist(qm(S.q['upperarm_' + s], qc(qr)), ub);
      S.zet('schouder_' + s, qm(as(ub, -ts), S.q['upperarm_' + s]), sh);
      const fa = nrm(sub(w, k.m)), Q = frame(f0, h0, fa, k.as), QH = frame(H.d, H.n, hd, hn), tw = twist(qm(QH, qc(Q)), fa);
      S.zet('lowerarm_' + s, Q, k.m); S.zet('polsdraai_' + s, qm(as(fa, tw), Q), k.m); S.zet('hand_' + s, QH, w);
      const om = cross(hd, hn);
      // Elk kootje sluit tot het de stang raakt: straal van de stang plus de halve dikte van een vinger.
      const afst = (a, b) => { const A = [a[1] - g[1], a[2] - g[2]], D = [b[1] - a[1], b[2] - a[2]], t = Math.max(0, Math.min(1, -(A[0] * D[0] + A[1] * D[1]) / (D[0] * D[0] + D[1] * D[1] || 1))); return Math.hypot(A[0] + D[0] * t, A[1] + D[1] * t); };
      const sluit = (naam, as3, dik, start, max) => { const v0 = rot(QH, sub(R[`${naam}_01_${s}`][1], R[`${naam}_01_${s}`][0])), zij = cross(hn, hd); let q0 = qm(as(hn, -.8 * Math.atan2(dot(v0, zij), dot(v0, hd))), QH); for (let j = 1; j <= 3; j++) { const b = `${naam}_0${j}_${s}`, v = sub(R[b][1], R[b][0]), ou = info.ouder[b], P0 = add(S.p[ou], rot(S.q[ou], sub(R[b][0], R[ou][0]))); let a = start[j - 1]; while (a < max[j - 1] && afst(P0, add(P0, rot(qm(as(as3, rad(a + 2)), q0), v))) > dik) a += 2; q0 = qm(as(as3, rad(a * krul)), q0); S.zet(b, q0, P0); } };
      for (const [f, dik] of [['index', .0235], ['middle', .0240], ['ring', .0235], ['pinky', .0220]]) sluit(f, om, dik, [0, 0, 0], [80, 105, 80]);
      // De duim gaat onder de stang door en sluit aan de voorkant.
      const bi = nrm(rot(QH, mul(H.a, -1))), doel = [add(add(mul(hn, .55), mul(hd, .30)), mul(bi, .75)), add(add(mul(hn, 1), mul(hd, .12)), mul(bi, .10)), add(mul(hn, .30), mul(hd, 1))]; let qt = QH;
      doel.forEach((t, j) => { const b = `thumb_0${j + 1}_${s}`, v = nrm(rot(qt, sub(R[b][1], R[b][0]))), n = cross(v, nrm(t)); if (len(n) > 1e-6) qt = qm(as(n, Math.atan2(len(n), dot(v, nrm(t)))), qt); S.zet(b, qt); });
      S.arm = S.arm || {}; S.arm[s] = { sh, el: k.m, w, tw, ts };
    }
    const nekZ = (y) => { const n = info.maten.nek; let i = 0; while (i < n.length - 2 && n[i + 1][0] < y) i++; return mix(n[i][1], n[i + 1][1], (y - n[i][0]) / (n[i + 1][0] - n[i][0])); };
    const x = (a) => as(V(1, 0, 0), a);

    // ---- squat
    const mid = .045, By = 1.405, Bz = nekZ(1.405) - .0145 - .003;
    function squat(d) {
      const S = skelet(), A = rad(mix(6, 34, Math.pow(d, .85))), Q = rad(mix(-3, 93, d)), tn = rad(18), HX = R.thigh_l[0][0], an = V(.175, R.foot_l[0][1], -.02), T = V(Math.sin(tn), 0, Math.cos(tn));
      const kn = add(an, add(mul(T, L.scheen * Math.sin(A)), V(0, L.scheen * Math.cos(A), 0))), dx = kn[0] - HX, l2 = Math.sqrt(L.dij * L.dij - dx * dx), hp = V(HX, kn[1] + l2 * Math.cos(Q), kn[2] - l2 * Math.sin(Q));
      // De stang blijft boven het midden van de voet: daaruit volgt hoe ver de romp voorover komt.
      const rel = sub(V(HX, By, Bz), R.thigh_l[0]); let lo = -.3, hi = 1.3; for (let i = 0; i < 40; i++) { const m = (lo + hi) / 2; if (hp[2] + rot(x(m), rel)[2] < mid) lo = m; else hi = m; }
      const l = (lo + hi) / 2, U = x(l), P = sub(hp, rot(U, sub(R.thigh_l[0], R.pelvis[0])));
      S.zet('pelvis', U, P); for (const b of ['spine_01', 'spine_02', 'spine_03']) S.zet(b, U);
      const st = S.punt('spine_03', V(0, By, Bz));
      S.zet('neck_01', x(l * .72)); S.zet('head', x(l * .42));
      for (const s of 'lr') { const k = SX[s];
        S.zet('clavicle_' + s, qm(U, qm(as(V(0, 1, 0), k * rad(9)), as(V(0, 0, 1), k * rad(3)))));
        been(S, s, V(k * an[0], an[1], an[2]), V(k * T[0], 0, T[2]), V(k * T[0], .0, T[2]));
        arm(S, s, V(k * .385, st[1], st[2]), rot(U, V(k * -.12, 1, -.30)), rot(U, V(0, .30, 1)), rot(U, V(k * .10, -1, -.55)), 1); }
      S.stang = st; S.romp = l; return S;
    }
    // ---- bench press
    const PAD = .432, RUG = PAD - info.maten.rug - .006;
    function bench(d) {
      const S = skelet(), N = x(-Math.PI / 2), zP = .47; // liggen: omhoog wordt naar achter, voor wordt boven
      const boog = rad(3), P = V(0, RUG + (R.pelvis[0][2]) , zP);
      S.zet('pelvis', qm(N, x(-boog)), P); S.zet('spine_01', qm(N, x(-boog * .3))); S.zet('spine_02', qm(N, x(boog * .6))); S.zet('spine_03', qm(N, x(boog)));
      S.zet('neck_01', qm(N, x(rad(-24)))); S.zet('head', qm(N, x(rad(-3))));
      const T = rad(14);
      for (const s of 'lr') { const k = SX[s];
        S.zet('clavicle_' + s, qm(S.q.spine_03, qm(as(V(0, 1, 0), k * rad(12)), as(V(0, 0, 1), k * rad(-5)))));
        been(S, s, V(k * .235, R.foot_l[0][1], zP + .335), V(k * Math.sin(T), 0, Math.cos(T)), V(k * .22, 1, .55)); }
      const sh = S.punt('clavicle_l', R.upperarm_l[0]);
      // Van boven de schouders in een lichte boog naar de onderkant van de borst.
      const borst = S.punt('spine_03', V(0, 1.225, .139)), top = V(0, sh[1] + S.top, 0);
      const gx = .375, reik = (L.boven + L.onder) * .992, dx = gx - .01 - sh[0], hoog = sh[1] + Math.sqrt(reik * reik - dx * dx) + .085;
      const by = mix(hoog, borst[1] + .0145 + .004, d), bz = mix(sh[2] + .005, borst[2], Math.pow(d, .8));
      for (const s of 'lr') { const k = SX[s]; arm(S, s, V(k * gx, by, bz), V(k * -.10, .80, -.60), V(0, .60, .80), V(k * .80, -1, .95), 1); }
      S.stang = V(0, by, bz); return S;
    }
    const zacht = (t) => t * t * t * (t * (t * 6 - 15) + 10);
    function fase(s, T) { const [a, b, c] = T; if (T.length === 1) return s / a; if (s < a) return zacht(s / a); s -= a; if (s < b) return 1; s -= b; return s < c ? 1 - zacht(s / c) : 0; }
    const M = {
      squat: { naam: 'Barbell Squat', pose: squat, tijd: [1.5, .2, 1.1, .4], spier: { quadriceps: 1, bil: .4, hamstrings: .4, kuit: .4, onderrug: .4 }, cam: { yaw: 42, pitch: 9, at: [0, .85, -.02], fov: 22.4, dist: 5.2 }, vloer: [0, .02, 1.02] },
      bench: { naam: 'Barbell Bench Press', pose: bench, tijd: [1.4, .2, 1, .4], spier: { borst: 1, triceps: .4, schouders: .4 }, cam: { yaw: 40, pitch: 27, at: [0, .53, .14], fov: 22.6, dist: 5.2 }, vloer: [0, .16, 1.22], bank: true },
    };
    for (const m of Object.values(M)) m.duur = m.tijd.reduce((a, b) => a + b, 0);
    return { MOVES: M, fase, L, K, R, rot, len, sub, dot, nrm, PAD, frame, twist, knik, skelet, zacht, nekZ };
  }
  W.FitBeweeg = { maak, rot, qm, as, cross, sub, add, mul, nrm, dot, len, rad };
})(typeof window === 'undefined' ? globalThis : window);
