// FitLog, ronde 19: van een korte beschrijving naar een houding. Romp, benen en armen worden opgelost naar waar
// voeten en handen moeten zijn; pols, schouderblad en vingers volgen daaruit. Hoeken in graden, plaatsen in meters.
(function (W) {
  'use strict';
  const B = W.FitBeweeg, T = W.FitToestel, { rot, qm, as, cross, sub, add, mul, nrm, dot, len, rad } = B, { boog, X, Y, Z } = T;
  const V = (x, y, z) => [x, y, z], mix = (a, b, t) => a + (b - a) * t, mixv = (a, b, t) => a.map((x, i) => mix(x, b[i], t)), klem = (x, a, b) => Math.max(a, Math.min(b, x));
  const qc = (q) => [-q[0], -q[1], -q[2], q[3]], SX = { l: 1, r: -1 };
  const slerp = (a, b, t) => { let d = dot(a, b) + a[3] * b[3]; if (d < 0) { b = b.map((x) => -x); d = -d; } const q = a.map((x, i) => x * (1 - t) + b[i] * t), l = Math.hypot(...q); return q.map((x) => x / l); };

  function maak(info, G) {
    const { frame, twist, knik, skelet, L, K, R } = G, HX = R.thigh_l[0][0], HEUP = V(0, R.thigh_l[0][1], R.thigh_l[0][2]), ENKEL = R.foot_l[0][1];
    const RM = L.boven + L.onder + K.l.g * .8, UIT = {}, perp = (a, n) => sub(a, mul(n, dot(a, n)));
    for (const s of 'lr') { const H = K[s]; UIT[s] = Math.sign(dot(H.n, cross(H.d, mul(H.a, -1)))); }

    // ---- een been: ofwel naar een enkel, ofwel met hoeken vanuit het bekken
    function been(S, s, o) {
      const k = SX[s], h = S.punt('pelvis', R['thigh_' + s][0]), r = [R['thigh_' + s][0], R['calf_' + s][0], R['foot_' + s][0]], hr = V(1, 0, 0); let m, an, asv, plat = false;
      if (o.hoek) { const [fl, ab, dr] = o.hoek, q = qm(S.q.pelvis, qm(Z(k * ab), qm(X(-fl), Y(k * (dr || 0))))), d = rot(q, V(0, -1, 0)); asv = rot(q, V(1, 0, 0)); m = add(h, mul(d, L.dij)); an = add(m, mul(rot(as(asv, rad(o.knie || 0)), d), L.scheen)); }
      else { an = V(k * o.voet[0], o.voet[1], o.voet[2]); const tq = Y(k * (o.teen || 0)); plat = !o.zool;
        if (o.hiel) { const v = rot(tq, V(0, R.ball_l[0][1] - ENKEL, R.ball_l[0][2] - R.foot_l[0][2])), bal = add(an, v), ax = rot(tq, V(1, 0, 0)); an = add(bal, rot(as(ax, rad(o.hiel)), mul(v, -1))); }
        const kn = o.knie || [0, 0, 1], pool = Array.isArray(kn) ? V(k * kn[0], kn[1], kn[2]) : kn; const u = knik(h, an, L.dij, L.scheen, o.teen && !o.knie ? rot(tq, V(0, 0, 1)) : pool); m = u.m; asv = u.as; const doel = an; an = add(m, mul(nrm(sub(an, m)), L.scheen)); S.voetmis = Math.max(S.voetmis || 0, len(sub(doel, an))); }
      S.zet('thigh_' + s, frame(sub(r[1], r[0]), hr, sub(m, h), asv), h); S.zet('calf_' + s, frame(sub(r[2], r[1]), hr, sub(an, m), asv), m);
      const vr = sub(R['ball_' + s][0], r[2]), VR = V(vr[0], 0, vr[2]); let op, tn, balplat = null;
      if (plat) { const tq = Y(k * (o.teen || 0)), ax = rot(tq, V(1, 0, 0)), hq = as(ax, rad(o.hiel || 0)); op = rot(hq, V(0, 1, 0)); tn = rot(hq, rot(tq, V(0, 0, 1))); balplat = frame(V(0, 1, 0), VR, V(0, 1, 0), rot(tq, V(0, 0, 1))); }
      else if (o.zool) { op = o.zool[0]; tn = o.zool[1]; if (o.teen) tn = rot(as(op, rad(k * o.teen)), tn); }
      else { const sd = nrm(sub(m, an)), q = as(asv, rad(o.enkel || 0)); op = rot(q, sd); tn = rot(q, cross(asv, sd)); tn = tn; }
      S.zet('foot_' + s, frame(V(0, 1, 0), VR, op, tn), an); if (o.bal) balplat = frame(V(0, 1, 0), VR, o.bal[0], o.bal[1]); S.zet('ball_' + s, balplat || S.q['foot_' + s]);
      (S.knie = S.knie || {})[s] = [h, m, an];
    }

    // ---- een arm: de hand houdt een staaf vast op [g] met de duim naar [duim], of ligt plat op [g]
    function blad(S, s, u, extra) {
      const k = SX[s], Q = S.q.spine_03, c = rot(qc(Q), u), hoog = Math.asin(klem(c[1], -1, 1)) / rad(1);
      const op = klem((hoog + 35) / 120, 0, 1) * 27 + (extra.op || 0), voor = klem(c[2], -1, 1) * 11 - 5 + (extra.voor || 0);
      S.zet('clavicle_' + s, qm(Q, qm(Y(-k * voor), Z(k * op)))); return S.punt('clavicle_' + s, R['upperarm_' + s][0]);
    }
    function arm(S, s, o) {
      const k = SX[s], H = K[s], sp = (v) => V(k * v[0], v[1], v[2]), E = o.sch || {}, r = o.r == null ? .0145 : o.r;
      let g = o.g ? sp(o.g) : null, ga = o.duim && nrm(sp(o.duim)), pool = sp(o.elleboog || [.3, -1, -.3]);
      if (o.in) { const q = S.q[o.in]; if (g) g = S.punt(o.in, g); if (ga) ga = rot(q, ga); pool = rot(q, pool); }
      let u = o.boven ? nrm(rot(o.in ? S.q[o.in] : [0, 0, 0, 1], sp(o.boven))) : null, sh = blad(S, s, u || nrm(sub(g || add(S.p.spine_03, V(0, -1, 0)), S.punt('spine_03', R['upperarm_' + s][0]))), E), hd, hn, w, kn;
      const v = o.onder ? nrm(rot(o.in ? S.q[o.in] : [0, 0, 0, 1], sp(o.onder))) : null;
      if (o.naar) { const n = nrm(rot(o.in ? S.q[o.in] : [0, 0, 0, 1], sp(o.naar))); g = null; u = n; }
      for (let i = 0; i < 8; i++) {
        if (o.boven) { sh = blad(S, s, u, E); const m = add(sh, mul(u, L.boven)); w = add(m, mul(v, L.onder)); let c = cross(u, v); if (len(c) < .05) c = cross(pool, u); kn = { m, as: nrm(c) }; }
        if (o.naar) { sh = blad(S, s, u, E); g = add(sh, mul(u, RM * (o.ver || .985))); }
        if (o.plat) { hd = nrm(sp(o.vinger)); hn = nrm(sp(o.palm)); if (o.in) { hd = rot(S.q[o.in], hd); hn = rot(S.q[o.in], hn); } hn = nrm(perp(hn, hd)); w = sub(sub(g, mul(hd, H.g * .62)), mul(hn, .026)); }
        else { const f = kn ? nrm(sub(w, kn.m)) : nrm(sub(g, sh)); hd = nrm(perp(f, ga)); hn = mul(cross(hd, ga), UIT[s]); if (o.pols) { const a = as(ga, rad(o.pols) * UIT[s]); hd = rot(a, hd); hn = rot(a, hn); } if (!o.boven) w = sub(sub(g, mul(hd, H.g * .80)), mul(hn, .023 + r)); }
        if (!o.boven) { kn = knik(sh, w, L.boven, L.onder, pool); sh = blad(S, s, nrm(sub(kn.m, sh)), E); kn = knik(sh, w, L.boven, L.onder, pool); }
      }
      if (o.boven) g = add(add(w, mul(hd, H.g * .80)), mul(hn, .023 + r));
      const u0 = sub(R['lowerarm_' + s][0], R['upperarm_' + s][0]), f0 = sub(R['hand_' + s][0], R['lowerarm_' + s][0]), h0 = nrm(cross(nrm(u0), nrm(f0)));
      // De plooi van de elleboog wijst naar waar de onderarm heen buigt.
      const hs = kn.as; S.zet('upperarm_' + s, frame(u0, h0, sub(kn.m, sh), hs), sh);
      const ub = nrm(sub(kn.m, sh)), ts = twist(qm(S.q['upperarm_' + s], qc(S.q['clavicle_' + s])), ub); S.zet('schouder_' + s, qm(as(ub, -ts), S.q['upperarm_' + s]), sh);
      const w1 = add(kn.m, mul(nrm(sub(w, kn.m)), L.onder)), fa = nrm(sub(w, kn.m)), Q = frame(f0, h0, fa, hs), QH = frame(H.d, H.n, hd, hn), tw = twist(qm(QH, qc(Q)), fa);
      S.zet('lowerarm_' + s, Q, kn.m); S.zet('polsdraai_' + s, qm(as(fa, tw), Q), kn.m); S.zet('hand_' + s, QH, w1);
      const om = cross(hd, hn), zij = cross(hn, hd), vinger = (naam, hoeken, recht) => { const v0 = rot(QH, sub(R[`${naam}_01_${s}`][1], R[`${naam}_01_${s}`][0])); let q0 = qm(as(hn, -recht * Math.atan2(dot(v0, zij), dot(v0, hd))), QH); hoeken(naam, q0); };
      if (o.plat) { const kr = o.krom == null ? 2 : o.krom; for (const f of ['index', 'middle', 'ring', 'pinky']) vinger(f, (n, q) => { for (let j = 1; j <= 3; j++) { const b = `${n}_0${j}_${s}`, d0 = rot(q, sub(R[b][1], R[b][0])), plat = Math.atan2(dot(d0, hn), dot(d0, hd)); q = qm(as(om, rad(kr) - (kr < 15 ? plat : plat * .4)), q); S.zet(b, q); } }, .3); const bi = nrm(rot(QH, mul(H.a, -1))); let qt = QH; [[.45, .9], [.8, .6], [.95, .35]].forEach(([a, b2], j) => { const b = `thumb_0${j + 1}_${s}`, v2 = nrm(rot(qt, sub(R[b][1], R[b][0]))), t = nrm(add(add(mul(hd, a), mul(bi, b2)), mul(hn, kr > 15 ? .35 : .04))), n = cross(v2, t); if (len(n) > 1e-6) qt = qm(as(n, Math.atan2(len(n), dot(v2, t))), qt); S.zet(b, qt); }); }
      else {
        // Elk kootje sluit tot het de staaf raakt: straal van de staaf plus de halve dikte van een vinger.
        const as2 = nrm(cross(hd, hn)), hart = add(add(w1, mul(hd, H.g * .80)), mul(hn, .023 + r)), afst = (a, b) => { const A = perp(sub(a, hart), as2), D = perp(sub(b, a), as2), t = klem(-dot(A, D) / (dot(D, D) || 1), 0, 1); return len(add(A, mul(D, t))); };
        for (const [f, dik] of [['index', .009], ['middle', .0095], ['ring', .009], ['pinky', .0075]]) vinger(f, (n, q) => { const max = [80, 105, 80]; for (let j = 1; j <= 3; j++) { const b = `${n}_0${j}_${s}`, v1 = sub(R[b][1], R[b][0]), ou = info.ouder[b], P0 = add(S.p[ou], rot(S.q[ou], sub(R[b][0], R[ou][0]))); const ver = (h) => afst(P0, add(P0, rot(qm(as(om, rad(h)), q), v1))); let a = 0; while (a < max[j - 1] && ver(a + 2) > dik + r && !(ver(a) < dik + r + .008 && ver(a + 2) > ver(a) + 1e-5)) a += 2; q = qm(as(om, rad(a)), q); S.zet(b, q, P0); } }, .8);
        const bi = nrm(rot(QH, mul(H.a, -1))), doel = [add(add(mul(hn, .55), mul(hd, .30)), mul(bi, .75)), add(add(mul(hn, 1), mul(hd, .12)), mul(bi, .10)), add(mul(hn, .30), mul(hd, 1))]; let qt = QH;
        doel.forEach((t, j) => { const b = `thumb_0${j + 1}_${s}`, v2 = nrm(rot(qt, sub(R[b][1], R[b][0]))), n = cross(v2, nrm(t)); if (len(n) > 1e-6) qt = qm(as(n, Math.atan2(len(n), dot(v2, nrm(t)))), qt); S.zet(b, qt); });
      }
      const buiging = Math.acos(klem(dot(fa, hd), -1, 1)) / rad(1);
      (S.arm = S.arm || {})[s] = { sh, el: kn.m, w: w1, g, ga, hd, hn, mis: len(sub(w, w1)), tw, ts, pols: buiging };
    }

    /// Zet een hele houding. Benen en armen mogen per kant verschillen ({l, r}) of voor beide gelden.
    function houding(o) {
      const S = skelet(), U = typeof o.kantel === 'number' ? X(o.kantel) : o.kantel || [0, 0, 0, 1]; S.zet('pelvis', U, sub(o.heup, rot(U, sub(HEUP, R.pelvis[0])))); let q = U;
      for (const [b, f] of [['spine_01', .28], ['spine_02', .36], ['spine_03', .36]]) { q = qm(q, qm(Y((o.draai || 0) * f), qm(Z((o.zij || 0) * f), X((o.rug || 0) * f)))); S.zet(b, q); }
      const kop = o.kop ? o.kop : qm(q, qm(Y(o.kijk || 0), X(o.nek || 0))); S.zet('neck_01', slerp(q, kop, .45)); S.zet('head', kop);
      for (const s of 'lr') been(S, s, typeof o.been === 'function' ? o.been(s) : o.been.l || o.been.r ? o.been[s] : o.been);
      S.borst = (v) => S.punt('spine_03', v);
      const armen = typeof o.arm === 'function' ? o.arm(S) : o.arm; for (const s of 'lr') arm(S, s, armen.l ? armen[s] : armen);
      S.ding = (o.ding ? o.ding(S) : []).filter(Boolean); return S;
    }

    /// Waar de heup komt als het onderbeen [A] graden naar voor en het bovenbeen [Q] graden naar achter helt.
    function poten(A, Q, x, z, teen, y = ENKEL) {
      const tn = rad(teen), D = V(Math.sin(tn), 0, Math.cos(tn)), kn = add(V(x, y, z), add(mul(D, L.scheen * Math.sin(rad(A))), V(0, L.scheen * Math.cos(rad(A)), 0))), dx = kn[0] - HX, l2 = Math.sqrt(Math.max(.01, L.dij * L.dij - dx * dx));
      return { heup: V(0, kn[1] + l2 * Math.cos(rad(Q)), kn[2] - l2 * Math.sin(rad(Q))), been: { voet: V(x, y, z), teen, knie: V(D[0], 0, D[2]) }, knie: kn };
    }
    /// Hoever de romp moet hellen zodat punt [p] van het rechtopstaande lichaam op diepte [z] uitkomt.
    function balans(heup, p, z) { const rel = sub(p, HEUP); let lo = -.4, hi = 1.65; for (let i = 0; i < 40; i++) { const m = (lo + hi) / 2; if (heup[2] + rot(as([1, 0, 0], m), rel)[2] < z) lo = m; else hi = m; } return (lo + hi) / 2 / rad(1); }
    /// Hoe ver de voorkant van het been op hoogte [y] naar voor komt.
    function voorBeen(S, y) { const [h, k, a] = S.knie.l; let z = -9; for (const [p, q, r0, r1] of [[h, k, .105, .070], [k, a, .070, .048]]) for (let i = 0; i <= 60; i++) { const t = i / 60, r = mix(r0, r1, t), dy = y - mix(p[1], q[1], t); if (Math.abs(dy) < r) z = Math.max(z, mix(p[2], q[2], t) + Math.sqrt(r * r - dy * dy)); } return z; }
    /// Op de tenen staan met de zool rechtop: de bal van de voet op [y0], de tenen plat. [h] graden helt de voet naar voor.
    function opTenen(x, z, y0, h) { const c = Math.cos(rad(h)), t = Math.sin(rad(h)), op = V(0, t, c), tn = V(0, -c, t), b = sub(R.ball_l[0], R.foot_l[0]), bal = V(x, y0 + R.ball_l[0][1], z); return { voet: sub(sub(bal, mul(op, b[1])), mul(tn, b[2])), zool: [op, tn], bal: [V(0, 1, 0), V(0, 0, 1)] }; }
    /// Schuift de hele houding zo dat [punt] van [bot] precies op [doel] ligt.
    function verankerd(o, bot, punt, doel) { const S = houding(o); return houding({ ...o, heup: add(o.heup, sub(doel, S.punt(bot, punt))) }); }
    const midden = (S) => mul(add(S.arm.l.g, S.arm.r.g), .5);
    const stang = (S, v = 'stang') => ({ v, p: midden(S), q: boog([1, 0, 0], nrm(sub(S.arm.l.g, S.arm.r.g))) });
    const halter = (S, s, v = 'halter') => ({ v, p: S.arm[s].g, q: boog([1, 0, 0], S.arm[s].ga) });
    const kabel = (a, b, v = 'kabel') => ({ v, p: a, q: boog([1, 0, 0], sub(b, a)), s: len(sub(b, a)) });
    const vast = (v, p, q) => ({ v, p: p || V(0, 0, 0), q: q || [0, 0, 0, 1] });
    return { houding, verankerd, opTenen, poten, balans, voorBeen, stang, halter, kabel, vast, midden, R, L, K, RM, HX, HEUP, ENKEL, RUG: -info.maten.rug, slerp };
  }
  W.FitHouding = { maak, V, mix, mixv, klem };
})(typeof window === 'undefined' ? globalThis : window);
