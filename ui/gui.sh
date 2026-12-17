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
# GRAFİK ARAYÜZ
# ==================================================
gui_calistir() (
    local dizin secim islev sonuc baslik='İşlem sonucu'

    gerekli_komutlari_denetle zenity mktemp || return 1
    
    dizin=$(zenity --file-selection --directory \
        --title='Analiz edilecek klasörü seç') || return 0

    secim=$(zenity --list --title='Disk Analizi' \
        --column='Kod' --column='İşlem' \
        --hide-column=1 --print-column=1 \
        --width=500 --height=350 \
        rapor 'Disk ve inode kullanımı' \
        en-buyuk 'En büyük dosya ve dizinler' \
        yinelenenler 'Yinelenen dosyalar' \
        onizle 'Temizlik önizlemesi' \
        temizle 'Onayla ve temizle') || return 0

    case "$secim" in
        rapor)        islev=disk_raporu ;;
        en-buyuk)     islev=en_buyukleri_listele ;;
        yinelenenler) islev=yinelenenleri_bul ;;
        onizle)       islev=temizlik_onizle ;;
        temizle)      islev=temizle ;;
        *) return 0 ;;
    esac

    sonuc=$(mktemp) || return 1
    trap 'rm -f -- "$sonuc"' EXIT

    if [[ $secim == temizle ]]; then
        if ! temizle "$dizin" gui_temizlik_onayi > "$sonuc" 2>&1; then
            baslik='İşlem hatası'
        fi
    else
        if ! "$islev" "$dizin" > "$sonuc" 2>&1; then
            baslik='İşlem hatası'
        fi
    fi

    zenity --text-info --title="$baslik" --filename="$sonuc" \
        --width=800 --height=500
)