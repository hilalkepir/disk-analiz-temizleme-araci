#!/bin/bash
# ==================================================
# TEMİZLİK ONAYI
# ==================================================
gui_temizlik_onayi() (
    local liste=$1
    local dosya
    local durum

    dosya=$(mktemp) || return 2
    trap 'rm -f -- "$dosya"' EXIT

    printf '%s\n' "$liste" > "$dosya" || return 2

    zenity --text-info \
        --title='Temizlik Onayı' \
        --filename="$dosya" \
        --width=800 --height=500 \
        --checkbox="Listelenen dosya ve dizinlerin kalıcı olarak silinmesini onaylıyorum." \
        --ok-label="Sil" \
        --cancel-label="İptal"

    durum=$?

    case $durum in
        0) return 0 ;; # Onaylandı
        1) return 1 ;; # İptal edildi
        *) return 2 ;; # Hata
    esac
)


# ==================================================
# İŞLEM SONUÇLARI
# ==================================================
gui_sonuc_goster() (
    local baslik=$1 sonuc
    shift

    # Her işlem kendi geçici dosyasını sonuç penceresi kapanınca siler.
    sonuc=$(mktemp) || {
        zenity --error --text='Geçici sonuç dosyası oluşturulamadı.'
        return 1
    }
    trap 'rm -f -- "$sonuc"' EXIT

    # Başlıktan sonra gelen işlevi tüm argümanlarıyla çalıştır.
    if ! "$@" > "$sonuc" 2>&1; then
        baslik+=' | Hata'
    fi

    zenity --text-info --title="$baslik" --filename="$sonuc" \
        --width=800 --height=500
)

# ==================================================
# GRAFİK ARAYÜZ
# ==================================================
gui_calistir() (
    local dizin secim

    gerekli_komutlari_denetle zenity mktemp || return 1

    dizin=$(zenity --file-selection --directory \
        --title='Analiz edilecek klasörü seç') || return 0

    # Sonuç penceresi kapandığında aynı dizinle menüye dön.
    while secim=$(zenity --list --title="Disk Analizi — $dizin" \
        --column='Kod' --column='İşlem' \
        --hide-column=1 --print-column=1 \
        --width=500 --height=350 --cancel-label='Çıkış' \
        rapor 'Disk ve inode kullanımı' \
        en-buyuk 'En büyük dosya ve dizinler' \
        yinelenenler 'Yinelenen dosyalar' \
        onizle 'Temizlik önizlemesi' \
        temizle 'Onayla ve temizle'); do

        case "$secim" in
            rapor) gui_sonuc_goster 'Disk ve inode kullanımı' disk_raporu "$dizin" ;;
            en-buyuk) gui_sonuc_goster 'En büyük dosya ve dizinler' en_buyukleri_listele "$dizin" ;;
            yinelenenler) gui_sonuc_goster 'Yinelenen dosyalar' yinelenenleri_bul "$dizin" ;;
            onizle) gui_sonuc_goster 'Temizlik önizlemesi' temizlik_onizle "$dizin" ;;
            temizle) gui_sonuc_goster 'Temizlik sonucu' temizle "$dizin" gui_temizlik_onayi ;;
        esac
    done

    return 0
)
