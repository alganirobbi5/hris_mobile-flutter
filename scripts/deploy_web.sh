#!/usr/bin/env bash
# Deploy build web HRIS ke VPS dengan aman (backup dulu, lalu extract).
#
# Pemakaian:
#   ./deploy_web.sh /var/www/html /path/ke/web-release-2.9.6.zip
#
# Argumen 1: folder web root yang dilayani domain (mis. /var/www/html)
# Argumen 2: file zip hasil `flutter build web` (mis. build/web-release-2.9.6.zip)
#
# Script ini TIDAK menghapus file di luar web root dan berhenti bila ada
# masalah, supaya web lama tidak hilang tanpa cadangan.

set -euo pipefail

WEB_ROOT="${1:-}"
ZIP_FILE="${2:-}"

if [ -z "$WEB_ROOT" ] || [ -z "$ZIP_FILE" ]; then
  echo "Pemakaian: $0 <web_root> <file_zip>"
  echo "Contoh:    $0 /var/www/html ./web-release-2.9.6.zip"
  exit 1
fi

if [ ! -d "$WEB_ROOT" ]; then
  echo "ERROR: folder web root tidak ditemukan: $WEB_ROOT"
  exit 1
fi

if [ ! -f "$ZIP_FILE" ]; then
  echo "ERROR: file zip tidak ditemukan: $ZIP_FILE"
  exit 1
fi

if ! command -v unzip >/dev/null 2>&1; then
  echo "ERROR: 'unzip' belum terpasang. Coba: apt install unzip"
  exit 1
fi

BACKUP_DIR="${WEB_ROOT%/}-backup-$(date +%Y%m%d-%H%M%S)"
echo "==> Backup web lama ke: $BACKUP_DIR"
cp -a "$WEB_ROOT" "$BACKUP_DIR"

echo "==> Extract build baru ke: $WEB_ROOT"
unzip -o "$ZIP_FILE" -d "$WEB_ROOT" >/dev/null

echo "==> Versi yang sekarang terpasang:"
cat "$WEB_ROOT/version.json" 2>/dev/null || echo "(version.json tidak ditemukan)"

echo ""
echo "Selesai. Backup lama ada di: $BACKUP_DIR"
echo "Cek di browser incognito: https://hris.deswaintegragroup.id/version.json"
echo "Jika versi belum berubah, minta pengguna hard refresh (Ctrl+Shift+R)."
