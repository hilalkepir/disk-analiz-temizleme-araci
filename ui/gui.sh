#!/bin/bash
# ==================================================
# DİZİN SEÇİMİ
# ==================================================
gui_dizin_sec() {
    local mevcut_dizin=$1 yeni_dizin

    # Sondaki / işaretiyle seçiciyi mevcut klasörün içinde aç.
    yeni_dizin=$(zenity --file-selection --directory \
        --title='Analiz edilecek klasörü seç' \
        --filename="${mevcut_dizin%/}/") || return 1

    # Yalnızca okunabilen ve içine girilebilen dizinleri kabul et.
    if [[ ! -d "$yeni_dizin" || ! -r "$yeni_dizin" || ! -x "$yeni_dizin" ]]; then
        zenity --error --title='Dizin hatası' --text='Seçilen dizine erişilemiyor.'
        return 1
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
# YÜKLEME EKRANI
# ==================================================
gui_bekleyerek_calistir() {
    local mesaj=$1
    shift

    # FD 5 analiz çıktısını çağırana iletir. İşlem bitince boru kapanır
    # ve Zenity standart girişin sonuna ulaştığında pencereyi kapatır.
    {
        "$@" >&5
    } | zenity --progress --title='Disk Analizi' --text="$mesaj" \
        --pulsate --auto-close --no-cancel --width=400 > /dev/null

    # İlk komutun (analizin) çıkış kodunu döndür.
    return "${PIPESTATUS[0]}"
} 5>&1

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

    # Uzun taramalarda mevcut işlev ve argümanlarının başına yükleme işlevini ekle.
    case "$1" in
        en_buyukleri_listele|yinelenenleri_bul|temizlik_onizle)
            set -- gui_bekleyerek_calistir "$baslik hazırlanıyor..." "$@"
            ;;
    esac

    # Başlıktan sonra gelen işlevi tüm argümanlarıyla çalıştır.
    if ! "$@" > "$sonuc" 2>&1; then
        baslik+=' | Hata'
    fi

    zenity --text-info --title="$baslik" --filename="$sonuc" \
        --width=800 --height=500
)

# ==================================================
# KAPSAMLI RAPOR
# ==================================================
gui_kapsamli_rapor_goster() (
    local baslik='Kapsamlı rapor'
    local cikti rapor_dosyasi hata_dosyasi

    # Rapor kalıcıdır. Pencere kapanınca yalnızca geçici hata kaydını sil.
    hata_dosyasi=$(mktemp) || {
        zenity --error --text='Geçici hata dosyası oluşturulamadı.'
        return 1
    }
    trap 'rm -f -- "$hata_dosyasi"' EXIT

    # Dosya yolunu hata mesajlarından ayrı al.
    if ! cikti=$(gui_bekleyerek_calistir 'Kapsamlı rapor hazırlanıyor...' \
        kapsamli_rapor "$1" 2> "$hata_dosyasi"); then
        baslik+=' | Hata'
    fi

    # Bazı bölümler eksik olsa bile oluşturulmuş raporu göster.
    rapor_dosyasi=${cikti#'Rapor dosyası: '}
    if [[ "$rapor_dosyasi" != "$cikti" && -f "$rapor_dosyasi" && -r "$rapor_dosyasi" ]]; then
        zenity --text-info --title="$baslik" --filename="$rapor_dosyasi" \
            --width=900 --height=600
    else
        printf '\nRapor dosyası açılamadı.\n' >> "$hata_dosyasi"
        zenity --text-info --title='Kapsamlı rapor | Hata' --filename="$hata_dosyasi" \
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
    siklik=$(zenity --list --radiolist \
        --title="Rapor zamanlama — $dizin" \
        --text='Bu araca ait mevcut rapor görevi varsa yeni ayarlarla değiştirilecek.' \
        --column='Seçim' --column='Kod' --column='Raporlama sıklığı' \
        --hide-column=2 --print-column=2 \
        --width=550 --height=350 \
        --ok-label='Zamanla' --cancel-label='İptal' \
        FALSE gunluk 'Her gün saat 09.00' \
        TRUE haftalik 'Her pazar saat 09.00' \
        FALSE aylik 'Her ayın ilk günü saat 09.00') || return 1

    [[ -n "$siklik" ]] || return 1
    gui_sonuc_goster 'Rapor zamanlama' raporu_zamanla "$dizin" "$siklik"
}

# ==================================================
# RAPOR ZAMANLAMASINI KALDIRMA
# ==================================================
gui_zamanlama_kaldir() {
    # Kullanıcının tüm dizinleri için tek bir rapor görevi vardır.
    if zenity --question --title='Zamanlamayı kaldır' \
        --text='Bu araca ait otomatik raporlama görevi kaldırılsın mı?' \
        --ok-label='Kaldır' --cancel-label='İptal' \
        --default-cancel --width=400; then
        gui_sonuc_goster 'Zamanlamayı kaldır' zamanlamayi_kaldir
    fi
}

# ==================================================
# GRAFİK ARAYÜZ
# ==================================================
gui_calistir() (
    local dizin secim
    local yeni_dizin

    gerekli_komutlari_denetle zenity mktemp || return 1

    dizin=$(gui_dizin_sec "$PWD") || return 0

    # Sonuç penceresi kapandığında aynı dizinle menüye dön.
    while secim=$(zenity --list --title="Disk Analizi — $dizin" \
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
        temizle 'Onayla ve temizle'); do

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
