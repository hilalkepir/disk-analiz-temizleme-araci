#!/usr/bin/env bash

taslak_islev() {
    printf 'Henüz uygulanmadı: %s\n' "$1" >&2
    return 1
}

disk_raporu() {
    if ! command -v df >/dev/null 2>&1; then
        printf 'Gerekli komut bulunamadı: df\n' >&2
        return 1
    fi

    printf 'Hedef dizin: %s\n\n' "$1"

    printf 'Disk alanı\n'
    if ! df -h -- "$1"; then
        printf 'Disk alanı bilgisi alınamadı.\n' >&2
        return 1
    fi

    printf '\nInode kullanımı\n'
    if ! df -i -- "$1"; then
        printf 'Inode bilgisi alınamadı.\n' >&2
        return 1
    fi
}

en_buyukleri_listele() {
    
    taslak_islev 'en büyük dosya ve dizinler'
}

yinelenenleri_bul() {
    
    taslak_islev 'yinelenen dosyalar'
}

temizlik_onizle() {
    
    taslak_islev 'temizlik önizlemesi'
}

temizle() {
    
    taslak_islev 'onaylı temizlik'
}

raporu_zamanla() {
    
    taslak_islev 'rapor zamanlama'
}

zamanlamayi_kaldir() {
    
    taslak_islev 'rapor zamanlamasını kaldırma'
}
