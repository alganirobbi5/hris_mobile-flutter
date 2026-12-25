// Membuat iklan dari awal sampai jadi MP4:  node buat.mjs
//   1. musik dan efek suara   2. gambar   3. digabung ke ../dignity-hris-iklan.mp4
import { spawnSync } from 'node:child_process'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const DI = path.dirname(fileURLToPath(import.meta.url)), p = (...x) => path.join(DI, ...x), jalan = (c, a, o = {}) => { const r = spawnSync(c, a, { stdio: 'inherit', ...o }); if (r.status !== 0) { console.error('Gagal:', c, a[0]); process.exit(1); } };
const lewati = process.argv.includes('--hanya-gabung'); if (!lewati) { jalan(process.execPath, [p('audio/musik.mjs')]); jalan(process.execPath, [p('film/rakit.mjs'), ...process.argv.slice(2)]); }
const hasil = p('../dignity-hris-iklan.mp4');
jalan('ffmpeg', ['-v', 'error', '-y', '-i', p('../keluaran/gambar.mp4'), '-i', p('audio/campuran.wav'), '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '320k', '-ar', '48000', '-t', '42', '-movflags', '+faststart', '-metadata', 'title=Dignity HRIS', '-metadata:s:a:0', 'language=ind', hasil]);
console.log('Jadi:', hasil, (fs.statSync(hasil).size / 1e6).toFixed(1), 'MB');
