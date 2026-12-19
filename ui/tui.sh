#!/bin/bash

# whiptail pencerelerini ortak bir başlık ve terminal bağlantısıyla açar.
tui_pencere() {
    local baslik=$1 durum
    # İlk argüman başlık. shift sonrası "$@" yalnızca pencere seçeneklerini içerir.
    shift

    # Girdi, çıktı ve hata akışlarını /dev/tty'ye bağlı FD 3'e yönlendir.
    # Böylece işlem çıktısı dosyaya yazılırken bile pencere terminalde görünür.
    NEWT_COLORS="${NEWT_COLORS:-} root=,black" whiptail --title "$baslik" "$@" <&3 >&3 2>&3
    durum=$?
    case $durum in
        0) return 0 ;;
        # whiptail, Esc ve bazı hatalarda aynı 255 kodunu verir.
        1|255) return 1 ;;
        *)
            log_yaz HATA "TUI penceresi başarısız: $baslik | Kod: $durum"
            return 2
            ;;
    esac
}

# Analiz çıktısını FD 5 ile korurken gauge girdisini ayrı taşır.
# Toplam iş miktarı bilinmediğinden yüzde tahmini yapılmaz.
tui_bekleyerek_calistir() {
    local mesaj=$1
    shift
    {
        printf '0\n'
        "$@" >&5
        durum=$?
        printf '100\n'
        exit "$durum"
    } | NEWT_COLORS="${NEWT_COLORS:-} root=,black" \
        whiptail --title 'Disk Analizi' \
        --gauge "$mesaj\nİşlem sürüyor; yüzde ilerlemesi ölçülmüyor." 9 70 0 >&3 2>&3
    local -a durumlar=("${PIPESTATUS[@]}")
    if (( durumlar[1] != 0 )); then
        log_yaz HATA "TUI bekleme penceresi başarısız. Kod: ${durumlar[1]}"
        return 2
    fi
    return "${durumlar[0]}"
} 5>&1

# Bir disk işlevini çalıştırır ve çıktısını kaydırılabilir pencerede gösterir.
tui_sonuc_goster() {
    local baslik=$1 islem_durumu pencere_durumu
    local sonuc_dosyasi="$tui_gecici_dizin/sonuc"
    shift

    case "$1" in
        disk_raporu|en_buyukleri_listele|yinelenenleri_bul|temizlik_onizle)
            set -- tui_bekleyerek_calistir "$baslik hazırlanıyor..." "$@"
            ;;
    esac

    # "$@" işlev adını ve argümanlarını sırayla taşır.
    # > normal çıktıyı dosyaya yazar, 2>&1 hata çıktısını da aynı dosyaya yönlendirir.
    "$@" > "$sonuc_dosyasi" 2>&1
    islem_durumu=$?
    if (( islem_durumu != 0 )); then
        baslik+=" | Hata"
    fi
    tui_pencere "$baslik" --scrolltext --textbox "$sonuc_dosyasi" 20 76
    pencere_durumu=$?
    (( pencere_durumu == 2 )) && return 2
    return "$islem_durumu"
}

