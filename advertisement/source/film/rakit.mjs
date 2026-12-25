// Merender iklan: Chrome tanpa jendela menggambar tiap frame, FFmpeg menyusunnya.
//   node rakit.mjs                       film penuh -> ../../keluaran/gambar.mp4
//   node rakit.mjs --foto 90,300         beberapa frame saja -> ../../keluaran/foto
//   node rakit.mjs --dari 0 --sampai 300 --sampel 8 --kecil   pratinjau cepat
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import os from 'node:os'; import { spawn, spawnSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
const DI = path.dirname(fileURLToPath(import.meta.url)), a = process.argv.slice(2);
const ops = (n, b) => { const i = a.indexOf('--' + n); return i < 0 ? b : a[i + 1]; }, ada = (n) => a.includes('--' + n);
const KE = path.resolve(ops('ke', path.join(DI, '../../keluaran'))); fs.mkdirSync(KE, { recursive: true });
const foto = ops('foto', ''), dari = +ops('dari', 0), sampai = +ops('sampai', 0), berkas = path.join(KE, ops('nama', 'gambar.mp4'));
const CHROME = process.env.CHROME || ['C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '/usr/bin/google-chrome'].find((p) => fs.existsSync(p));
// rekaman layar disimpan sebagai klip kecil; urutan gambarnya dibongkar sekali di awal
for (const k of fs.readdirSync(path.join(DI, 'klip'))) { const d = path.join(DI, 'rekaman', k.replace('.mp4', '')); if (fs.existsSync(d)) continue; fs.mkdirSync(d); console.log('membongkar', k); const r = spawnSync('ffmpeg', ['-v', 'error', '-i', path.join(DI, 'klip', k), '-vf', 'scale=in_color_matrix=bt709:out_range=pc', '-start_number', '0', '-q:v', '2', path.join(d, '%04d.jpg')], { stdio: 'inherit' }); if (r.status !== 0) process.exit(1); }
const JENIS = { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.ttf': 'font/ttf' };
let ff, n = 0, mulai = Date.now(), krom; const tulis = (s, b) => new Promise((r) => (s.write(b) ? r() : s.once('drain', r)));
const buka = () => { ff = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '1920x1080', '-r', '30', '-i', '-', ...(ada('kecil') ? ['-vf', 'scale=960:-2', '-c:v', 'libx264', '-crf', '20', '-preset', 'veryfast'] : ['-vf', 'scale=out_color_matrix=bt709:out_range=tv', '-c:v', 'libx264', '-crf', '14', '-preset', 'medium', '-profile:v', 'high', '-level', '4.2', '-g', '60']), '-pix_fmt', 'yuv420p', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv', berkas], { stdio: ['pipe', 'inherit', 'inherit'] }); };
const badan = (q) => new Promise((r) => { const b = []; q.on('data', (d) => b.push(d)); q.on('end', () => r(Buffer.concat(b))); });
const selesai = async (kode) => { krom?.kill(); if (ff) { ff.stdin.end(); await new Promise((r) => ff.on('close', r)); } console.log(`${n} frame, ${((Date.now() - mulai) / 1000).toFixed(1)} detik`); process.exit(kode); };
const s = http.createServer(async (q, r) => {
  const u = new URL(q.url, 'http://x');
  if (q.method === 'POST') { const b = await badan(q);
    if (u.pathname === '/catat') console.log(b.toString()); if (u.pathname === '/galat') { console.error('GALAT', b.toString()); r.end(); return selesai(1); }
    if (u.pathname === '/frame') { n++; const no = u.searchParams.get('no'); if (foto) { const d = path.join(KE, 'foto'); fs.mkdirSync(d, { recursive: true }); const f = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '1920x1080', '-i', '-', path.join(d, no.padStart(4, '0') + '.png')], { stdio: ['pipe', 'inherit', 'inherit'] }); f.stdin.end(b); await new Promise((z) => f.on('close', z)); } else { if (!ff) buka(); await tulis(ff.stdin, b); if (n % 60 === 0) console.log(`frame ${no}  ${((Date.now() - mulai) / n).toFixed(0)} ms/frame`); } }
    r.end(); if (u.pathname === '/selesai') selesai(0); return; }
  const f = path.join(DI, decodeURIComponent(u.pathname === '/' ? '/index.html' : u.pathname)); if (!f.startsWith(DI) || !fs.existsSync(f)) { r.statusCode = 404; return r.end(); }
  r.setHeader('content-type', JENIS[path.extname(f)] || 'application/octet-stream'); fs.createReadStream(f).pipe(r);
}).listen(0, '127.0.0.1', () => {
  const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'iklan-')); const url = `http://127.0.0.1:${s.address().port}/?foto=${foto}&dari=${dari}&sampai=${sampai}&sampel=${ops('sampel', '')}`;
  krom = spawn(CHROME, ['--headless=new', '--use-angle=' + ops('angle', 'd3d11'), '--ignore-gpu-blocklist', '--enable-gpu', '--no-first-run', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--user-data-dir=' + prof, '--window-size=1920,1080', url], { stdio: 'ignore' });
});
