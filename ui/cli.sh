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
  temizle            Adayları göster, onay alıp sil
  zamanla            Cron ile rapor zamanlama
  zamanlama-kaldir   Rapor zamanlamasını kaldırma

Ortam değişkeni:
  TEMIZLIK_GUN   Önizleme ve temizlik için en az kaç tam gün geçmiş olmalı?
                 Başında sıfır olmayan pozitif tam sayı. Boşsa veya ayarlanmamışsa 30.
  Örnek: TEMIZLIK_GUN=7 disk-araci onizle .

Zamanlama ve arayüzler taslaktır.
EOF
}

# temizle için terminal onayı. $1: önizleme metni.
# Dönüş: 0 evet, 1 hayır, 2 soru sorulamadı (terminal yok).
terminal_onayi() {
    local cevap
    if [[ ! -t 0 ]]; then
        printf 'Onay için etkileşimli bir terminal gerekli. Hiçbir şey silinmedi.\n' >&2
        return 2
    fi
    printf '%s\n\n' "$1"
    # Yanlışlıkla onayı önlemek için kelimenin tam yazılması şart (EVET de olur).
    read -r -p "Listelenenler kalıcı olarak silinecek. Onaylamak için 'evet' yazın: " cevap || return 1
    [[ ${cevap,,} == evet ]]
}

cli_calistir() {
    local komut=${1:-}
    local dizin=${2:-}

    case "$komut" in
        --help|--yardim|-h) yardim_goster; return ;;
        zamanlama-kaldir)
            if [[ $# -ne 1 ]]; then
                printf 'zamanlama-kaldir ek parametre almaz.\n' >&2
                log_yaz "HATA" "zamanlama-kaldir komutuna fazla parametre verildi."
                return 2
            fi
            zamanlamayi_kaldir
            return
            ;;
        rapor|en-buyuk|yinelenenler|onizle|temizle|zamanla)
            if [[ $# -ne 2 ]]; then
                printf 'Kullanım: disk-araci %s <geçerli-dizin>\n' "$komut" >&2
                log_yaz "HATA" "Hatalı parametre sayısı. Komut: $komut"
                return 2
            fi
            if [[ ! -d "$dizin" ]]; then
                echo "Geçersiz dizin: $dizin" >&2
                log_yaz "HATA" "Geçersiz dizin: $(path "$dizin") | Komut: $komut"
                return 2
            fi
            ;;
        *)
            printf 'Geçersiz veya eksik komut: %s\n' "$komut" >&2
            log_yaz "HATA" "Geçersiz veya eksik komut: $(path "$komut")"
            yardim_goster >&2
            return 2
            ;;
    esac

    case "$komut" in
        rapor) disk_raporu "$dizin" ;;
        en-buyuk) en_buyukleri_listele "$dizin" ;;
        yinelenenler) yinelenenleri_bul "$dizin" ;;
        onizle) temizlik_onizle "$dizin" ;;
        temizle) temizle "$dizin" terminal_onayi ;;
        zamanla) raporu_zamanla "$dizin" ;;
    esac
}
