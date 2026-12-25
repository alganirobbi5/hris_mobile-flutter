// Naskah gerak iklan Dignity HRIS. 120 BPM, 30 fps: 1 ketukan = 15 frame.
import { buatMesin, E, k, naik, V, TINGGI, BINGKAI } from './mesin.js';
import { kertas } from './kertas.js';

const DURASI = 42, UNGU = '#5B4CFF', TINTA = '#1B1B2F', MEJA = '#cdc9c1', TERANG = '#e6e7ef', MALAM = '#17182b';
const jepit01 = (x) => Math.min(1, Math.max(0, x));
const HP = [1 + 2 * BINGKAI, TINGGI + 2 * BINGKAI];

export async function buatFilm(kanvas) {
  for (const [n, f, b] of [['LF', 'LibreFranklin-Medium', 500], ['LF', 'LibreFranklin-SemiBold', 600], ['LF', 'LibreFranklin-Bold', 700], ['LF', 'LibreFranklin-ExtraBold', 800], ['RM', 'RobotoMono-Regular', 400], ['MW', 'Merriweather-Regular', 400], ['RB', 'Roboto-Medium', 500]]) document.fonts.add(await new FontFace(n, `url(font/${f}.ttf)`, { weight: String(b) }).load());
  const m = buatMesin(kanvas), gambar = async (u) => createImageBitmap(await (await fetch(u)).blob(), { premultiplyAlpha: 'none', colorSpaceConversion: 'none' });

  // ---------- bahan ----------
  const K = {}; for (const [n, f] of Object.entries(kertas)) { const c = f(); K[n] = { ...m.tekstur(c), r: c.height / c.width }; }
  const D = {}; for (const n of ['notif', 'beranda', 'slip', 'klaim', 'performance', 'tiket', 'izin', 'laporan', 'struktur', 'setuju_daftar', 'cuti_siap']) D[n] = m.tekstur(await gambar(`rekaman/${n}.png`));
  const logo = m.tekstur(await gambar('aset/icon-dignity.png'));
  const status = (() => { const c = new OffscreenCanvas(1170, 114), x = c.getContext('2d'); x.fillStyle = '#000'; x.fillRect(0, 0, 1170, 114); x.fillStyle = '#fff'; x.font = '500 42px RB'; x.fillText('09:16', 78, 74); x.lineWidth = 4; x.strokeStyle = '#fff'; x.beginPath(); x.roundRect(1030, 42, 54, 32, 9); x.stroke(); x.fillRect(1037, 49, 34, 18); x.fillRect(1087, 51, 6, 14); for (let i = 0; i < 4; i++) x.fillRect(950 + i * 14, 74 - (i + 1) * 8, 9, (i + 1) * 8); return m.tekstur(c, { warna: false }); })();

  const cache = new Map();
  /** Tulisan sebagai tekstur; tinggi kotak = 1,3 kali ukuran huruf. */
  function kata(s, b = 800, j = -0.035, f = 'LF') { const id = s + b + j + f; if (cache.has(id)) return cache.get(id); const u = 220, c = new OffscreenCanvas(8, 8); let x = c.getContext('2d'); const pasang = () => { x.font = `${b} ${u}px ${f}`; x.letterSpacing = `${j * u}px`; x.fillStyle = '#fff'; }; pasang(); const w = Math.ceil(x.measureText(s).width) + 24; c.width = w; c.height = u * 1.3; x = c.getContext('2d'); pasang(); x.fillText(s, 12, u); const o = { ...m.tekstur(c), r: w / (u * 1.3) }; cache.set(id, o); return o; }
  /** Baris yang naik dari balik garis (masuk pada a) dan pergi ke atas (keluar pada z). */
  const sembul = (t, a, z = 1e9, l = 0.55) => ({ geser: t < z ? -(1 - naik(t, a, l)) : E.masuk((t - z) / 0.28), a: t < a - 0.02 || t > z + 0.28 ? 0 : 1 });
  const cetak = (s, x, y, u, t, a, { z, warna = TINTA, b = 800, lit = 1, j, tengah = false, rot, zz } = {}) => { const q = kata(s, b, j), h = u * 1.3, w = h * q.r; return { tex: q, x: tengah ? x : x + w / 2, y, w, h, warna, lit, rot, z: zz, ...sembul(t, a, z) }; };
  const lapis = (s, x, y, u, t, a, { z, warna = TINTA, b = 800, j, tengah = false } = {}) => { const q = kata(s, b, j), h = u * 1.3, w = h * q.r; return { tex: q, x: tengah ? x : x + w / 2, y, w, h, warna, ...sembul(t, a, z) }; };

  // ---------- rekaman aplikasi ----------
  const slot = {}, butuh = new Map(); const JML = { kartu: 150, absen: 135, cuti_isi: 75, cuti_kirim: 90, setuju: 120, hr: 90 };
  const seq = (n, f, id = n) => { f = Math.max(0, Math.min(JML[n] - 1, Math.floor(f + 1e-4))); butuh.set(id, `${n}/${String(f).padStart(4, '0')}`); return slot[id]?.tex; };
  // titik sentuh, tepat di tombol yang ditekan saat direkam: [frame, x, y] pada layar 390 x 844
  const SENTUH = { absen: [[45, 195, 542]], cuti_kirim: [[15, 195, 675]], setuju: [[15, 113, 547], [48, 276, 544]] }, alas = new OffscreenCanvas(1170, 2532);
  function sentuh(n, f, b) { const s = (SENTUH[n] || []).find(([q]) => f >= q - 8 && f <= q + 7); if (!s) return b; const x = alas.getContext('2d'), d = f - s[0], a = d < 0 ? E.keluar((d + 9) / 5) : 1 - E.lembut(d / 7), r = 78 * (d < 0 ? V.mix(1.45, 0.86, E.dua((d + 8) / 8)) : 0.86 + 0.5 * E.keluar(d / 7)); x.globalAlpha = 1; x.drawImage(b, 0, 0); x.globalAlpha = a; x.beginPath(); x.arc(s[1] * 3, s[2] * 3, r, 0, 7); x.fillStyle = 'rgba(20,20,45,0.26)'; x.fill(); x.lineWidth = 7; x.strokeStyle = 'rgba(255,255,255,0.92)'; x.stroke(); return alas; }
  // pergantian halaman di dalam layar: halaman baru naik sambil memudar, seperti di Android
  const GANTI = { c: new OffscreenCanvas(1170, 2532), tex: null, p: -1 };

  // ---------- gerak dasar ----------
  const hp = (tex, pos, rot = [0, 0, 0], o = {}) => ({ jenis: 'hp', tex, pos, rot, status: TINTA, ...o });
  const lembar = (n, w, pos, rot = [0, 0, 0], o = {}) => ({ jenis: 'kertas', tex: K[n], w, h: w * K[n].r, pos, rot, ...o });
  /** Kertas jatuh: mendarat tepat pada detik a, melengkung lalu rata. */
  const jatuh = (n, w, x, y, z, putar, a, t, dari = [1.2, -1.6]) => { if (t < a - 0.34) return null; const p = E.jatuh((t - a + 0.34) / 0.34), q = Math.exp(-Math.max(0, t - a) * 13) * Math.cos(Math.max(0, t - a) * 24), l = t < a ? 0.5 * (1 - p) + 0.12 : 0.12 * q; return lembar(n, w, [x + dari[0] * (1 - p), y + dari[1] * (1 - p), z + 3.6 * (1 - p) + Math.abs(l) * 0.12], [(1 - p) * 34, (1 - p) * -26, putar + (1 - p) * 30], { lengkung: [0.8, 0.6, l, 0] }); };
  const guncang = (t, daftar, s = 0.012) => { let x = 0, y = 0; for (const a of daftar) if (t >= a) { const q = Math.exp(-(t - a) * 17) * s; x += Math.sin((t - a) * 90) * q; y += Math.cos((t - a) * 75) * q; } return [x, y, 0]; };
  const LAMPU = { pos: [-3.4, 4.6, 7.5] };

  // ============ 1. PEMBUKA 0-4 : satu formulir, satu hari cuti ============
  function pembuka(t) {
    const g = E.dua((t - 1.72) / 0.62), X = 1.42; const goy = guncang(t, [0.27, 2.25], 0.014);
    const arah = V.add(V.mix([0.32 + t * 0.03, 0.4, 0], [0.36 + (t - 2) * 0.03, -0.72, 0], g), goy), mata = V.add(V.mix([-0.35, -1.75, 3.55 - t * 0.09], [0.62, -2.6, 3.3 - (t - 2) * 0.12], g), goy);
    const f = jatuh('cuti', 2.1, X, 0, 0.012, -3.5, 0.27, t, [0.4, -1.2]), c = t > 1.8 ? jatuh('catatan', 0.6, X + 0.03, -0.63, 0.03, 5, 2.25, t, [0.8, -0.8]) : null;
    if (c) c.lengkung = [0, -1, 0.05 + Math.abs(c.lengkung[2]), 0];
    return { bidang: MEJA, benda: [f, c].filter(Boolean), kam: { mata, arah, fov: 30, bukaan: 0.045, fokus: V.mix([0.9, 0.42, 0], [0.9, -0.66, 0], g), miring: V.mix(-1.5, 1, g) }, lampu: { ...LAMPU, luas: 4.5, sorot: [0.2, 0.2, 3.2, 0.42] },
      cetak: [cetak('Cuti', -1.24, 0.7, 0.47, t, 0.5, { z: 1.7 }), cetak('sehari.', -1.24, 0.23, 0.47, t, 0.62, { z: 1.74 }), cetak('Ngurusnya', -1.27, -0.52, 0.27, t, 2.0), cetak('berhari-hari.', -1.27, -0.83, 0.27, t, 2.5, { warna: UNGU })], pudar: ['#000000', 1 - E.keluar(t / 0.25)] };
  }

  // ============ 2. MASALAH 4-8 : semuanya kertas ============
  const TUMPUK = [['absen', 1.5, -2.35, 1.0, 8, 4.5], ['cuti', 2.1, 2.25, 0.75, -7, 5.0], ['klaim', 2.1, -2.0, -1.15, -11, 5.5], ['kuitansi', 1.7, -1.2, -0.75, 9, 5.75], ['slip', 2.3, 2.05, -1.15, 5, 6.0], ['rekap', 2.9, 0.15, 0.35, -4, 6.25], ['surat', 2.1, -2.75, 0.1, 13, 6.5], ['memo', 2.1, 2.9, 0.15, -14, 6.625], ['kuitansi', 1.7, 0.7, -1.6, -8, 6.75], ['absen', 1.5, 0.45, 0.35, 11, 6.875]];
  function masalah(t) {
    const benda = []; TUMPUK.forEach(([n, w, x, y, r, a], i) => {
      const o = jatuh(n, w, x, y, 0.014 + i * 0.014, r, a, t, [x * 0.25, -1.4]); if (!o) return; const p = E.masuk((t - 7.0 - (TUMPUK.length - i) * 0.022) / 0.72);
      if (p > 0) { const sudut = 360 * E.masuk((t - 7.3) / 0.7), z = 2.5 + i * 0.012, h0 = o.h, q = (sudut * Math.PI) / 180, dz = (i - 5) * 0.012; o.pos = V.mix(o.pos, [Math.sin(q) * dz, 0, 2.5 + Math.cos(q) * dz], p); o.rot = [0, sudut, r * (1 - p)]; o.w = V.mix(w, HP[0], p); o.h = V.mix(h0, HP[1], p); o.lengkung = [0.6, 0.8, 0.5 * Math.sin(p * Math.PI), 0]; }
      benda.push(o); });
    const G = guncang(t, TUMPUK.map((q) => q[5]), 0.02), d = k(t, [[4, 9.4], [7, 8.7, E.lin], [8, 6.6, E.masuk]]);
    const kt = (s, x, y, a) => cetak(s, x, y, 0.92, t, a, { tengah: true });
    return { bidang: MEJA, benda, kam: { mata: [G[0], -0.9 + G[1], d], arah: [G[0], G[1] - 0.05, 0], fov: 30, bukaan: 0.03, fokus: [0, 0, k(t, [[7, 0], [8, 2.5, E.masuk]])], miring: k(t, [[4, -2.5], [8, 2.5, E.lin]]) }, lampu: { ...LAMPU, luas: 6.5, sorot: [-0.8, 0.8, 5.2, 0.42] },
      cetak: [kt('Absen,', -2.1, 1.1, 3.98), kt('cuti,', 2.1, 1.1, 4.48), kt('klaim,', -2.1, -1.05, 4.98), kt('slip gaji.', 2.0, -1.05, 5.48)] };
  }

  // ============ 3. SOLUSI 8-12 : tumpukan itu menjadi satu ponsel ============
  function solusi(t, a) {
    const f = (a - 8) * 30, tex = f < 93 ? seq('kartu', f) : seq('absen', 0), s = E.keluar((t - 8) / 1.5), m2 = E.masuk((t - 11.2) / 0.8);
    const ry = V.mix(-360, k(t, [[8, -9], [11.2, 9, E.lembut]]), s), z = V.mix(2.5, 1.12, E.keluar((t - 8) / 1.1));
    const g = guncang(t, [8, 10.5], 0.02);
    return { bidang: UNGU, benda: [hp(tex, [0, 0, z], [k(t, [[8, 6], [11, -3, E.lembut]]), ry, 0], { status: f < 90 ? '#ffffff' : TINTA })], status,
      kam: { mata: V.add([0, V.mix(-0.45, 0.2, m2), V.mix(6.6 - s * 0.35 - (t - 8) * 0.12, 2.6, m2)], g), arah: V.add([0, V.mix(0, 0.5, m2), 0.4], g), fov: 30, bukaan: 0.05, fokus: [0, 0, z], miring: V.mix(2.5, 0, E.keluar((t - 8) / 1.2)) }, lampu: { ...LAMPU, luas: 4.6, lebar: 2, sorot: [-0.6, 0.7, 4.2, 0.62] },
      cetak: [cetak('Sekarang', -2.5, 0.02, 0.34, t, 8.5, { warna: '#ffffff', lit: 0.35, z: 11.1 }), cetak('cukup satu.', 0.74, 0.02, 0.34, t, 9.0, { warna: '#ffffff', lit: 0.35, z: 11.16 })], pudar: ['#ffffff', 0.5 * Math.exp(-(t - 8) * 16)] };
  }

  // ============ 4a. ABSEN 12-17 dan 4b. CUTI 17-23 (satu gerakan kamera) ============
  const PX = 9; // letak panggung cuti di sebelah kanan panggung absen
  function kerja(t, a) {
    const g = E.dua((t - 13.35) / 0.95), w = E.dua((t - 16.55) / 0.8), v = E.dua((t - 18.75) / 0.8); const benda = [], tulisan = [];
    if (t < 17.4) { // ponsel absen: tergeletak, lalu berdiri
      const tap = Math.exp(-Math.max(0, t - 14.5) * 14) * (t > 14.5 ? 1 : 0);
      benda.push(hp(seq('absen', (a - 13) * 30), [V.mix(0, 1.2, g), 0, V.mix(0.06, 1.02, g) - tap * 0.05], [V.mix(0, -5, g), V.mix(0, k(t, [[13.4, -20], [17, -9, E.lembut]]), g), V.mix(0, 2, g)]));
      tulisan.push(cetak('Absen dari', -2.36, 0.62, 0.42, t, 13.95, { z: 16.5 }), cetak('lokasi kantor.', -2.36, 0.12, 0.42, t, 14.08, { z: 16.54 }), cetak('Radius tiap divisi diatur oleh HR.', -2.33, -0.36, 0.145, t, 14.5, { b: 500, j: -0.01, warna: '#565872', z: 16.58 }));
    }
    if (t > 16.4) { // ponsel Laras
      const f = t < 19 ? seq('cuti_isi', (a - 17) * 36) : null, tukar = (a - 21.95) / 0.26; let tex = f || (a < 21.95 ? seq('cuti_kirim', (a - 19.0) * 30) : tukar >= 1 ? D.notif : GANTI.tex);
      const tap = t > 19.5 ? Math.exp(-(t - 19.5) * 14) : 0;
      benda.push(hp(tex, [PX + V.mix(0.5, -1.7, v), 0, 0.55 - tap * 0.05], [V.mix(-10, -4, v), V.mix(-22, k(t, [[19, 17], [23, 11, E.lembut]]), v), V.mix(3, 0, v)]));
    }
    if (t > 19.4) { // ponsel Nadia masuk dari kanan
      const p = E.keluar((t - 19.5) / 0.9), f = (a - 19.9) * 30, tap = [20.4, 21.5].reduce((s, q) => s + (t > q ? Math.exp(-(t - q) * 14) : 0), 0);
      benda.push(hp(f < 0 ? D.setuju_daftar : seq('setuju', f), [PX + V.mix(5.2, 1.7, p), 0, V.mix(1.4, 0.55, p) - tap * 0.05], [-4, V.mix(-70, k(t, [[20.5, -17], [23, -11, E.lembut]]), p), 0]));
      const c = { tengah: true }; tulisan.push(cetak('Diajukan.', PX, 0.56, 0.36, t, 19.5, c), cetak('Disetujui.', PX, 0.06, 0.36, t, 21.5, c), cetak('Beres.', PX, -0.44, 0.36, t, 22.0, { ...c, warna: UNGU }));
      tulisan.push(cetak('Karyawan', PX - 1.72, -1.34, 0.13, t, 20.0, { ...c, b: 600, j: 0, warna: '#565872' }), cetak('Atasan', PX + 1.72, -1.34, 0.13, t, 20.3, { ...c, b: 600, j: 0, warna: '#565872' }));
    }
    const geser = (t - 12) * 0.16; let mata = V.mix([-0.62 + geser * 1.5, -0.86 + geser * 0.5, 1.22 - geser * 0.5], [-0.05, -0.5, 5.85 - (t - 13.4) * 0.09], g), arah = V.mix([-0.02 + geser * 0.25, 0.53, 0.08], [-0.05, 0, 0.2], g), fokus = V.mix([0, 0.52, 0.1], [1.22, 0, 1.02], g), bukaan = V.mix(0.034, 0.045, g), fov = V.mix(34, 30, g);
    const s = (t - 17) * 0.05; mata = V.mix(mata, [PX - 0.55 + s, -1.05 + s, 2.95 - s * 2], w); arah = V.mix(arah, [PX + 0.1 + s * 0.4, -0.28 - s * 0.6, 0.45], w); fokus = V.mix(fokus, [PX + 0.42, -0.25, 0.62], w); fov = V.mix(fov, 28, w);
    mata = V.mix(mata, [PX + (t - 21) * 0.05, -0.5, 5.75 - (t - 19) * 0.05], v); arah = V.mix(arah, [PX, -0.06, 0.2], v); fokus = V.mix(fokus, [PX - 1.7, 0, 0.6], v); fov = V.mix(fov, 30, v); bukaan = V.mix(bukaan, 0.03, v);
    const n = E.dua((t - 19.78) / 0.58) * (1 - E.dua((t - 21.56) / 0.52)); mata = V.mix(mata, [PX + 0.75, -0.5, 4.35], n); arah = V.mix(arah, [PX + 1.02, 0.02, 0.4], n); fokus = V.mix(fokus, [PX + 1.7, 0, 0.6], n);
    const G = guncang(t, [14.5, 19.5, 20.4, 21.5], 0.008); mata = V.add(mata, G); arah = V.add(arah, G);
    const lap = []; if (t > 16.8 && t < 19.2) lap.push(lapis('Ajukan', 150, 470, 150, t, 17.15, { z: 18.72 }), lapis('cuti.', 150, 630, 150, t, 17.27, { z: 18.76 }));
    return { bidang: TERANG, latar: '#bfc0c8', benda, cetak: tulisan, lapis: lap, status, kam: { mata, arah, fokus, bukaan, fov }, lampu: { ...LAMPU, pusat: [V.mix(V.mix(0.4, PX, w), PX, v), 0, 0], luas: V.mix(3.4, 4.6, v), sorot: [arah[0] - 0.8, 0.9, 4.6, 0.66] } };
  }

  // ============ 4c. STRUKTUR 23-27 : gedung perusahaan, naik lift ============
  const AT = 690, BW = 4040, PT = (BW - AT) / 1170, Yy = (px) => PT / 2 - ((px - AT) / (BW - AT)) * PT; // piksel gambar -> tinggi dunia
  const LANTAI = [[3800], [3543, 'Operasional'], [3039, 'Marketing'], [2535, 'Keuangan'], [2031, 'ICT'], [1522, 'HRD & Umum']];
  function struktur(t) {
    const y = k(t, [...LANTAI.map(([p], i) => [22.62 + i * 0.5, Yy(p), E.halus])]), o = E.dua((t - 25.45) / 0.8);
    const mata = V.mix([-0.95 + (t - 23) * 0.09, y - 0.2, 2.18], [-1.42, -0.15, 6.7], o), arah = V.mix([-0.42, y, 0.4], [-1.42, 0.03, 0.2], o); const lap = [];
    for (let i = 1; i < 6; i++) { const a = 22.4 + i * 0.5, z = i === 5 ? 25.4 : a + 0.5; if (t < a - 0.01 || t > z + 0.4) continue; const roda = (d) => ({ geser: E.halus((t - z - d) / 0.34) - (1 - E.halus((t - a - d) / 0.34)) }); lap.push({ ...lapis(String(i), 150, 560, 470, t, a, { warna: '#ffffff' }), a: 1, ...roda(0) }, { ...lapis(LANTAI[i][1], 170, 842, 58, t, a, { warna: '#ffffff', b: 600, j: -0.015 }), a: 1, ...roda(0.05) }); }
    return { bidang: MALAM, benda: [{ jenis: 'panel', panel: { w: 1, h: PT, r: 0.035, d: 0.06 }, tex: D.struktur, potong: [0, AT / 4680, 1, (BW - AT) / 4680], pos: [0, 0, 0.5], rot: [0, k(t, [[23, -17], [25.5, -7, E.lembut], [27, -13, E.lembut]]), 0] }], lapis: lap,
      kam: { mata, arah, fov: 30, bukaan: V.mix(0.022, 0.02, o), fokus: [0, y * (1 - o), 0.55] }, lampu: { ...LAMPU, pusat: [0, V.mix(y, 0, o), 0], luas: V.mix(3, 4.2, o), kunci: [1.0, 0.98, 1.02], sorot: [arah[0], arah[1] + 0.5, 3.6, 0.35] },
      cetak: [cetak('Seluruh kantor,', -3.6, 0.36, 0.33, t, 25.75, { warna: '#ffffff', lit: 0 }), cetak('lantai demi lantai.', -3.6, -0.06, 0.33, t, 25.87, { warna: '#ffffff', lit: 0 })] };
  }

  // ============ 4d. FITUR LAIN 27-31 : satu ketukan satu fitur ============
  const FITUR = [['Slip gaji', 'slip'], ['Klaim medis', 'klaim'], ['Kinerja', 'performance'], ['Tiket HR', 'tiket'], ['Izin keluar', 'izin'], ['Laporan', 'laporan']], JA = 3.7;
  function fitur(t) {
    const x = k(t, FITUR.flatMap(([,], i) => (i ? [[27 + i * 0.5 - 0.1, (i - 1) * JA + 0.06], [27 + i * 0.5 + 0.24, i * JA, E.dua]] : [[26.9, -0.4], [27.3, 0, E.keluar]]))), o = E.dua((t - 29.95) / 0.8), tg = 2.5 * JA;
    const benda = FITUR.map(([, n], i) => { const q = E.keluar((t - 27 - i * 0.5 + 0.1) / 0.6), X = V.mix(i * JA + 0.95, tg + (i - 2.5) * 1.42, o); return hp(D[n], [X, V.mix(0, (i % 2 ? -0.12 : 0.12), o), V.mix(V.mix(1.3, 0.6, q), 0.5, o)], [-4 * (1 - o), V.mix(V.mix(-46, -14, q), 0, o), 0], n === 'tiket' ? { potong: [0, 0, 1, 844 / 1500] } : {}); });
    const tulisan = FITUR.map(([s], i) => cetak(s, i * JA - 1.95, 0.02, 0.38, t, 27 + i * 0.5 - 0.04, { warna: '#ffffff', lit: 0.3, z: 29.9 }));
    return { bidang: UNGU, benda, cetak: tulisan, status, kam: { mata: [V.mix(x, tg, o), V.mix(-0.35, -0.5, o), V.mix(5.2, 9.0 - (t - 30) * 0.2, o)], arah: [V.mix(x, tg, o), 0, 0.2], fov: 30, bukaan: 0.02, fokus: [V.mix(x + 0.9, tg, o), 0, 0.55] }, lampu: { ...LAMPU, pusat: [V.mix(x, tg, o), 0, 0], luas: V.mix(4, 6, o), lebar: 2, sorot: [V.mix(x, tg, o) - 0.6, 0.8, V.mix(4.4, 7, o), 0.62] } };
  }

  // ============ 5. PENGALAMAN 31-36 : tiga peran, satu data ============
  function peran(t, a) {
    const J = 2.02, c = E.dua((t - 34.6) / 1.0), p = [31.0, 31.5, 32.0].map((q) => E.keluar((t - q + 0.06) / 0.9)), u = E.dua((t - 35.0) / 0.95), pt = E.lembut((t - 35.1) / 0.75);
    const isi = [[D.beranda, -J, 13], [D.setuju_daftar, 0, 0], [seq('hr', (a - 32.3) * 30), J, -13]];
    const benda = isi.map(([tex, x, r], i) => hp(tex, [x * (1 - c), V.mix(-3.6, -0.1, p[i]) + c * 0.1, V.mix(0.55, i === 1 ? 0.75 : 0.62 - 0.02 * i, c)], [V.mix(-30, -3, p[i]) * (1 - u), r * (1 - c) + 90 * u, 0]));
    const h = { tengah: true, b: 600, j: 0, z: 34.5, warna: '#565872' };
    return { bidang: V.mix(m.lin(TERANG), [1.6, 1.6, 1.6], pt), benda, status, kam: { mata: [k(t, [[31, -0.5], [35, 0.35, E.lembut], [36, 0, E.lembut]]), V.mix(-0.45, 0, c), k(t, [[31, 7.1], [34.6, 6.8, E.lembut], [36, 8.2, E.dua]])], arah: [0, V.mix(-0.02, 0, c), 0.2], fov: 30, bukaan: 0.02 * (1 - c), fokus: [0, 0, 0.6] },
      lampu: { ...LAMPU, luas: 4.8, sorot: [-0.8, 0.9, 5, V.mix(0.68, 1, pt)], amb: V.mix([0.36, 0.365, 0.38], [0.95, 0.95, 0.95], pt) },
      cetak: [cetak('Karyawan', -J, -1.52, 0.15, t, 31.2, h), cetak('Atasan', 0, -1.52, 0.15, t, 31.7, h), cetak('HR', J, -1.52, 0.15, t, 32.2, h), cetak('Tiga peran, satu data yang sama.', 0, 1.45, 0.28, t, 33.0, { tengah: true, z: 34.5 })] };
  }

  // ============ 6. PENUTUP 36-42 ============
  const LG = [115, 395, 792, 234]; // kotak logo di dalam gambar aslinya (dari berkas merek, tidak diubah)
  function penutup(t) {
    const w = 900, h = (w * LG[3]) / LG[2], kiri = 960 - w / 2 - 14, kanan = 960 + w / 2 + 14, mati = E.lembut((t - 41.45) / 0.5);
    // tepi ponsel dari adegan sebelumnya menjadi garis yang menyapu logo keluar
    const gx = k(t, [[36, 960], [36.26, kiri, E.dua], [36.95, kanan, E.halus]]), p = jepit01((gx - (960 - w / 2)) / w), sapu = t > 36.26 ? p : 0;
    const l = sapu > 0 ? [{ tex: logo, gambar: 1, x: 960 - w / 2 + (w * sapu) / 2, y: 372, w: w * sapu, h, warna: '#ffffff', uv: [LG[0] / 1024, LG[1] / 1024, (LG[2] * sapu) / 1024, LG[3] / 1024] }] : [];
    l.push({ pil: 1, x: gx, y: k(t, [[36, 540], [36.26, 372, E.dua]]), w: k(t, [[36, 26], [36.26, 9, E.dua]]), h: k(t, [[36, 630], [36.26, h * 1.12, E.dua], [36.8, h * 1.12], [37.05, 0, E.masuk]]), warna: '#2b2c33' });
    const tekan = Math.exp(-(((t - 40) / 0.09) ** 2)), q = E.keluar((t - 38) / 0.7);
    l.push(lapis('Urusan kerja, beres di satu aplikasi.', 960, 620, 62, t, 37.0, { tengah: true, b: 700, j: -0.025 }));
    const lb = 640 * (1 - tekan * 0.025), tb = 108 * (1 - tekan * 0.05), y = 792 + (1 - q) * 40; l.push({ pil: 33, x: 960, y, w: lb, h: tb, warna: tekan > 0.02 ? V.mix(m.lin(UNGU), m.lin('#4436D6'), tekan) : UNGU, a: q });
    const e = kata('Mulai pakai di perusahaanmu', 600, -0.012); l.push({ tex: e, x: 960, y: y + 2, w: 38 * 1.3 * e.r * (1 - tekan * 0.025), h: 38 * 1.3 * (1 - tekan * 0.025), warna: '#ffffff', a: q });
    const dorong = 1 + 0.028 * jepit01((t - 37) / 5); for (const o of l) { o.x = 960 + (o.x - 960) * dorong; o.y = 560 + (o.y - 560) * dorong; o.w *= dorong; o.h *= dorong; }
    const n = kata('Nama dan data di video ini hanya contoh. Peta: © OpenStreetMap contributors.', 500, 0); l.push({ tex: n, x: 960, y: 1014, w: 21 * 1.3 * n.r, h: 21 * 1.3, warna: '#7A7A9D', a: E.lembut((t - 38.2) / 0.6) });
    return { latar: '#ffffff', benda: [], lapis: l, kam: { mata: [0, 0, 5], arah: [0, 0, 0] }, pudar: ['#ffffff', mati] };
  }

  const BABAK = [[4, pembuka], [8, masalah], [12, solusi], [23, kerja], [27, struktur], [31, fitur], [36, peran], [99, penutup]];
  const adegan = (t, a) => BABAK.find(([z]) => a < z - 1e-6)[1](t, a);
  // sampel per frame: lebih banyak saat blur lensa atau geraknya besar
  const sampel = (n) => { const t = n / 30; return t < 4 ? 48 : t < 8 ? 40 : t < 12 ? 40 : t < 13.6 ? 56 : t > 16.5 && t < 19.6 ? 56 : t > 23 && t < 26.3 ? 48 : t >= 36 ? 8 : 36; };

  async function siapkan(n) {
    butuh.clear(); const a = n / 30; adegan(a, a); await Promise.all([...butuh].map(async ([id, f]) => { if (slot[id]?.f === f) return; const b = await gambar(`rekaman/${f}.jpg`), [n, no] = f.split('/'); slot[id] = { f, tex: m.tekstur(sentuh(n, +no, b), { ulang: slot[id]?.tex }) }; b.close(); }));
    const p = (a - 21.95) / 0.26; if (p >= 0 && p < 1) { GANTI.asal ||= await gambar(`rekaman/cuti_kirim/0089.jpg`); GANTI.tuju ||= await gambar('rekaman/notif.png'); const x = GANTI.c.getContext('2d'), q = E.keluar(p); x.globalAlpha = 1; x.drawImage(GANTI.asal, 0, 0); x.globalAlpha = q; x.drawImage(GANTI.tuju, 0, 300 * (1 - q)); GANTI.tex = m.tekstur(GANTI.c, { ulang: GANTI.tex }); }
  }
  return { jumlah: DURASI * 30, siapkan, gambar: (n, s) => m.frame(n, adegan, s || sampel(n), n >= 1080 ? 0.14 : 0.5) };
}
