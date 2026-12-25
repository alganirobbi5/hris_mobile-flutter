// Mesin gambar iklan: WebGL2 murni. Tiap frame adalah rata-rata puluhan sampel
// dengan waktu, posisi lensa, dan posisi lampu yang sedikit berbeda, sehingga
// motion blur, depth of field, dan bayangan lembutnya dihitung sungguhan.
export const L = 1920, T = 1080, FPS = 30;
export const LEBAR = 1, TINGGI = 844 / 390, BINGKAI = 0.034;

// ---------- matematika ----------
export const V = {
  add: (a, b) => a.map((x, i) => x + b[i]), sub: (a, b) => a.map((x, i) => x - b[i]),
  mul: (a, s) => a.map((x) => x * s), dot: (a, b) => a.reduce((s, x, i) => s + x * b[i], 0),
  cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
  len: (a) => Math.hypot(...a), norm: (a) => V.mul(a, 1 / (Math.hypot(...a) || 1)),
  mix: (a, b, t) => (Array.isArray(a) ? a.map((x, i) => x + (b[i] - x) * t) : a + (b - a) * t),
};
export const M = {
  mul(a, b) { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; },
  id: () => new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
  geser: ([x, y, z]) => new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1]),
  skala: (x, y, z) => new Float32Array([x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1]),
  putar([rx, ry, rz]) {
    const [a, b, c] = [rx, ry, rz].map((d) => (d * Math.PI) / 180);
    const [ca, sa, cb, sb, cc, sc] = [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b), Math.cos(c), Math.sin(c)];
    const X = new Float32Array([1, 0, 0, 0, 0, ca, sa, 0, 0, -sa, ca, 0, 0, 0, 0, 1]);
    const Y = new Float32Array([cb, 0, -sb, 0, 0, 1, 0, 0, sb, 0, cb, 0, 0, 0, 0, 1]);
    const Z = new Float32Array([cc, sc, 0, 0, -sc, cc, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    return M.mul(Y, M.mul(X, Z));
  },
  lihat(e, a, u) {
    const f = V.norm(V.sub(a, e)), s = V.norm(V.cross(f, u)), v = V.cross(s, f);
    return new Float32Array([s[0], v[0], -f[0], 0, s[1], v[1], -f[1], 0, s[2], v[2], -f[2], 0, -V.dot(s, e), -V.dot(v, e), V.dot(f, e), 1]);
  },
  persp(fov, asp, n, f) { const t = 1 / Math.tan((fov * Math.PI) / 360); return new Float32Array([t / asp, 0, 0, 0, 0, t, 0, 0, 0, 0, (f + n) / (n - f), -1, 0, 0, (2 * f * n) / (n - f), 0]); },
  orto: (w, h, n, f) => new Float32Array([1 / w, 0, 0, 0, 0, 1 / h, 0, 0, 0, 0, -2 / (f - n), 0, 0, 0, -(f + n) / (f - n), 1]),
  titik: (m, p) => [0, 1, 2].map((r) => m[r] * p[0] + m[4 + r] * p[1] + m[8 + r] * p[2] + m[12 + r]),
};

// ---------- kurva gerak ----------
const jepit = (x) => Math.min(1, Math.max(0, x));
function bezier(x1, y1, x2, y2) {
  const f = (a, b, t) => 3 * a * t * (1 - t) ** 2 + 3 * b * t * t * (1 - t) + t ** 3;
  return (x) => { x = jepit(x); if (x === 0 || x === 1) return x; let lo = 0, hi = 1; for (let i = 0; i < 26; i++) { const m = (lo + hi) / 2; f(x1, x2, m) < x ? (lo = m) : (hi = m); } return f(y1, y2, (lo + hi) / 2); };
}
export const E = {
  lin: jepit, masuk: bezier(0.7, 0, 0.84, 0), keluar: bezier(0.16, 1, 0.3, 1), dua: bezier(0.76, 0, 0.24, 1),
  halus: bezier(0.45, 0, 0.15, 1), lembut: bezier(0.33, 0, 0.67, 1), jatuh: (x) => jepit(x) ** 2.2,
  pegas: (x) => { x = jepit(x); return 1 - Math.exp(-7 * x) * Math.cos(9 * x) * (1 - x); },
};
/** Nilai menurut titik kunci [[waktu, nilai, kurva], ...]. */
export function k(t, d) {
  if (t <= d[0][0]) return d[0][1];
  for (let i = 1; i < d.length; i++) if (t < d[i][0]) return V.mix(d[i - 1][1], d[i][1], (d[i][2] || E.dua)((t - d[i - 1][0]) / (d[i][0] - d[i - 1][0])));
  return d[d.length - 1][1];
}
export const naik = (t, a, lama, e = E.keluar) => e((t - a) / lama);

