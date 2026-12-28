// FitLog, ronde 19: tekent de figuur met driehoekjes (WebGL2), zoals het straks ook in de app moet.
(function () {
  'use strict';
  const B = window.FitBeweeg, hex = (h) => [1, 3, 5].map((i) => Math.pow(parseInt(h.slice(i, i + 2), 16) / 255, 2.2)), rad = B.rad;
  const THEMES = {
    donker: { bg: '#1A202B', disc: '#232B38', huid: '#8E97A8', stof: '#434D60', schoen: '#363F50', zool: '#8791A4', staal: '#AEB7C6', schijf: '#39424F', kussen: '#2C3543', haar: '#2F3746', spier: '#6F9CFF', key: 1.12, sky: .40, rim: .40, sha: .60, glow: .11, mu: .68 },
    licht: { bg: '#FFFFFF', disc: '#EEF1F6', huid: '#BCC4D1', stof: '#77829A', schoen: '#4A546A', zool: '#E6EAF1', staal: '#A3ABB9', schijf: '#48526A', kussen: '#5C667C', haar: '#4C566B', spier: '#2563EB', key: .80, sky: .58, rim: .06, sha: .34, glow: .06, mu: .95 },
  };
  const SKIN = `
vec3 qr(vec4 q, vec3 v){ return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v); }
uniform vec4 uQ[60], uD[60];
void huid(vec3 p, vec3 n, uvec4 b, vec4 w, out vec3 P, out vec3 N){
  vec4 q0=uQ[b.x], r=q0*w.x, d=uD[b.x]*w.x;
  for(int i=1;i<4;i++){ vec4 q=uQ[b[i]]; float s=dot(q,q0)<0.?-w[i]:w[i]; r+=q*s; d+=uD[b[i]]*s; }
  float l=1./length(r); r*=l; d*=l;
  P=qr(r,p)+2.*(r.w*d.xyz-d.w*r.xyz+cross(r.xyz,d.xyz)); N=qr(r,n);
}`;
  const VS = `#version 300 es
precision highp float; layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in uvec4 b; layout(location=3) in vec4 w; layout(location=4) in uvec2 mi; layout(location=5) in vec2 mw; layout(location=6) in float ao; layout(location=7) in uint mt;
uniform mat4 uV, uL; uniform float uAct[17]; uniform int uKind; uniform vec4 uTurn; uniform vec4 uPlace; ${SKIN}
out vec3 vP, vN; out vec4 vL; out float vM, vA, vZ; flat out int vT;
void main(){ vec3 P,N; if(uKind==0) huid(p,n,b,w,P,N); else { P=qr(uTurn,vec3(p.x*uPlace.w,p.yz))+uPlace.xyz; N=qr(uTurn,n); } vP=P; vN=N; vL=uL*vec4(P,1.); vA=ao; vZ=p.y; vT=int(mt); vM=uKind==0?max(uAct[mi.x]*mw.x,uAct[mi.y]*mw.y)*(vT==1?.55:1.):0.; gl_Position=uV*vec4(P,1.); }`;
  const SH = `uniform highp sampler2DShadow uS;
float ruis(vec2 p){ return fract(52.9829189*fract(dot(p,vec2(.06711056,.00583715)))); }
float schaduw(vec4 l, float r, float bias, int n){ vec3 q=l.xyz*.5+.5; float a=ruis(gl_FragCoord.xy)*6.283, s=0.; for(int i=0;i<n;i++){ float f=(float(i)+.5)/float(n), t=a+float(i)*2.39996; s+=texture(uS,vec3(q.xy+sqrt(f)*r*vec2(cos(t),sin(t)),q.z-bias)); } return s/float(n); }`;
  const FS = `#version 300 es
precision highp float; precision highp int; in vec3 vP, vN; in vec4 vL; in float vM, vA, vZ; flat in int vT; out vec4 o;
uniform vec3 uC[8], uMus, uKey, uEye, uRt; uniform float fKey, fSky, fRim, fGlow, fMu; ${SH}
void main(){ vec3 n=normalize(vN), v=normalize(uEye-vP); vec3 alb=uC[vT]; if(vT==2||vT==3) alb=mix(uC[3],uC[2],smoothstep(.0155,.0175,vZ)); float gl=vT==4?.5:vT==5?.16:vT==2?.12:.07; float m=clamp(vM,0.,1.); alb=mix(alb,uMus*fMu,m);
 float nl=dot(n,uKey), s=nl>0.?schaduw(vL,.0045,.0016+.004*(1.-nl),16):0.; float a=vA;
 float lit=fKey*(max(nl,0.)*s*1.05+max(nl*.6+.4,0.)*.10*a)+fSky*(.55+.45*n.y)*a+.17*max(dot(n,normalize(uRt*-.9+vec3(0,.2,0)+v*.5)),0.)*a;
 vec3 h=normalize(uKey+v); float sp=pow(max(dot(n,h),0.),mix(16.,60.,gl))*gl*s; float fr=pow(1.-max(dot(n,v),0.),3.2);
 vec3 c=alb*lit+sp*.8+mix(vec3(.55,.68,1.),uMus,m)*fr*fRim*a*(.35+.65*max(n.y*.5+.5,0.)); c+=uMus*m*fGlow;
 c=mix(c,1.-exp(-c*1.25),smoothstep(.72,1.3,max(c.r,max(c.g,c.b)))); o=vec4(pow(clamp(c,0.,1.),vec3(1./2.2)),1.); }`;
  // De vloer is de kaart zelf, met een rustig podium en een zachte schaduw.
  const FV = `#version 300 es
precision highp float; layout(location=0) in vec2 p; uniform mat4 uV, uL; out vec3 vP; out vec4 vL; void main(){ vP=vec3(p.x*4.,0.,p.y*4.); vL=uL*vec4(vP,1.); gl_Position=uV*vec4(vP,1.); }`;
  const FF = `#version 300 es
precision highp float; in vec3 vP; in vec4 vL; out vec4 o; uniform vec3 cBg, cDisc, uVl, uKey; uniform float fSha; uniform mat4 uA; ${SH}
void main(){ float r=length(vP.xz-uVl.xy), w=fwidth(r)*.75; vec3 c=mix(cBg,cDisc,1.-smoothstep(uVl.z-w,uVl.z+w,r)); float s=schaduw(vL,.011,.002,28);
 c*=1.-fSha*(1.-s)*.80; o=vec4(pow(c,vec3(1./2.2)),1.); }`;
  const DV = `#version 300 es
precision highp float; layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in uvec4 b; layout(location=3) in vec4 w; uniform mat4 uL; uniform int uKind; uniform vec4 uTurn; uniform vec4 uPlace; ${SKIN}
void main(){ vec3 P,N; if(uKind==0) huid(p,n,b,w,P,N); else P=qr(uTurn,vec3(p.x*uPlace.w,p.yz))+uPlace.xyz; gl_Position=uL*vec4(P,1.); }`;

  const nor = B.nrm, kr = B.cross, pr = B.dot, neg = (v) => B.mul(v, -1);
  const kijk = (e, D, up) => { const R = nor(kr(D, up)), U = kr(R, D); return { R, U, m: [R[0], U[0], -D[0], 0, R[1], U[1], -D[1], 0, R[2], U[2], -D[2], 0, -pr(R, e), -pr(U, e), pr(D, e), 1] }; };
  const maal = (a, b) => { const o = new Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; };

  function create(canvas, info, buf) {
    const gl = canvas.getContext('webgl2', { antialias: true, preserveDrawingBuffer: true }); if (!gl) return null;
    const F = B.maak(info), MOVES = window.FitBewegingen(info, F);
    const prog = (v, f) => { const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const q = gl.createShader(t); gl.shaderSource(q, s); gl.compileShader(q); if (!gl.getShaderParameter(q, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(q)); gl.attachShader(p, q); } gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p)); const c = {}; p.u = (n) => (n in c ? c[n] : (c[n] = gl.getUniformLocation(p, n))); return p; };
    const PH = prog(VS, FS), PV = prog(FV, FF), PD = prog(DV, '#version 300 es\nprecision highp float; void main(){}');
    const vao = (f) => { const a = gl.createVertexArray(); gl.bindVertexArray(a); f(); gl.bindVertexArray(null); return a; }, data = (t, d) => { const b = gl.createBuffer(); gl.bindBuffer(t, b); gl.bufferData(t, d, gl.STATIC_DRAW); };
    const st = info.stap, nv = info.punten * st, at = (l, n, t, norm, s, o) => { gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, n, t, norm, s, o); }, ai = (l, n, t, s, o) => { gl.enableVertexAttribArray(l); gl.vertexAttribIPointer(l, n, t, s, o); };
    // De plaatsen staan als hele getallen in het bestand: 1/16000 meter.
    const src = new DataView(buf), pos = new Float32Array(info.punten * 3); for (let i = 0; i < info.punten; i++) for (let k = 0; k < 3; k++) pos[i * 3 + k] = src.getInt16(i * st + k * 2, true) / 16000;
    const vFig = vao(() => { data(gl.ARRAY_BUFFER, pos); at(0, 3, gl.FLOAT, false, 0, 0); data(gl.ARRAY_BUFFER, new Uint8Array(buf, 0, nv)); at(1, 3, gl.BYTE, true, st, 8); ai(2, 4, gl.UNSIGNED_BYTE, st, 12); at(3, 4, gl.UNSIGNED_BYTE, true, st, 16); ai(4, 2, gl.UNSIGNED_BYTE, st, 20); at(5, 2, gl.UNSIGNED_BYTE, true, st, 22); at(6, 1, gl.UNSIGNED_BYTE, true, st, 24); ai(7, 1, gl.UNSIGNED_BYTE, st, 25); data(gl.ELEMENT_ARRAY_BUFFER, new Uint8Array(buf, nv)); });
    const G = window.FitToestel.vormen(), n = G.f.length / 7, mt = new Uint8Array(n); for (let i = 0; i < n; i++) mt[i] = G.f[i * 7 + 6];
    const vGer = vao(() => { data(gl.ARRAY_BUFFER, G.f); at(0, 3, gl.FLOAT, false, 28, 0); at(1, 3, gl.FLOAT, false, 28, 12); data(gl.ARRAY_BUFFER, mt); ai(7, 1, gl.UNSIGNED_BYTE, 1, 0); data(gl.ELEMENT_ARRAY_BUFFER, G.i); });
    const vVl = vao(() => { data(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1])); at(0, 2, gl.FLOAT, false, 0, 0); });
    const SM = 2048, tex = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, tex); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, SM, SM);
    for (const [k, v] of [[gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, tex, 0); gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    const KEY = nor([.42, .80, .48]);

    function draw(move, thema, s, opt) {
      opt = opt || {}; const M = MOVES[move], T = THEMES[thema], d = opt.depth != null ? opt.depth : F.fase(((s % M.duur) + M.duur) % M.duur, M.tijd), S = M.pose(d);
      const Q = new Float32Array(240), D = new Float32Array(240);
      info.bot.forEach((b, i) => { const q = S.q[b], t = B.sub(S.p[b], B.rot(q, info.rust[b][0])); Q.set(q, i * 4); const h = B.qm([t[0], t[1], t[2], 0], q).map((x) => x * .5); D.set(h, i * 4); });
      const c = M.cam, yaw = rad(c.yaw + (opt.yaw || 0)), pit = rad(Math.max(1, Math.min(75, c.pitch + (opt.pitch || 0)))), dir = [-Math.sin(yaw) * Math.cos(pit), -Math.sin(pit), -Math.cos(yaw) * Math.cos(pit)], w = canvas.width, h = canvas.height;
      const at3 = opt.at || c.at, eye = B.sub(at3, B.mul(dir, c.dist)), k = kijk(eye, dir, [0, 1, 0]), f = 1 / (Math.tan(rad(c.fov / 2)) * Math.max(1, 1.333 / (w / h))) * (opt.zoom || 1), P = [f * h / w, 0, 0, 0, 0, f, 0, 0, 0, 0, -13 / 11, -1, 0, 0, -24 / 11, 0], Vm = maal(P, k.m);
      const le = B.add([0, .7, .1], B.mul(KEY, 3)), lk = kijk(le, neg(KEY), [0, 1, 0]), z = 1.42, Lm = maal([1 / z, 0, 0, 0, 0, 1 / z, 0, 0, 0, 0, -2 / 5.4, 0, 0, 0, -1.11, 1], lk.m);
      const alles = (p) => { gl.uniform4fv(p.u('uQ[0]'), Q); gl.uniform4fv(p.u('uD[0]'), D); gl.uniform1i(p.u('uKind'), 0); gl.bindVertexArray(vFig); gl.drawElements(gl.TRIANGLES, info.index, gl.UNSIGNED_SHORT, 0);
        gl.uniform1i(p.u('uKind'), 1); gl.vertexAttrib1f(6, 1); gl.vertexAttribI4ui(2, 0, 0, 0, 0); gl.vertexAttribI4ui(4, 0, 0, 0, 0); gl.bindVertexArray(vGer); for (const t of S.ding) { const v = G.vorm[t.v]; gl.uniform4fv(p.u('uTurn'), t.q); gl.uniform4f(p.u('uPlace'), ...t.p, t.s || 1); gl.drawElements(gl.TRIANGLES, v.tot - v.van, gl.UNSIGNED_SHORT, v.van * 2); } };
      gl.enable(gl.DEPTH_TEST); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.viewport(0, 0, SM, SM); gl.clear(gl.DEPTH_BUFFER_BIT); gl.useProgram(PD); gl.uniformMatrix4fv(PD.u('uL'), false, Lm); alles(PD);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, w, h); gl.clearColor(...[1, 3, 5].map((i) => parseInt(T.bg.slice(i, i + 2), 16) / 255), 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, tex);
      const zet = (p) => { gl.useProgram(p); gl.uniformMatrix4fv(p.u('uV'), false, Vm); gl.uniformMatrix4fv(p.u('uL'), false, Lm); gl.uniform1i(p.u('uS'), 0); gl.uniform3fv(p.u('uKey'), KEY); };
      zet(PV); gl.uniform3fv(PV.u('cBg'), hex(T.bg)); gl.uniform3fv(PV.u('cDisc'), hex(T.disc)); gl.uniform3fv(PV.u('uVl'), M.vloer); gl.uniform1f(PV.u('fSha'), T.sha); gl.bindVertexArray(vVl); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
      zet(PH); gl.uniform3fv(PH.u('uC[0]'), [T.huid, T.stof, T.schoen, T.zool, T.staal, T.schijf, T.kussen, T.haar].flatMap(hex)); gl.uniform3fv(PH.u('uMus'), hex(T.spier)); gl.uniform3fv(PH.u('uEye'), eye); gl.uniform3fv(PH.u('uRt'), k.R);
      for (const [a, b] of [['fKey', T.key], ['fSky', T.sky], ['fRim', T.rim], ['fGlow', T.glow], ['fMu', T.mu]]) gl.uniform1f(PH.u(a), b); gl.uniform1fv(PH.u('uAct[0]'), info.spieren.map((x) => M.spier[x] || 0)); alles(PH);
      return d;
    }
    return { draw, gl, MOVES };
  }
  window.FitFiguur = { create, THEMES, GLSL: { VS, FS, FV, FF, DV } };
})();
