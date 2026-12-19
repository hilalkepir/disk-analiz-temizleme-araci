#!/bin/bash
set -euo pipefail

for komut in readlink rm rmdir; do
    command -v "$komut" >/dev/null || { printf 'Gerekli komut yok: %s\n' "$komut" >&2; exit 1; }
done
hedef="$HOME/.local/share/disk-araci"
baglanti="$HOME/.local/bin/disk-araci"
if [[ ! -d "$hedef" || -L "$hedef" || -L "$hedef/lib" || -L "$hedef/ui" ]]; then
    printf 'Geçerli kurulum dizini bulunamadı: %s\n' "$hedef" >&2
    exit 1
fi
if [[ ! -L "$baglanti" ]] || [[ $(readlink -- "$baglanti") != "$hedef/disk-araci" ]]; then
    printf 'Komut bağlantısı bu kuruluma ait değil; işlem durduruldu.\n' >&2
    exit 1
fi
if command -v crontab >/dev/null; then
    if gorevler=$(LC_ALL=C crontab -l 2>&1); then
        if [[ $gorevler == *' # DISK_ARACI_RAPOR'* ]]; then
            printf 'Önce disk-araci zamanlama-kaldir komutunu çalıştırın.\n' >&2
            exit 1
        fi
    elif [[ $gorevler != 'no crontab for '* || $gorevler == *$'\n'* ]]; then
        printf 'Cron görevleri kontrol edilemedi: %s\n' "$gorevler" >&2
        exit 1
    fi
fi
# Yalnızca kurulumun bilinen dosyalarını kaldır; günlük ve raporlara dokunma.
rm -- "$baglanti"
rm -f -- "$hedef/disk-araci" "$hedef/uninstall.sh" "$hedef/lib/disk.sh" \
    "$hedef/ui/cli.sh" "$hedef/ui/tui.sh" "$hedef/ui/gui.sh"
rmdir -- "$hedef/lib" "$hedef/ui" "$hedef"
printf 'Uygulama kaldırıldı. Günlükler ve raporlar korundu.\n'