// ---------- shader ----------
const VS = `#version 300 es
layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in vec2 u;
uniform mat4 uM,uVP,uLP; uniform vec4 uLengkung; uniform vec2 uUkuran; uniform vec4 uUV;
out vec3 vP,vN,vQ; out vec2 vU; out vec4 vS;
void main(){ vec3 q=p, m=n;
  if(uUkuran.x>0.){ q.xy=p.xy*uUkuran; float d=dot(p.xy,uLengkung.xy)*2.; q.z=uLengkung.z*d*d+uLengkung.w*sin(p.x*5.+p.y*3.)*.5;
    vec2 g=uLengkung.z*4.*d*uLengkung.xy/uUkuran; m=normalize(vec3(-g,1.)); }
  vec4 w=uM*vec4(q,1.); vP=w.xyz; vN=mat3(uM)*m; vQ=q; vU=uUV.xy+u*uUV.zw;
  vS=uLP*vec4(w.xyz+normalize(vN)*.004,1.); gl_Position=uVP*w; }`;
const FS = `#version 300 es
precision highp float; precision highp sampler2DShadow;
in vec3 vP,vN,vQ; in vec2 vU; in vec4 vS; out vec4 o;
uniform int uJenis; uniform vec4 uWarna; uniform sampler2D uTex,uStatus; uniform sampler2DShadow uBayang;
uniform vec3 uMata,uL,uKunci,uAmb; uniform vec4 uSorot; uniform vec3 uFokus; uniform vec4 uLayar,uTutup; uniform vec4 uStatusW; uniform float uTerang;
vec3 studio(vec3 r){ // dua softbox dan lantai terang, dipantulkan bingkai logam dan kaca
  float a=smoothstep(.35,.6,r.x*-.55+r.y*.62+r.z*.35)*smoothstep(-.75,-.45,r.x)*.9;
  float b=smoothstep(.82,.9,r.x)*.55; float c=smoothstep(.1,-.9,r.y)*.10;
  return vec3(.035)+vec3(1.,.985,.96)*a*1.5+vec3(.9,.94,1.)*b+c; }
float sd(vec2 p,vec2 b,float r){ vec2 q=abs(p)-b+r; return length(max(q,0.))+min(max(q.x,q.y),0.)-r; }
void main(){
  vec3 N=normalize(vN), E=normalize(uMata-vP); if(dot(N,E)<0.&&uJenis!=0) N=-N;
  float jarak=distance(uMata,vP), coc=uFokus.y*abs(1.-jarak/uFokus.x)/jarak; // jari-jari blur dalam piksel
  float bias=clamp(log2(max(coc*uFokus.z,1e-3)),0.,5.);
  vec3 s=vS.xyz/vS.w*.5+.5; float b=1.;
  if(all(greaterThan(s,vec3(0.)))&&all(lessThan(s,vec3(1.)))){ b=0.; float e=1./2048.; for(int i=0;i<4;i++) b+=texture(uBayang,vec3(s.xy+vec2(i&1,i>>1)*e*1.5-e*.75,s.z)); b*=.25; }
  float nd=max(dot(N,uL),0.); float sr=mix(uSorot.w,1.,exp(-dot(vP.xy-uSorot.xy,vP.xy-uSorot.xy)/(uSorot.z*uSorot.z)));
  vec3 cahaya=(uAmb+uKunci*nd*b)*sr; vec3 R=reflect(-E,N); float fr=pow(1.-max(dot(N,E),0.),5.);
  if(uJenis==0){ o=vec4(uWarna.rgb*cahaya,1.); }
  else if(uJenis==1){ vec4 t=texture(uTex,vU,bias); o=vec4(t.rgb*uWarna.rgb*cahaya*1.04,1.); }
  else if(uJenis==2){ // layar ponsel: warna aplikasi apa adanya + pantulan kaca tipis
    vec2 q=vQ.xy; float px=fwidth(q.x)+1e-5; float d=sd(q,uLayar.xy*.5,uLayar.z);
    vec2 u=vec2(q.x/uLayar.x+.5,.5-q.y/uLayar.y); vec3 c=texture(uTex,uUVx(u),bias).rgb;`.replace('uUVx(u)', 'u*uTutup.zw+uTutup.xy') + `
    if(uStatusW.a>0.){ float h=38./844.; if(u.y<h){ float a=texture(uStatus,vec2(u.x,u.y/h),bias).r; c=mix(c,uStatusW.rgb,a); }
      float l=length((u-vec2(.5,20./844.))*vec2(390.,844.)); c=mix(vec3(.004),c,smoothstep(7.2,8.2,l)); }
    vec3 bingkai=vec3(.006); c=mix(c*uTerang,bingkai,smoothstep(-px,px,d));
    o=vec4(c+studio(R)*(.012+.6*fr),1.); }
  else if(uJenis==3){ vec3 e=studio(R); o=vec4(uWarna.rgb*(cahaya*.35+e*.9)+e*fr*.5,1.); }
  else if(uJenis==4){ // tulisan tercetak di bidang, ikut terkena cahaya dan bayangan
    if(vU.x<0.||vU.y<0.||vU.x>1.||vU.y>1.) discard; float a=texture(uTex,vU,bias).a*uWarna.a; vec3 c=uTerang>0.?uWarna.rgb*mix(vec3(1.),cahaya,uTerang):uWarna.rgb; o=vec4(c*a,a); }
  else if(uJenis==5){ if(vU.x<0.||vU.y<0.||vU.x>1.||vU.y>1.) discard; vec4 t=texture(uTex,vU); float a=t.a*uWarna.a; o=vec4(t.rgb*uWarna.rgb*a,a); }
  else { float d=sd(vQ.xy,uLayar.xy*.5,uLayar.z); float px=fwidth(vQ.x)+1e-6; float a=(1.-smoothstep(-px,px,d))*uWarna.a; o=vec4(uWarna.rgb*a,a); }
}`;
const VQ = `#version 300 es
out vec2 u; void main(){ vec2 p=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.); u=p*.5+.5; gl_Position=vec4(p,0.,1.); }`;
const FJ = `#version 300 es
precision highp float; in vec2 u; out vec4 o; uniform sampler2D uTex; uniform float uB; void main(){ o=texture(uTex,u)*uB; }`;
const FA = `#version 300 es
precision highp float; in vec2 u; out vec4 o; uniform sampler2D uTex; uniform float uF; uniform vec4 uPudar;
float r(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
void main(){ vec3 c=texture(uTex,vec2(u.x,1.-u.y)).rgb; c=mix(c,uPudar.rgb,uPudar.a); c=min(c,1.);
  c=mix(c*12.92,1.055*pow(max(c,1e-5),vec3(1./2.4))-.055,step(.0031308,c));
  vec2 p=floor(gl_FragCoord.xy); float g=r(p+uF*17.13)+r(p*1.37+uF*7.7+91.)-1.; o=vec4(c+g*.0075,1.); }`;

