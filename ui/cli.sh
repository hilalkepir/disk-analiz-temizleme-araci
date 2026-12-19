#!/usr/bin/env bash

# ==================================================
# YARDIM EKRANI
# ==================================================
yardim_goster() {
    cat <<'EOF'
Disk Analizi ve Temizleme Aracı

Kullanım:
  disk-araci [--cli] <komut> <dizin>
  disk-araci [--cli] zamanla [gunluk|haftalik|aylik] <dizin>
  disk-araci [--cli] zamanlama-kaldir
  disk-araci --tui | --gui | --help

Komutlar:
  rapor              Disk ve inode doluluğu
  en-buyuk           En büyük dosya ve dizinler
  yinelenenler       Aynı içerikli dosyaları göster
  onizle             Temizlik adaylarını göster (silmez)
  temizle            Adayları göster, onay alıp sil
  kapsamli-rapor     Kapsamlı disk analiz raporu oluştur
  zamanla            Cron ile otomatik rapor oluşturmayı zamanla
  zamanlama-kaldir   Rapor zamanlamasını kaldır

Ortam değişkeni:
  TEMIZLIK_GUN   Önizleme ve temizlik için en az kaç tam gün geçmiş olmalı?
                 Başında sıfır olmayan pozitif tam sayı. Boşsa veya ayarlanmamışsa 30.
  Örnek: TEMIZLIK_GUN=7 disk-araci onizle .

Zamanlama:
  gunluk       Her gün saat 09.00
  haftalik     Her pazar saat 09.00 (varsayılan)
  aylik        Her ayın ilk günü saat 09.00

Kayıt konumları (kullanıcının ev dizininde):
  Log:    ~/.local/state/disk-araci/disk-araci.log
  Rapor:  ~/.local/state/disk-araci/raporlar/

EOF
}

# ==================================================
# TERMİNAL ONAYI
# ==================================================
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

# ==================================================
# PARAMETRE KONTROLÜ VE KOMUT YÖNLENDİRME
# ==================================================
cli_calistir() {
    local komut=${1:-}
    local dizin=${2:-}
    local siklik="haftalik"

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
        zamanla)
            if [[ $# -eq 3 ]]; then
                siklik=$2
                dizin=$3
            elif [[ $# -ne 2 ]]; then
                echo "Kullanım: disk-araci zamanla [gunluk|haftalik|aylik] <dizin>" >&2
                log_yaz "HATA" "Zamanlama için hatalı parametre sayısı."
                return 2
            fi

            if [[ ! -d "$dizin" ]]; then
                echo "Geçersiz dizin: $dizin" >&2
                log_yaz "HATA" "Geçersiz zamanlama dizini: $(path "$dizin")"
                return 2
            fi
            ;;
        rapor|en-buyuk|yinelenenler|onizle|temizle|kapsamli-rapor)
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
        kapsamli-rapor) kapsamli_rapor "$dizin" ;;
        zamanla) raporu_zamanla "$dizin" "$siklik" ;;
    esac
}
