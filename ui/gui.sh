#!/bin/bash
# GUI içinde 0 başarı, 1 iptal, 2 teknik hata anlamına gelir.
gui_hata() {
    log_yaz HATA "GUI: $1" || printf 'GUI hatası log dosyasına yazılamadı.\n' >&2
    printf 'GUI: %s\n' "$1" >&2
}

gui_zenity() (
    local baglam=$1 hata_dosyasi durum hata
    shift
    hata_dosyasi=$(mktemp) || {
        gui_hata "$baglam: Geçici hata dosyası oluşturulamadı."
        return 2
    }
    trap 'rm -f -- "$hata_dosyasi"' EXIT
    zenity "$@" 2>"$hata_dosyasi"
    durum=$?
    case $durum in
        0) return 0 ;;
        1) [[ -s "$hata_dosyasi" ]] || return 1 ;;
    esac
    hata=$(<"$hata_dosyasi")
    gui_hata "$baglam | Kod: $durum | $hata"
    return 2
)

# ==================================================
# DİZİN SEÇİMİ
# ==================================================
gui_dizin_sec() {
    local mevcut_dizin=$1 yeni_dizin

    # Sondaki / işaretiyle seçiciyi mevcut klasörün içinde aç.
    yeni_dizin=$(gui_zenity 'Dizin seçimi' --file-selection --directory \
        --title='Analiz edilecek klasörü seç' \
        --filename="${mevcut_dizin%/}/") || return $?

    # Yalnızca okunabilen ve içine girilebilen dizinleri kabul et.
    if [[ ! -d "$yeni_dizin" || ! -r "$yeni_dizin" || ! -x "$yeni_dizin" ]]; then
        gui_hata "Seçilen dizine erişilemiyor: $yeni_dizin"
        gui_zenity 'Dizin hatası' --error --title='Dizin hatası' --text='Seçilen dizine erişilemiyor.'
        return 2
    fi

    printf '%s\n' "$yeni_dizin"
}

# ==================================================
# TEMİZLİK ONAYI
# ==================================================
gui_temizlik_onayi() (
    local liste=$1
    local dosya
    local durum

    dosya=$(mktemp) || { gui_hata 'Onay dosyası oluşturulamadı.'; return 2; }
    trap 'rm -f -- "$dosya"' EXIT

    printf '%s\n' "$liste" > "$dosya" || { gui_hata 'Onay dosyası yazılamadı.'; return 2; }

    gui_zenity 'Temizlik onayı' --text-info \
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
# YÜKLEME EKRANI
# ==================================================
gui_bekleyerek_calistir() {
    local mesaj=$1
    shift

    # FD 5 analiz çıktısını çağırana iletir. İşlem bitince boru kapanır
    # ve Zenity standart girişin sonuna ulaştığında pencereyi kapatır.
    {
        "$@" >&5
    } | gui_zenity 'Yükleme ekranı' --progress --title='Disk Analizi' --text="$mesaj" \
        --pulsate --auto-close --no-cancel --width=400 > /dev/null

    local -a durumlar=("${PIPESTATUS[@]}")
    if (( durumlar[1] != 0 )); then
        gui_hata "Yükleme ekranı başarısız. Analiz kodu: ${durumlar[0]}"
        return 2
    fi
    return "${durumlar[0]}"
} 5>&1

# ==================================================
# İŞLEM SONUÇLARI
# ==================================================
gui_sonuc_goster() (
    local baslik=$1 sonuc islem_durumu pencere_durumu
    shift

    # Her işlem kendi geçici dosyasını sonuç penceresi kapanınca siler.
    sonuc=$(mktemp) || {
        gui_hata 'Geçici sonuç dosyası oluşturulamadı.'
        return 2
    }
    trap 'rm -f -- "$sonuc"' EXIT

    # Uzun taramalarda mevcut işlev ve argümanlarının başına yükleme işlevini ekle.
    case "$1" in
        en_buyukleri_listele|yinelenenleri_bul|temizlik_onizle)
            set -- gui_bekleyerek_calistir "$baslik hazırlanıyor..." "$@"
            ;;
    esac

    # Başlıktan sonra gelen işlevi tüm argümanlarıyla çalıştır.
    "$@" > "$sonuc" 2>&1
    islem_durumu=$?
    if (( islem_durumu != 0 )); then
        baslik+=' | Hata'
        gui_hata "İşlem başarısız: $1 | Kod: $islem_durumu"
    fi

    gui_zenity 'Sonuç gösterimi' --text-info --title="$baslik" --filename="$sonuc" \
        --width=800 --height=500
    pencere_durumu=$?
    (( pencere_durumu == 2 )) && return 2
    return "$islem_durumu"
)