export function buatMesin(kanvas) {
  const g = kanvas.getContext('webgl2', { antialias: false, alpha: false, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
  g.getExtension('EXT_color_buffer_float'); g.getExtension('EXT_float_blend'); g.getExtension('OES_texture_float_linear');
  const aniso = g.getExtension('EXT_texture_filter_anisotropic');
  const prog = (v, f) => { const p = g.createProgram(); for (const [j, s] of [[g.VERTEX_SHADER, v], [g.FRAGMENT_SHADER, f]]) { const x = g.createShader(j); g.shaderSource(x, s); g.compileShader(x); if (!g.getShaderParameter(x, g.COMPILE_STATUS)) throw Error(g.getShaderInfoLog(x)); g.attachShader(p, x); } g.linkProgram(p); if (!g.getProgramParameter(p, g.LINK_STATUS)) throw Error(g.getProgramInfoLog(p)); const u = {}; for (let i = 0; i < g.getProgramParameter(p, g.ACTIVE_UNIFORMS); i++) { const n = g.getActiveUniform(p, i).name; u[n] = g.getUniformLocation(p, n); } return { p, u }; };
  const P = prog(VS, FS), PB = prog(VS, `#version 300 es\nprecision highp float; void main(){}`), PJ = prog(VQ, FJ), PA = prog(VQ, FA);

  // ---------- bentuk ----------
  const jala = (pos, nor, uv, idx) => { const a = g.createVertexArray(); g.bindVertexArray(a); [[pos, 3], [nor, 3], [uv, 2]].forEach(([d, n], i) => { g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array(d), g.STATIC_DRAW); g.enableVertexAttribArray(i); g.vertexAttribPointer(i, n, g.FLOAT, false, 0, 0); }); g.bindBuffer(g.ELEMENT_ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ELEMENT_ARRAY_BUFFER, new Uint32Array(idx), g.STATIC_DRAW); return { a, n: idx.length }; };
  const petak = (() => { const p = [], n = [], u = [], x = [], N = 24; for (let j = 0; j <= N; j++) for (let i = 0; i <= N; i++) { p.push(i / N - 0.5, j / N - 0.5, 0); n.push(0, 0, 1); u.push(i / N, 1 - j / N); } for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const a = j * (N + 1) + i; x.push(a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1); } return jala(p, n, u, x); })();
  function lempeng(w, h, d, r, b) { // balok sudut membulat dengan tepi miring
    const K = 14, garis = []; for (const [sx, sy, a0] of [[1, 1, 0], [-1, 1, 90], [-1, -1, 180], [1, -1, 270]]) for (let i = 0; i <= K; i++) { const a = ((a0 + (90 * i) / K) * Math.PI) / 180; garis.push([sx * (w / 2 - r) + r * Math.cos(a), sy * (h / 2 - r) + r * Math.sin(a), Math.cos(a), Math.sin(a)]); }
    const cincin = []; for (let i = 0; i <= 6; i++) { const a = (i / 6) * Math.PI / 2; cincin.push([b * (1 - Math.sin(a)), d / 2 - b + b * Math.cos(a), Math.sin(a), Math.cos(a)]); } for (let i = 6; i >= 0; i--) { const a = (i / 6) * Math.PI / 2; cincin.push([b * (1 - Math.sin(a)), -d / 2 + b - b * Math.cos(a), Math.sin(a), -Math.cos(a)]); }
    const G = garis.length, p = [], n = [], u = [], x = []; for (const [m, z, nr, nz] of cincin) for (const [X, Y, a, c] of garis) { p.push(X - a * m, Y - c * m, z); n.push(a * nr, c * nr, nz); u.push(0, 0); }
    for (let j = 0; j < cincin.length - 1; j++) for (let i = 0; i < G; i++) { const a = j * G + i, c = j * G + ((i + 1) % G); x.push(a, c, a + G, c, c + G, a + G); }
    const tutup = (baris, z, s) => { const o = p.length / 3; p.push(0, 0, z); n.push(0, 0, s); u.push(0, 0); for (let i = 0; i < G; i++) { p.push(p[(baris * G + i) * 3], p[(baris * G + i) * 3 + 1], z); n.push(0, 0, s); u.push(0, 0); } const y = []; for (let i = 0; i < G; i++) y.push(o, o + 1 + i, o + 1 + ((i + 1) % G)); return y; };
    const depan = tutup(0, d / 2, 1), belakang = tutup(cincin.length - 1, -d / 2, -1);
    return { sisi: jala(p, n, u, x.concat(belakang)), muka: jala(p, n, u, depan), z: d / 2 };
  }
  const kotak = new Map(); const ambilLempeng = (w, h, d, r, b) => { const c = [w, h, d, r, b].join(); if (!kotak.has(c)) kotak.set(c, lempeng(w, h, d, r, b)); return kotak.get(c); };

  // ---------- tekstur ----------
  function tekstur(sumber, { warna = true, ulang = null } = {}) {
    const t = ulang ? ulang.t : g.createTexture(); const w = sumber.width, h = sumber.height; g.bindTexture(g.TEXTURE_2D, t);
    if (!ulang || ulang.w !== w || ulang.h !== h) { g.texStorage2D(g.TEXTURE_2D, Math.floor(Math.log2(Math.max(w, h))) + 1, warna ? g.SRGB8_ALPHA8 : g.RGBA8, w, h); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.LINEAR_MIPMAP_LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MAG_FILTER, g.LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE); if (aniso) g.texParameterf(g.TEXTURE_2D, aniso.TEXTURE_MAX_ANISOTROPY_EXT, 8); }
    g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); g.texSubImage2D(g.TEXTURE_2D, 0, 0, 0, g.RGBA, g.UNSIGNED_BYTE, sumber); g.generateMipmap(g.TEXTURE_2D);
    return { t, w, h };
  }
  const sasaran = (fmt, w, h, dalam) => { const t = g.createTexture(); g.bindTexture(g.TEXTURE_2D, t); g.texStorage2D(g.TEXTURE_2D, 1, fmt, w, h); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.NEAREST); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MAG_FILTER, g.NEAREST); const f = g.createFramebuffer(); g.bindFramebuffer(g.FRAMEBUFFER, f); g.framebufferTexture2D(g.FRAMEBUFFER, g.COLOR_ATTACHMENT0, g.TEXTURE_2D, t, 0); if (dalam) { const r = g.createRenderbuffer(); g.bindRenderbuffer(g.RENDERBUFFER, r); g.renderbufferStorage(g.RENDERBUFFER, g.DEPTH_COMPONENT24, w, h); g.framebufferRenderbuffer(g.FRAMEBUFFER, g.DEPTH_ATTACHMENT, g.RENDERBUFFER, r); } return { f, t }; };
  const S = sasaran(g.RGBA16F, L, T, true), A = sasaran(g.RGBA32F, L, T, false), Z = sasaran(g.RGBA8, L, T, false);
  const SB = 2048, tb = g.createTexture(); g.bindTexture(g.TEXTURE_2D, tb); g.texStorage2D(g.TEXTURE_2D, 1, g.DEPTH_COMPONENT24, SB, SB); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, g.LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MAG_FILTER, g.LINEAR); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_COMPARE_MODE, g.COMPARE_REF_TO_TEXTURE); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_COMPARE_FUNC, g.LEQUAL);
  const fb = g.createFramebuffer(); g.bindFramebuffer(g.FRAMEBUFFER, fb); g.framebufferTexture2D(g.FRAMEBUFFER, g.DEPTH_ATTACHMENT, g.TEXTURE_2D, tb, 0); g.drawBuffers([g.NONE]);

  const PUTIH = tekstur((() => { const c = new OffscreenCanvas(2, 2), x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, 2, 2); return c; })());
  const lin = (h) => { const n = parseInt(h.slice(1), 16); return [n >> 16, (n >> 8) & 255, n & 255].map((v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); };
  const warna = (w) => (typeof w === 'string' ? lin(w) : w);
  const vog = (i, n) => { const r = Math.sqrt((i + 0.5) / n), a = i * 2.39996323; return [r * Math.cos(a), r * Math.sin(a)]; };
  const halton = (i, b) => { let f = 1, r = 0; while (i > 0) { f /= b; r += f * (i % b); i = Math.floor(i / b); } return r; };

  const matriks = (o) => M.mul(M.geser(o.pos || [0, 0, 0]), M.mul(M.putar(o.rot || [0, 0, 0]), M.skala(...(Array.isArray(o.skala) ? o.skala : [o.skala ?? 1, o.skala ?? 1, o.skala ?? 1]))));
  function gambarBentuk(pr, m, b) { g.uniformMatrix4fv(pr.u.uM, false, m); g.bindVertexArray(b.a); g.drawElements(g.TRIANGLES, b.n, g.UNSIGNED_INT, 0); }
  const u4 = (pr, n, a) => pr.u[n] !== undefined && g.uniform4f(pr.u[n], ...a);

  function benda(pr, o, warnaPenuh) {
    const U = pr.u, m = matriks(o); if (warnaPenuh) { g.uniform1f(U.uTerang, o.terang ?? 1); u4(pr, 'uUV', [0, 0, 1, 1]); }
    if (o.jenis === 'kertas') {
      g.uniform2f(U.uUkuran, o.w, o.h); u4(pr, 'uLengkung', o.lengkung || [0.7, 0.7, 0, 0]);
      if (warnaPenuh) { g.uniform1i(U.uJenis, 1); u4(pr, 'uWarna', [...warna(o.warna || '#ffffff'), 1]); g.bindTexture(g.TEXTURE_2D, o.tex.t); }
      gambarBentuk(pr, m, petak); g.uniform2f(U.uUkuran, 0, 0); return;
    }
    const pn = o.panel; const w = pn ? pn.w : LEBAR + 2 * BINGKAI, h = pn ? pn.h : TINGGI + 2 * BINGKAI;
    const b = pn ? ambilLempeng(w, h, pn.d || 0.05, pn.r, 0.012) : ambilLempeng(w, h, 0.088, 0.152, 0.026);
    g.uniform2f(U.uUkuran, 0, 0);
    if (warnaPenuh) { g.uniform1i(U.uJenis, 3); u4(pr, 'uWarna', [...warna(pn ? '#e9eaf2' : o.badan || '#2b2c33'), 1]); }
    gambarBentuk(pr, m, b.sisi);
    if (!pn) for (const [y, p] of [[0.42, 0.2], [0.1, 0.12]]) gambarBentuk(pr, M.mul(m, M.geser([w / 2 + 0.003, y, 0])), ambilLempeng(0.018, p, 0.03, 0.008, 0.004).sisi);
    if (warnaPenuh) { g.uniform1i(U.uJenis, 2); g.bindTexture(g.TEXTURE_2D, (o.tex || PUTIH).t); u4(pr, 'uLayar', pn ? [w, h, pn.r, 0] : [LEBAR, TINGGI, 0.118, 0]); u4(pr, 'uTutup', o.potong || [0, 0, 1, 1]); u4(pr, 'uStatusW', o.status ? [...warna(o.status), 1] : [0, 0, 0, 0]); }
    gambarBentuk(pr, m, b.muka);
  }

  function sampel(sc, i, n, jumlahLensa) {
    const c = sc.kam, lampu = sc.lampu || {}; const mata = c.mata, arah = c.arah; const fokus = c.fokus ? Math.max(0.05, V.dot(V.sub(c.fokus, mata), V.norm(V.sub(arah, mata)))) : V.len(V.sub(arah, mata));
    // lampu: dua pertiga sampel dari softbox utama, sisanya dari langit-langit lebar
    const q = vog((i * 7) % n, n), lebarL = i % 3 === 2 ? 5.2 : lampu.lebar ?? 1.5, pusat = lampu.pusat || [arah[0], arah[1], 0];
    const pos = lampu.pos || [-3.4, 4.6, 7.5]; const ar = V.norm([pos[0] + q[0] * lebarL, pos[1] + q[1] * lebarL, pos[2]]);
    const lv = M.lihat(V.add(pusat, V.mul(ar, 22)), pusat, [0, 1, 0.01]), jl = lampu.luas || 5; const LP = M.mul(M.orto(jl, jl, 1, 46), lv);
    g.bindFramebuffer(g.FRAMEBUFFER, fb); g.viewport(0, 0, SB, SB); g.clear(g.DEPTH_BUFFER_BIT); g.enable(g.DEPTH_TEST); g.disable(g.BLEND); g.enable(g.POLYGON_OFFSET_FILL); g.polygonOffset(1.2, 3);
    g.useProgram(PB.p); g.uniformMatrix4fv(PB.u.uVP, false, LP); for (const o of sc.benda) if (o.bayang !== false) benda(PB, o, false); g.disable(g.POLYGON_OFFSET_FILL);
    // kamera dengan lensa: titik di bidang fokus tidak bergeser
    const d = vog((i * 11 + 3) % n, n), ap = c.bukaan || 0, dx = d[0] * ap, dy = d[1] * ap;
    const up = c.miring ? [Math.sin((c.miring * Math.PI) / 180), Math.cos((c.miring * Math.PI) / 180), 0] : c.atas || [0, 1, 0]; let v = M.lihat(mata, arah, up);
    v = M.mul(new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, -dx / fokus, -dy / fokus, 1, 0, -dx, -dy, 0, 1]), v);
    const pj = M.persp(c.fov || 30, L / T, 0.05, 90); pj[8] += ((halton(i + 1, 2) - 0.5) * 2) / L; pj[9] += ((halton(i + 1, 3) - 0.5) * 2) / T;
    const VP = M.mul(pj, v); g.bindFramebuffer(g.FRAMEBUFFER, S.f); g.viewport(0, 0, L, T); const l = warna(sc.latar || '#000000'); g.clearColor(...l, 1); g.clear(g.COLOR_BUFFER_BIT | g.DEPTH_BUFFER_BIT);
    g.useProgram(P.p); const U = P.u; g.uniformMatrix4fv(U.uVP, false, VP); g.uniformMatrix4fv(U.uLP, false, LP); g.uniform3f(U.uMata, ...mata); g.uniform3f(U.uL, ...ar);
    g.uniform3f(U.uKunci, ...(lampu.kunci || [0.72, 0.71, 0.69])); g.uniform3f(U.uAmb, ...(lampu.amb || [0.36, 0.365, 0.38])); u4(P, 'uSorot', lampu.sorot || [pusat[0] - 0.6, pusat[1] + 0.6, 6, 0.55]);
    g.uniform3f(U.uFokus, fokus, ap * fokus * (T / 2) / Math.tan(((c.fov || 30) * Math.PI) / 360) / fokus * 1, 2.6 / Math.sqrt(n)); // piksel
    g.activeTexture(g.TEXTURE1); g.bindTexture(g.TEXTURE_2D, tb); g.uniform1i(U.uBayang, 1); g.activeTexture(g.TEXTURE2); g.bindTexture(g.TEXTURE_2D, (sc.status || PUTIH).t); g.uniform1i(U.uStatus, 2); g.activeTexture(g.TEXTURE0); g.bindTexture(g.TEXTURE_2D, PUTIH.t); g.uniform1i(U.uTex, 0);
    if (sc.bidang) { g.uniform2f(U.uUkuran, 0, 0); g.uniform1i(U.uJenis, 0); u4(P, 'uWarna', [...warna(sc.bidang), 1]); gambarBentuk(P, M.skala(80, 80, 1), petak); }
    const tulis = (t, dasar) => { // {tex,x,y,s,warna,a,geser,lit}
      g.uniform1i(U.uJenis, t.gambar ? 5 : 4); u4(P, 'uWarna', [...warna(t.warna || '#ffffff'), t.a ?? 1]); g.uniform1f(U.uTerang, t.lit ?? 0); u4(P, 'uUV', t.uv || [0, t.geser || 0, 1, 1]); g.bindTexture(g.TEXTURE_2D, t.tex.t); g.uniform2f(U.uUkuran, 0, 0); gambarBentuk(P, dasar, petak); };
    g.enable(g.BLEND); g.blendFunc(g.ONE, g.ONE_MINUS_SRC_ALPHA); g.depthMask(false);
    for (const t of sc.cetak || []) if ((t.a ?? 1) > 0.001) tulis(t, M.mul(M.geser([t.x, t.y, t.z ?? 0.002]), M.mul(M.putar(t.rot || [0, 0, 0]), M.skala(t.w, t.h, 1))));
    g.depthMask(true); g.disable(g.BLEND); for (const o of sc.benda) benda(P, o, true);
    if (sc.lapis && sc.lapis.length) { g.uniform3f(U.uFokus, 1, 0, 0); g.disable(g.DEPTH_TEST); g.enable(g.BLEND); g.uniformMatrix4fv(U.uVP, false, M.mul(M.orto(L / 2, T / 2, -1, 1), M.geser([-L / 2, T / 2, 0])));
      for (const t of sc.lapis) { if ((t.a ?? 1) <= 0.001) continue; const m = M.mul(M.geser([t.x, -t.y, 0]), M.skala(t.w, t.h, 1)); if (t.pil) { g.uniform1i(U.uJenis, 6); u4(P, 'uWarna', [...warna(t.warna), t.a ?? 1]); u4(P, 'uLayar', [1, 1, 0, 0]); g.uniform2f(U.uUkuran, t.w, t.h); u4(P, 'uLengkung', [0, 0, 0, 0]); u4(P, 'uLayar', [t.w, t.h, t.pil, 0]); gambarBentuk(P, M.geser([t.x, -t.y, 0]), petak); g.uniform2f(U.uUkuran, 0, 0); } else tulis(t, m); } }
    g.disable(g.DEPTH_TEST); g.enable(g.BLEND); g.blendFunc(g.ONE, g.ONE); g.bindFramebuffer(g.FRAMEBUFFER, A.f); g.useProgram(PJ.p); g.bindTexture(g.TEXTURE_2D, S.t); g.uniform1f(PJ.u.uB, 1 / n); g.drawArrays(g.TRIANGLES, 0, 3); g.disable(g.BLEND);
  }
  const buf = new Uint8Array(L * T * 4);
  /** Menggambar satu frame. adegan(t) mengembalikan isi panggung pada detik t. */
  function frame(no, adegan, n, rana = 0.5) {
    g.bindFramebuffer(g.FRAMEBUFFER, A.f); g.clearColor(0, 0, 0, 0); g.clear(g.COLOR_BUFFER_BIT); let sc; const a = Math.floor(no) / FPS;
    for (let i = 0; i < n; i++) { sc = adegan((no + (rana * (i + 0.5)) / n) / FPS, a); sampel(sc, i, n); if (i % 8 === 7) g.flush(); }
    g.bindFramebuffer(g.FRAMEBUFFER, Z.f); g.viewport(0, 0, L, T); g.disable(g.DEPTH_TEST); g.useProgram(PA.p); g.bindTexture(g.TEXTURE_2D, A.t); g.uniform1f(PA.u.uF, no % 97); g.uniform4f(PA.u.uPudar, ...(sc.pudar ? [...warna(sc.pudar[0]), sc.pudar[1]] : [0, 0, 0, 0])); g.drawArrays(g.TRIANGLES, 0, 3);
    g.readPixels(0, 0, L, T, g.RGBA, g.UNSIGNED_BYTE, buf); return buf;
  }
  return { g, tekstur, frame, lin };
}