# kapsamli_rapor dosya yolunu normal çıktıya, hata ayrıntılarını hata çıktısına yazar.
tui_kapsamli_rapor_goster() {
    local baslik='Kapsamlı rapor'
    local hata_dosyasi="$tui_gecici_dizin/sonuc"
    local cikti rapor_dosyasi islem_durumu pencere_durumu

    cikti=$(tui_bekleyerek_calistir 'Kapsamlı rapor hazırlanıyor...' \
        kapsamli_rapor "$1" 2> "$hata_dosyasi")
    islem_durumu=$?
    if (( islem_durumu != 0 )); then
        baslik+=' | Hata'
    fi

    # Yazılmış bir rapor varsa eksik bölümleri olsa bile içeriğini aç.
    rapor_dosyasi=${cikti#'Rapor dosyası: '}
    if [[ $rapor_dosyasi != "$cikti" && -f $rapor_dosyasi && -r $rapor_dosyasi ]]; then
        tui_pencere "$baslik" --scrolltext --textbox "$rapor_dosyasi" 20 76
        pencere_durumu=$?
        (( pencere_durumu == 2 )) && return 2
        return "$islem_durumu"
    else
        printf '\nRapor dosyası açılamadı.\n' >> "$hata_dosyasi" || return 1
        tui_pencere 'Kapsamlı rapor | Hata' --scrolltext --textbox "$hata_dosyasi" 20 76
        pencere_durumu=$?
        (( pencere_durumu == 2 )) && return 2
        return 1
    fi
}

# lib/disk.sh içindeki temizle işlevi aday listesini $1 olarak gönderir.
# Dönüş kodları 0 onay, 1 iptal ve 2 teknik hata anlamına gelir.
tui_temizlik_onayi() {
    local aday_dosyasi="$tui_gecici_dizin/adaylar"

    # Adayları göster, ardından ayrı bir onay iste. --defaultno ile İptal seçili açılır.
    printf '%s\n' "$1" > "$aday_dosyasi" || return 2
    tui_pencere 'Temizlik adayları' --scrolltext --textbox "$aday_dosyasi" 20 76 || return $?
    tui_pencere 'Temizliği onayla' --defaultno --yes-button 'Kalıcı olarak sil' \
        --no-button 'İptal' --yesno 'Listelenen adaylar kalıcı olarak silinsin mi?' 9 64
}

# disk-araci --tui seçildiğinde bu işlev çağrılır.
# Parantezler ayrı bir kabuk açar. FD 3 ve EXIT tuzağı bu oturumla sınırlı kalır.
tui_calistir() (
    # İlk hedef, komutun çalıştırıldığı dizin olan $PWD.
    local dizin=$PWD secim yeni_dizin siklik tui_gecici_dizin durum

    gerekli_komutlari_denetle whiptail mktemp rm rmdir || return 2
    # FD 3, terminali okumak ve terminale yazmak için kullanılır.
    if ! { exec 3<> /dev/tty; } 2>/dev/null; then
        printf 'TUI için etkileşimli bir terminal gerekli.\n' >&2
        return 2
    fi

    # mktemp -d her oturum için ayrı bir geçici dizin oluşturur.
    tui_gecici_dizin=$(mktemp -d) || return 2
    # Disk işlevleri başka dizine geçse de geçici dosyalara mutlak yoldan ulaşılır.
    if [[ $tui_gecici_dizin != /* ]]; then
        tui_gecici_dizin="$PWD/$tui_gecici_dizin"
    fi
    # Alt kabuk kapanırken oturumun geçici dosyalarını ve dizinini kaldır.
    trap 'rm -f -- "$tui_gecici_dizin/sonuc" "$tui_gecici_dizin/adaylar"; rmdir -- "$tui_gecici_dizin"' EXIT

    # --output-fd 4 ve 4>&1 ile yalnızca seçimin değeri $(...) içine alınır.
    # Menüde her seçenek bir işlem kodu ve görünen etiketten oluşur.
    # İptal normal çıkış, beklenmeyen pencere hatası teknik hata olarak döner.
    while true; do
        secim=$(tui_pencere 'Disk Analizi ve Temizleme Aracı' \
        --output-fd 4 --cancel-button 'Çıkış' \
        --menu "Hedef: $(path "$dizin")" 20 76 9 \
        dizin 'Dizin değiştir' \
        rapor 'Disk ve inode kullanımı' \
        en-buyuk 'En büyük dosya ve dizinler' \
        yinelenenler 'Yinelenen dosyalar' \
        onizle "Temizlik adaylarını göster (en az $TEMIZLIK_GUN gün)" \
        temizle 'Onayla ve temizle' \
        kapsamli-rapor 'Kapsamlı rapor oluştur' \
        zamanla 'Rapor zamanla' \
        zamanlama-kaldir 'Rapor zamanlamasını kaldır' 4>&1)
        durum=$?
        case $durum in
            0) ;;
            1) return 0 ;;
            *) return 2 ;;
        esac
        # Seçilen işlem koduna göre lib/disk.sh içindeki ilgili işlevi çağır.
        case "$secim" in
            dizin)
                # İptalde continue ile menüye dön. -d dizini, -x dizine giriş iznini denetler.
                yeni_dizin=$(tui_pencere 'Dizin değiştir' --output-fd 4 \
                    --inputbox "Dizin yolunu girin. Göreli yollar $(path "$PWD") konumundan başlar." \
                    10 76 "$dizin" 4>&1)
                durum=$?
                case $durum in
                    0) ;;
                    1) continue ;;
                    *) return 2 ;;
                esac
                if [[ ! -d $yeni_dizin || ! -x $yeni_dizin ]]; then
                    tui_pencere 'Geçersiz dizin' --msgbox \
                        "Dizine erişilemedi: $(path "$yeni_dizin")" 9 64
                    continue
                fi
                dizin=$yeni_dizin
                ;;
            rapor) tui_sonuc_goster 'Disk ve inode kullanımı' disk_raporu "$dizin" ;;
            en-buyuk) tui_sonuc_goster 'En büyük dosya ve dizinler' en_buyukleri_listele "$dizin" ;;
            yinelenenler) tui_sonuc_goster 'Yinelenen dosyalar' yinelenenleri_bul "$dizin" ;;
            onizle) tui_sonuc_goster 'Temizlik önizlemesi' temizlik_onizle "$dizin" ;;
            # temizle, taradığı adayları silmeden önce tui_temizlik_onayi işlevine verir.
            temizle) tui_sonuc_goster 'Temizlik sonucu' temizle "$dizin" tui_temizlik_onayi ;;
            kapsamli-rapor) tui_kapsamli_rapor_goster "$dizin" ;;
            zamanla)
                # Seçilen sıklık kodu hedef dizinle birlikte raporu_zamanla işlevine gider.
                siklik=$(tui_pencere 'Rapor zamanla' --output-fd 4 --default-item haftalik \
                    --menu 'Rapor sıklığını seçin.' 12 64 3 \
                    gunluk 'Her gün 09.00' \
                    haftalik 'Her pazar 09.00' \
                    aylik 'Her ayın ilk günü 09.00' 4>&1)
                durum=$?
                case $durum in
                    0) ;;
                    1) continue ;;
                    *) return 2 ;;
                esac
                tui_sonuc_goster 'Rapor zamanlama' raporu_zamanla "$dizin" "$siklik"
                ;;
            zamanlama-kaldir)
                tui_pencere 'Zamanlamayı kaldır' --defaultno \
                    --yesno 'Zamanlanmış disk raporu kaldırılsın mı?' 9 64
                durum=$?
                if (( durum == 0 )); then
                    tui_sonuc_goster 'Zamanlamayı kaldır' zamanlamayi_kaldir
                elif (( durum == 2 )); then
                    return 2
                fi
                ;;
        esac
    done

    return 0
)