# ==================================================
# KAPSAMLI RAPOR
# ==================================================
gui_kapsamli_rapor_goster() (
    local baslik='Kapsamlı rapor'
    local cikti rapor_dosyasi hata_dosyasi islem_durumu pencere_durumu

    # Rapor kalıcıdır. Pencere kapanınca yalnızca geçici hata kaydını sil.
    hata_dosyasi=$(mktemp) || {
        gui_hata 'Geçici hata dosyası oluşturulamadı.'
        return 2
    }
    trap 'rm -f -- "$hata_dosyasi"' EXIT

    # Dosya yolunu hata mesajlarından ayrı al.
    cikti=$(gui_bekleyerek_calistir 'Kapsamlı rapor hazırlanıyor...' \
        kapsamli_rapor "$1" 2> "$hata_dosyasi")
    islem_durumu=$?
    if (( islem_durumu != 0 )); then
        baslik+=' | Hata'
        gui_hata "Kapsamlı rapor başarısız. Kod: $islem_durumu"
    fi

    # Bazı bölümler eksik olsa bile oluşturulmuş raporu göster.
    rapor_dosyasi=${cikti#'Rapor dosyası: '}
    if [[ "$rapor_dosyasi" != "$cikti" && -f "$rapor_dosyasi" && -r "$rapor_dosyasi" ]]; then
        gui_zenity 'Kapsamlı rapor gösterimi' --text-info --title="$baslik" --filename="$rapor_dosyasi" \
            --width=900 --height=600
        pencere_durumu=$?
        (( pencere_durumu == 2 )) && return 2
        return "$islem_durumu"
    else
        printf '\nRapor dosyası açılamadı.\n' >> "$hata_dosyasi"
        gui_hata 'Rapor dosyası açılamadı.'
        gui_zenity 'Rapor hatası' --text-info --title='Kapsamlı rapor | Hata' --filename="$hata_dosyasi" \
            --width=600 --height=400
        return 1
    fi
)

# ==================================================
# RAPOR ZAMANLAMA
# ==================================================
gui_rapor_zamanla() {
    local dizin=$1 siklik

    # Gizli ikinci sütun, raporu_zamanla işlevinin beklediği sıklık kodunu verir.
    siklik=$(gui_zenity 'Rapor zamanlama' --list --radiolist \
        --title="Rapor zamanlama — $dizin" \
        --text='Bu araca ait mevcut rapor görevi varsa yeni ayarlarla değiştirilecek.' \
        --column='Seçim' --column='Kod' --column='Raporlama sıklığı' \
        --hide-column=2 --print-column=2 \
        --width=550 --height=350 \
        --ok-label='Zamanla' --cancel-label='İptal' \
        FALSE gunluk 'Her gün saat 09.00' \
        TRUE haftalik 'Her pazar saat 09.00' \
        FALSE aylik 'Her ayın ilk günü saat 09.00') || return $?

    [[ -n "$siklik" ]] || return 1
    gui_sonuc_goster 'Rapor zamanlama' raporu_zamanla "$dizin" "$siklik"
}

# ==================================================
# RAPOR ZAMANLAMASINI KALDIRMA
# ==================================================
gui_zamanlama_kaldir() {
    # Kullanıcının tüm dizinleri için tek bir rapor görevi vardır.
    local durum
    gui_zenity 'Zamanlamayı kaldırma onayı' --question --title='Zamanlamayı kaldır' \
        --text='Bu araca ait otomatik raporlama görevi kaldırılsın mı?' \
        --ok-label='Kaldır' --cancel-label='İptal' \
        --default-cancel --width=400
    durum=$?
    if (( durum == 0 )); then
        gui_sonuc_goster 'Zamanlamayı kaldır' zamanlamayi_kaldir
    else
        return "$durum"
    fi
}

# ==================================================
# GRAFİK ARAYÜZ
# ==================================================
gui_calistir() (
    local dizin secim
    local yeni_dizin durum

    gerekli_komutlari_denetle zenity mktemp rm || return 2
    if [[ -z ${DISPLAY:-} && -z ${WAYLAND_DISPLAY:-} ]]; then
        gui_hata 'Grafik ortam bulunamadı. GUI için grafik oturumunda çalıştırın.'
        return 2
    fi

    dizin=$(gui_dizin_sec "$PWD")
    durum=$?
    case $durum in
        0) ;;
        1) return 0 ;;
        *) return 2 ;;
    esac

    # Sonuç penceresi kapandığında aynı dizinle menüye dön.
    while true; do
        secim=$(gui_zenity 'Ana menü' --list --title="Disk Analizi — $dizin" \
        --column='Kod' --column='İşlem' \
        --hide-column=1 --print-column=1 \
        --width=500 --height=350 --cancel-label='Çıkış' \
        dizin 'Dizin değiştir' \
        rapor 'Disk ve inode kullanımı' \
        en-buyuk 'En büyük dosya ve dizinler' \
        yinelenenler 'Yinelenen dosyalar' \
        kapsamli-rapor 'Kapsamlı rapor oluştur' \
        zamanla 'Rapor zamanla' \
        zamanlama-kaldir 'Rapor zamanlamasını kaldır' \
        onizle 'Temizlik önizlemesi' \
        temizle 'Onayla ve temizle')
        durum=$?
        case $durum in
            0) ;;
            1) return 0 ;;
            *) return 2 ;;
        esac

        case "$secim" in
            dizin)
                # İptal veya hata durumunda önceki hedefi koru.
                yeni_dizin=$(gui_dizin_sec "$dizin") || continue
                dizin=$yeni_dizin
                ;;
            rapor) gui_sonuc_goster 'Disk ve inode kullanımı' disk_raporu "$dizin" ;;
            en-buyuk) gui_sonuc_goster 'En büyük dosya ve dizinler' en_buyukleri_listele "$dizin" ;;
            yinelenenler) gui_sonuc_goster 'Yinelenen dosyalar' yinelenenleri_bul "$dizin" ;;
            kapsamli-rapor) gui_kapsamli_rapor_goster "$dizin" ;;
            zamanla) gui_rapor_zamanla "$dizin" ;;
            zamanlama-kaldir) gui_zamanlama_kaldir ;;
            onizle) gui_sonuc_goster 'Temizlik önizlemesi' temizlik_onizle "$dizin" ;;
            temizle) gui_sonuc_goster 'Temizlik sonucu' temizle "$dizin" gui_temizlik_onayi ;;
        esac
    done

    return 0
)
