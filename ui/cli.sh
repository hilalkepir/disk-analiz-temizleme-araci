#!/usr/bin/env bash

yardim_goster() {
    cat <<'EOF'
Disk Analizi ve Temizleme Aracı

Kullanım:
  disk-araci [--cli] <komut> <dizin>
  disk-araci [--cli] zamanlama-kaldir
  disk-araci --tui | --gui | --help

Komutlar:
  rapor              Disk ve inode doluluğu
  en-buyuk           En büyük dosya ve dizinler
  yinelenenler       Aynı içerikli dosyaları ve tahmini alan kazancını göster
  onizle             Temizlik adaylarını göster (silmez)
  temizle            Onaylı temizlik
  zamanla            Cron ile rapor zamanlama
  zamanlama-kaldir   Rapor zamanlamasını kaldırma

Onaylı temizlik, zamanlama ve arayüzler taslaktır.
EOF
}

cli_calistir() {
    local komut=${1:-}
    local dizin=${2:-}

    case "$komut" in
        --help|--yardim|-h) yardim_goster; return ;;
        zamanlama-kaldir)
            if [[ $# -ne 1 ]]; then
                printf 'zamanlama-kaldir ek parametre almaz.\n' >&2
                return 2
            fi
            zamanlamayi_kaldir
            return
            ;;
        rapor|en-buyuk|yinelenenler|onizle|temizle|zamanla)
            if [[ $# -ne 2 || ! -d "$dizin" ]]; then
                printf 'Kullanım: disk-araci %s <geçerli-dizin>\n' "$komut" >&2
                return 2
            fi
            ;;
        *)
            printf 'Geçersiz veya eksik komut: %s\n' "$komut" >&2
            yardim_goster >&2
            return 2
            ;;
    esac

    case "$komut" in
        rapor) disk_raporu "$dizin" ;;
        en-buyuk) en_buyukleri_listele "$dizin" ;;
        yinelenenler) yinelenenleri_bul "$dizin" ;;
        onizle) temizlik_onizle "$dizin" ;;
        temizle) temizle "$dizin" ;;
        zamanla) raporu_zamanla "$dizin" ;;
    esac
}
