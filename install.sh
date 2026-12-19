#!/bin/bash
set -euo pipefail

for komut in readlink mkdir cp chmod ln; do
    command -v "$komut" >/dev/null || { printf 'Gerekli komut yok: %s\n' "$komut" >&2; exit 1; }
done
kaynak=$(readlink -f -- "${BASH_SOURCE[0]}")
kaynak=${kaynak%/*}
hedef="$HOME/.local/share/disk-araci"
baglanti="$HOME/.local/bin/disk-araci"

for dosya in disk-araci uninstall.sh lib/disk.sh ui/cli.sh ui/tui.sh ui/gui.sh; do
    [[ -r "$kaynak/$dosya" ]] || { printf 'Kaynak dosya okunamıyor: %s\n' "$dosya" >&2; exit 1; }
done
if [[ -e "$hedef" || -L "$hedef" ]]; then
    printf 'Kurulum dizini zaten var: %s\nÖnce mevcut kurulumu kaldırın.\n' "$hedef" >&2
    exit 1
fi
if [[ -e "$baglanti" || -L "$baglanti" ]]; then
    printf 'Komut yolu zaten var, üzerine yazılmadı: %s\n' "$baglanti" >&2
    exit 1
fi
mkdir -p -- "$hedef/lib" "$hedef/ui" "$HOME/.local/bin"
cp -- "$kaynak/disk-araci" "$kaynak/uninstall.sh" "$hedef/"
cp -- "$kaynak/lib/disk.sh" "$hedef/lib/"
cp -- "$kaynak/ui/cli.sh" "$kaynak/ui/tui.sh" "$kaynak/ui/gui.sh" "$hedef/ui/"
chmod 755 -- "$hedef/disk-araci" "$hedef/uninstall.sh"
ln -s -- "$hedef/disk-araci" "$baglanti"
printf 'Kuruldu: %s\n' "$baglanti"
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *)
        # Kullanıcının ayar dosyasına ekleyeceği ifadeyi olduğu gibi yazdır.
        # shellcheck disable=SC2016
        printf 'Komutu her dizinden kullanmak için kabuk ayarınıza ekleyin:\nexport PATH="$HOME/.local/bin:$PATH"\n'
        ;;
esac
