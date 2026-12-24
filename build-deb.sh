#!/bin/bash
set -euo pipefail

hata() {
    printf 'Hata: %s\n' "$1" >&2
    exit 1
}

for komut in dpkg-deb readlink mktemp mkdir install chmod rm sed grep; do
    command -v "$komut" >/dev/null 2>&1 || hata "Gerekli komut bulunamadı: $komut"
done

betik=$(readlink -f -- "${BASH_SOURCE[0]}")
proje_dizini=${betik%/*}
cikti_dizini="$proje_dizini/dist"
kaynaklar=(disk-araci lib/disk.sh ui/cli.sh ui/tui.sh ui/gui.sh
    packaging/control packaging/disk-araci)

for dosya in "${kaynaklar[@]}" README.md LICENSE; do
    [[ -f "$proje_dizini/$dosya" && -r "$proje_dizini/$dosya" ]] ||
        hata "Kaynak dosya okunamıyor: $dosya"
done

for dosya in "${kaynaklar[@]}"; do
    # grep'in okuma hatasını da başarı gibi kabul etme.
    if grep -q $'\r' -- "$proje_dizini/$dosya"; then
        hata "CRLF satır sonu bulundu: $dosya"
    else
        durum=$?
        (( durum == 1 )) || hata "Satır sonları kontrol edilemedi: $dosya"
    fi
    if [[ $dosya != packaging/control ]]; then
        bash -n "$proje_dizini/$dosya" || hata "Bash sözdizimi hatası: $dosya"
    fi
done

surum=$(sed -n 's/^Version:[[:space:]]*//p' "$proje_dizini/packaging/control")
[[ $surum =~ ^[0-9][A-Za-z0-9.+:~-]*$ ]] || hata 'Geçersiz veya eksik paket sürümü'

mkdir -p -- "$cikti_dizini"
paket_koku=$(mktemp -d /tmp/disk-araci-deb-XXXXXX)
temizle() {
    if [[ -d "$paket_koku" && ! -L "$paket_koku" &&
          $paket_koku == /tmp/disk-araci-deb-* ]]; then
        rm -rf -- "$paket_koku"
    fi
}
trap temizle EXIT

install -d -m 755 -- "$paket_koku/DEBIAN" "$paket_koku/usr/bin" \
    "$paket_koku/usr/lib/disk-araci/lib" "$paket_koku/usr/lib/disk-araci/ui" \
    "$paket_koku/usr/share/doc/disk-araci"
install -m 644 -- "$proje_dizini/packaging/control" "$paket_koku/DEBIAN/control"
install -m 755 -- "$proje_dizini/packaging/disk-araci" "$paket_koku/usr/bin/disk-araci"
install -m 644 -- "$proje_dizini/disk-araci" "$paket_koku/usr/lib/disk-araci/disk-araci"
install -m 644 -- "$proje_dizini/lib/disk.sh" "$paket_koku/usr/lib/disk-araci/lib/disk.sh"
for dosya in cli.sh tui.sh gui.sh; do
    install -m 644 -- "$proje_dizini/ui/$dosya" "$paket_koku/usr/lib/disk-araci/ui/$dosya"
done
install -m 644 -- "$proje_dizini/README.md" "$paket_koku/usr/share/doc/disk-araci/README.md"
install -m 644 -- "$proje_dizini/LICENSE" "$paket_koku/usr/share/doc/disk-araci/copyright"
chmod 755 -- "$paket_koku" "$paket_koku/usr" "$paket_koku/usr/lib" \
    "$paket_koku/usr/lib/disk-araci" "$paket_koku/usr/share" "$paket_koku/usr/share/doc"

paket_dosyasi="$cikti_dizini/disk-araci_${surum}_all.deb"
dpkg-deb --root-owner-group --build "$paket_koku" "$paket_dosyasi"
printf 'Paket oluşturuldu: %s\n' "$paket_dosyasi"
