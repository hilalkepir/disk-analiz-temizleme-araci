#!/usr/bin/env bash

taslak_islev() {
    printf 'Henüz uygulanmadı: %s\n' "$1" >&2
    return 1
}

disk_raporu() {
    
    taslak_islev 'disk ve inode raporu'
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
