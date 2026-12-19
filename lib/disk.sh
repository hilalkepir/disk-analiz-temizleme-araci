#!/bin/bash

# ==================================================
# TARAMA FİLTRELERİ
# ==================================================
tarama_filtresi=()
du_filtresi=()

# ==================================================
# ORTAK YARDIMCI FONKSİYONLAR
# ==================================================

# Verilen komutların hepsi sistemde var mı? İlk eksik komutta hata verir.
gerekli_komutlari_denetle() {
    local komut
    # İşlem günlüğünün zaman damgası için date de gereklidir.
    for komut in date "$@"; do
        if ! command -v "$komut" >/dev/null 2>&1; then # Normal çıktıyı ve hata çıktısını sustur.
            printf 'Gerekli komut bulunamadı: %s\n' "$komut" >&2
            # date yoksa log_yaz da çalışamaz; terminal mesajı yeterlidir.
            if command -v date >/dev/null 2>&1; then
                log_yaz "HATA" "Gerekli komut bulunamadı: $komut"
            fi
            return 1
        fi
    done
}

# Hedef dizine gir. Çağıran fonksiyon alt kabukta ( ... ) çalışmalı,
# böylece dizin değişikliği programın geri kalanını etkilemez.
hedef_dizine_gir() {
    if [[ ! -d "$1" || ! -r "$1" || ! -x "$1" ]]; then
        printf 'Hedef dizin okunamıyor veya dizine erişilemiyor: %s\n' "$1" >&2
        log_yaz "HATA" "Hedef dizin okunamıyor veya dizine erişilemiyor: $(path "$1")"
        return 1
    fi
    if ! CDPATH='' cd -- "$1"; then
        printf 'Hedef dizine girilemedi: %s\n' "$1" >&2
        log_yaz "HATA" "Hedef dizine girilemedi: $1"
        return 1
    fi
}

# ==================================================
# DİSK VE INODE RAPORU
# ==================================================
disk_raporu() {
    gerekli_komutlari_denetle df || return 1
    log_yaz "BILGI" "Disk raporu başlatıldı. Hedef: $1" || return 1
    printf 'Hedef dizin: %s\n\n' "$1"

    printf 'Disk alanı\n'
    if ! df -h -- "$1" 2>> "$log_dosyasi"; then
        printf 'Disk alanı bilgisi alınamadı.\n' >&2
        log_yaz "HATA" "Disk alanı bilgisi alınamadı. Hedef: $1"
        return 1
    fi

    printf '\nInode kullanımı\n'
    if ! df -i -- "$1" 2>> "$log_dosyasi"; then # 2>> hata ciktisini dosya sonuna ekler
        printf 'Inode bilgisi alınamadı.\n' >&2
        log_yaz "HATA" "Inode bilgisi alınamadı. Hedef: $1"
        return 1
    fi
    log_yaz "BILGI" "Disk raporu tamamlandı. Hedef: $1" || return 1
}

# ==================================================
# ÇIKTI VE BOYUT BİÇİMLENDİRME
# ==================================================
path() {
    # Kontrol karakterleri varsa yolu tek satırda göster.
    if [[ $1 == *[[:cntrl:]]* ]]; then
        printf '%q\n' "$1"
    else
        printf '%s\n' "$1"
    fi
}

birim_cevir() (
    set -o pipefail
    numfmt --to=si --suffix=B "$@" | sed -z 's/^\([^\t]*\)kB/\1KB/'
)

boyut_listesini_bicimlendir() {
    local satir boyut yol

    # Kayıtları NUL ile ayır, dosya adındaki sekme ve satır sonlarını koru.
    while IFS= read -r -d '' satir; do
        boyut=${satir%%$'\t'*}
        yol=${satir#*$'\t'}
        printf '%10s  ' "$boyut" || return 1
        path "$yol" || return 1
    done
}

# ==================================================
# EN BÜYÜK DOSYA VE DİZİNLER
# ==================================================
# Alt kabuk sayesinde dizin değişikliği ve pipefail bu işlemle sınırlı kalır.
en_buyukleri_listele() (
    set -o pipefail # pipe hatalarını yakalamak için
    local liste # fonksiyona özel degisken olusturur
    gerekli_komutlari_denetle find du sort sed numfmt || return 1
    hedef_dizine_gir "$1" || return 1

    log_yaz "BILGI" "En büyük dosya ve dizin analizi başlatıldı. Hedef: $1" || return 1

    printf 'Hedef dizin: '
    path "$1"
    printf '\nEn büyük 10 dosya (içerik boyutu)\n'
    # Hedef dizin ve tüm alt dizinlerdeki dosyalar arasından en büyük 10'unu seç.
    # Gizli dosyalar ve gizli dizinlerin içindeki dosyalar da taramaya dahildir.
    if ! { liste=$(find . "${tarama_filtresi[@]}" -type f -printf '%s\t%p\0' |
        sort -z -nr | # siralama boyuta göre ters,-z kayitlari null ile ayir, -n sayisal siralama, -r reversle
        sed -z -n '1,10p' | # sed: stream editor, -z: kayitlari null ile ayir, -n: normal ciktiyi bastirma, 1,10p: ilk 10 kaydi yazdir
        birim_cevir -z --delimiter=$'\t' | # numfmt: sayilari bicimlendir, --to=si: SI birimlerine cevir, --suffix=B: B ekle, --delimiter=$'\t': tab ile ayir
        boyut_listesini_bicimlendir); } 2>> "$log_dosyasi"; then # 2>> hata ciktisini dosya sonuna ekler
        log_yaz "HATA" "Dosya taraması tamamlanamadı. Hedef: $1"
        printf 'Dosya taraması tamamlanamadı.\n' >&2
        return 1
    fi
    printf '%s\n' "${liste:-Sonuç bulunamadı.}"

    printf '\nEn büyük 10 alt dizin (disk kullanımı)\n'
    # Yalnızca hedefin bir seviye altındaki dizinleri listele.
    # dosyalar -> find, dizinler -> find + du
    if ! { liste=$(find . -mindepth 1 -maxdepth 1 "${tarama_filtresi[@]}" -type d -exec du "${du_filtresi[@]}" -s -B1 -0 -- {} + |
        sort -z -nr |
        sed -z -n '1,10p' |
        birim_cevir -z --delimiter=$'\t' |
        boyut_listesini_bicimlendir); } 2>> "$log_dosyasi"; then
        log_yaz "HATA" "Dizin taraması tamamlanamadı. Hedef: $1"
        printf 'Dizin taraması tamamlanamadı.\n' >&2
        return 1
    fi
    printf '%s\n' "${liste:-Sonuç bulunamadı.}"
    log_yaz "BILGI" "En büyük dosya ve dizin analizi tamamlandı. Hedef: $1" || return 1
)

# ==================================================
# YİNELENEN DOSYA ANALİZİ
# ==================================================
icerikleri_karsilastir() {
    local indeks ozet ilk_indeks sonuc
    local -A ozet_gruplari=()
    local -a grup=()

    # sha256 hesaplama
    for indeks in "$@"; do
        if ! ozet=$(sha256sum < "${dosyalar[$indeks]}"); then
            printf 'Dosya okunamadı: %s\n' "${dosyalar[$indeks]}" >&2
            return 1
        fi

        ozet=${ozet%% *}
        ozet_gruplari[$ozet]+=" $indeks"
    done
    # ayni ozete sahip dosyalari secer
    for ozet in "${!ozet_gruplari[@]}"; do
        read -r -a grup <<< "${ozet_gruplari[$ozet]}"
        if (( ${#grup[@]} < 2 )); then
            continue
        fi
        # korunacak dosyayi belirleyelim
        ilk_indeks=${grup[0]}
        for indeks in "${grup[@]}"; do
            if (( sert_link_sayilari[indeks] > 1 )); then
                ilk_indeks=$indeks
                break
            fi
        done

        for indeks in "${grup[@]}"; do
            if (( indeks == ilk_indeks )); then
                continue
            fi
            # cmp ile dosya içeriklerini karşılaştır, -s sessiz mod, sadece exit code döndürür
            cmp -s -- "${dosyalar[$ilk_indeks]}" "${dosyalar[$indeks]}"
            sonuc=$? # 0 aynı, 1 farklı, 2 hata
            if (( sonuc == 1 )); then
                printf 'Dosya içerikleri doğrulanamadı: %s\n' "${dosyalar[$indeks]}" >&2
                return 1
            elif (( sonuc > 1 )); then
                printf 'Karşılaştırma hatası: %s\n' "${dosyalar[$indeks]}" >&2
                return 1
            fi
        done
        # Toplam Disk Kazanımı = (Fazladan kopya sayısı) * (Dosya boyutu)
        grup_sayisi=$((grup_sayisi + 1))
        kopya_sayisi=$((kopya_sayisi + ${#grup[@]} - 1))

        printf '\nGrup %d | %d dosya | ' "$grup_sayisi" "${#grup[@]}"
        birim_cevir "$boyut" || return 1

        for indeks in "${grup[@]}"; do
            printf '    '
            path "${dosyalar[$indeks]}"

            if (( indeks != ilk_indeks && sert_link_sayilari[indeks] == 1 )); then
                kazanilabilir=$((kazanilabilir + diskte_kplnan_alan[indeks]))
            fi
        done
    done
}

boyut_adaylarini_grupla() {
    local kimlik boyut dosya indeks blok blok_birimi sert_link
    local grup_sayisi=0
    local kopya_sayisi=0
    local kazanilabilir=0

    local -a dosyalar=() diskte_kplnan_alan=() sert_link_sayilari=() indeksler=()
    local -A gorulen=() uyeler=() adetler=() # -A key-value dizisi

    while IFS= read -r -d '' kimlik &&
          IFS= read -r -d '' boyut &&
          IFS= read -r -d '' blok &&
          IFS= read -r -d '' blok_birimi &&
          IFS= read -r -d '' sert_link &&
          IFS= read -r -d '' dosya; do
        # Aynı cihaz ve inode numarasına sahip sert bağlantıları bir kez say.
        # dosya için birden fazla sert bağlantı varsa, aynı fiziksel dosyayi iki kere isleme
        if [[ -n ${gorulen[$kimlik]:-} ]]; then
            continue
        fi
        gorulen[$kimlik]=1

        indeks=${#dosyalar[@]}
        dosyalar+=("$dosya")
        diskte_kplnan_alan+=("$((blok * blok_birimi))")
        sert_link_sayilari+=("$sert_link")
        # boyutlara gore gruplama yap, boyutlar key, indeksler value
        uyeler[$boyut]+=" $indeks"
        adetler[$boyut]=$(( ${adetler[$boyut]:-0} + 1 ))
    done

    # 2 ve üstü dosya sayisinda grup
    for boyut in "${!uyeler[@]}"; do
        if (( adetler[$boyut] < 2 )); then
            continue
        fi

        # Boşluklara göre yalnızca sayısal indeksleri ayır, dosya yollarını koru.
        read -r -a indeksler <<< "${uyeler[$boyut]}"
        icerikleri_karsilastir "${indeksler[@]}" || return 1
    done

    if (( grup_sayisi == 0 )); then
        printf 'Yinelenen dosya bulunamadı.\n'
        return 0
    fi

    printf '\n----------------------------------------\n'
    printf 'Yinelenen grup sayısı      : %d\n' "$grup_sayisi"
    printf 'Fazladan kopya sayısı      : %d\n' "$kopya_sayisi"
    local okunabilir_alan
    okunabilir_alan=$(birim_cevir --format='%.2f' --round=nearest "$kazanilabilir" |
        sed -E 's/([0-9])([A-Z]+)$/\1 \2/') || return 1
    printf 'Tahmini kazanılabilir alan : %s (%s bayt)\n' "$okunabilir_alan" "$kazanilabilir"
}

yinelenenleri_bul() (
    set -o pipefail
    local liste
    gerekli_komutlari_denetle find stat sha256sum cmp numfmt sed || return 1
    hedef_dizine_gir "$1" || return 1

    log_yaz "BILGI" "Yinelenen dosya analizi başlatıldı. Hedef: $1" || return 1

    #dosya hakkında bilgi için stat kullanildi. %d:%i(cihaz ve inode numarası)
    # %s (size,dosya içerik boyutu) %b (blok) %B (blok birimi) %h (hard link) %n (dosya yolu) \0 (ayirac)
    if ! { liste=$(find . "${tarama_filtresi[@]}" -type f -exec stat --printf='%d:%i\0%s\0%b\0%B\0%h\0%n\0' -- {} + |
        boyut_adaylarini_grupla); } 2>> "$log_dosyasi"; then
        printf 'Dosya analizi tamamlanamadı.\n' >&2
        log_yaz "HATA" "Yinelenen dosya analizi tamamlanamadı. Hedef: $1"
        return 1
    fi

    printf 'Hedef dizin: '
    path "$1"
    printf '\nYinelenen dosyalar\n'
    printf '%s\n' "$liste"

    log_yaz "BILGI" "Yinelenen dosya analizi tamamlandı. Hedef: $1"
)

# ==================================================
# TEMİZLİK AYARLARI
# ==================================================
# Temizlik kuralları: onizle ve temizle aynı tanımları kullanır.
ayarlari_yukle() {
    TEMIZLIK_GUN="${TEMIZLIK_GUN:-30}"

    if [[ ! "$TEMIZLIK_GUN" =~ ^[1-9][0-9]*$ ]]; then
        echo "Hata: TEMIZLIK_GUN pozitif bir tam sayı olmalıdır." >&2
        log_yaz "HATA" "Geçersiz TEMIZLIK_GUN değeri: $TEMIZLIK_GUN"
        return 1
    fi
}

TEMIZLIK_DESENLERI=('*.tmp' '*.temp' '*~' '*.bak' '*.swp' '*.csv' '.DS_Store' 'Thumbs.db')

# ==================================================
# TEMİZLİK ADAYLARI VE ÖNİZLEME
# ==================================================
# Çağıran hedef dizine girmiş olmalı. Adayları NUL ayraçlı kayıtlar olarak üretir.
# Kayıt: tip (f/d), boyut, 512 baytlık blok sayısı, sert link sayısı, mtime, cihaz, inode, yol
temizlik_adaylarini_bul() {
    local desen
    local -a desen_ifadesi=()

    # find için: -name '*.tmp' -o -name '*.temp' -o ...
    for desen in "${TEMIZLIK_DESENLERI[@]}"; do
        desen_ifadesi+=(-o -name "$desen")
    done

    # -mindepth 1 : hedef dizinin kendisi aday olmaz
    # -xdev       : başka dosya sistemine geçme
    # .git        : sürüm geçmişine hiç girme
    # -mtime      : find küsuratı atar, +29 = en az 30 tam gün
    # -type f     : sembolik bağlantılar aday olmaz
    # %y tip, %s boyut, %b 512 baytlık blok, %n sert link, %T@ mtime,
    # %D cihaz, %i inode, %p yol
    find . -mindepth 1 -xdev "${tarama_filtresi[@]}" \
        -name .git -prune -o \
        -mtime +"$((TEMIZLIK_GUN - 1))" \
        \( -type f \( "${desen_ifadesi[@]:1}" \) -o -type d -empty \) \
        -printf '%y\0%s\0%b\0%n\0%T@\0%D\0%i\0%p\0'
}

# temizlik_adaylarini_bul çıktısını okuyup önizleme metnini yazar. Hiçbir şey silmez.
temizlik_adaylarini_listele() {
    # Kimlik alanları kayıt biçimi için okunur; önizlemede kullanılmaz.
    local tip boyut blok sert_link mtime _cihaz _inode yol
    local simdi yas gosterim okunabilir ek satir okunabilir_alan
    local dosya_sayisi=0 dizin_sayisi=0 kazanilabilir=0
    local -a dosya_satirlari=() dizin_satirlari=()

    printf -v simdi '%(%s)T' -1 # şu anki zaman (epoch), date çağırmadan

    while IFS= read -r -d '' tip &&
          IFS= read -r -d '' boyut &&
          IFS= read -r -d '' blok &&
          IFS= read -r -d '' sert_link &&
          IFS= read -r -d '' mtime &&
          IFS= read -r -d '' _cihaz &&
          IFS= read -r -d '' _inode &&
          IFS= read -r -d '' yol; do
        yas=$(( (simdi - ${mtime%%.*}) / 86400 )) # %T@ kesirli gelir, tam kısmı
        gosterim=$(path "$yol") || return 1

        if [[ $tip == d ]]; then
            dizin_sayisi=$((dizin_sayisi + 1))
            printf -v satir '%10s  %s  (%d gün)' '-' "$gosterim" "$yas"
            dizin_satirlari+=("$satir")
            continue
        fi

        dosya_sayisi=$((dosya_sayisi + 1))
        okunabilir=$(birim_cevir "$boyut") || return 1
        ek=''
        # Link sayısı 1 ise bu ad içeriğin tek adıdır, silinince alan boşalır.
        # Fazlaysa içerik diğer adlarla durur, alan toplamına katılmaz.
        if (( sert_link > 1 )); then
            ek='  [sert link: alan boşalmaz]'
        else
            kazanilabilir=$((kazanilabilir + blok * 512))
        fi
        printf -v satir '%10s  %s  (%d gün)%s' "$okunabilir" "$gosterim" "$yas" "$ek"
        dosya_satirlari+=("$satir")
    done

    if (( dosya_sayisi + dizin_sayisi == 0 )); then
        printf 'Temizlik adayı bulunamadı.\n'
        return 0
    fi

    printf 'Geçici dosyalar (%d günden eski)\n' "$TEMIZLIK_GUN"
    if (( dosya_sayisi > 0 )); then
        printf '%s\n' "${dosya_satirlari[@]}"
    else
        printf '  Yok.\n'
    fi

    printf '\nBoş dizinler (%d günden eski)\n' "$TEMIZLIK_GUN"
    if (( dizin_sayisi > 0 )); then
        printf '%s\n' "${dizin_satirlari[@]}"
    else
        printf '  Yok.\n'
    fi

    okunabilir_alan=$(birim_cevir --format='%.2f' --round=nearest "$kazanilabilir" |
        sed -E 's/([0-9])([A-Z]+)$/\1 \2/') || return 1
    printf '\n----------------------------------------\n'
    printf 'Geçici dosya sayısı        : %d\n' "$dosya_sayisi"
    printf 'Boş dizin sayısı           : %d\n' "$dizin_sayisi"
    printf 'Tahmini kazanılabilir alan : %s (%s bayt)\n' "$okunabilir_alan" "$kazanilabilir"
}

temizlik_onizle() (
    set -o pipefail
    local liste
    gerekli_komutlari_denetle find numfmt sed || return 1
    hedef_dizine_gir "$1" || return 1

    log_yaz "BILGI" "Temizlik önizlemesi başlatıldı. Hedef: $1" || return 1

    if ! { liste=$(temizlik_adaylarini_bul |
        temizlik_adaylarini_listele); } 2>> "$log_dosyasi"; then
        printf 'Temizlik taraması tamamlanamadı.\n' >&2
        log_yaz "HATA" "Temizlik taraması tamamlanamadı. Hedef: $1"
        return 1
    fi

    printf 'Hedef dizin: '
    path "$1"
    printf '\n%s\n' "$liste"
    printf '\nBu bir önizlemedir, hiçbir dosya silinmedi.\n'

    log_yaz "BILGI" "Temizlik önizlemesi tamamlandı. Hedef: $1"
)

# ==================================================
# ONAYLI TEMİZLİK
# ==================================================
# Kullanım: temizle <dizin> <onay_fonksiyonu>
# Önizlemedeki adayları onay alındıktan sonra kalıcı olarak siler.
# Onay fonksiyonu önizleme metnini ($1) kendi arayüzünde gösterip sorar
# (CLI: terminal_onayi; TUI ve GUI kendi fonksiyonlarını verecek).
# Onay fonksiyonunun dönüşü: 0 evet, 1 hayır, 2 soru sorulamadı.
temizle() (
    set -o pipefail
    local onay=$2 liste durum tur i blok sert_link yol ust_dizin gosterim okunabilir_alan
    local silinen_dosya=0 silinen_dizin=0 hatali=0 bosalan=0
    local -a kayitlar=()

    # Onay fonksiyonu yoksa asla silme yapma.
    if ! declare -F -- "$onay" >/dev/null; then
        printf 'Onay fonksiyonu bulunamadı: %s. Hiçbir şey silinmedi.\n' "$onay" >&2
        log_yaz "HATA" "Onay fonksiyonu bulunamadı: $onay"
        return 1
    fi
    gerekli_komutlari_denetle find numfmt sed rm rmdir || return 1
    hedef_dizine_gir "$1" || return 1
    log_yaz "BILGI" "Temizlik başlatıldı. Hedef: $1" || return 1

    # Tek tarama: listelenen ve silinen kayıtlar aynı olsun.
    # find'ın çıkış kodu akışın sonuna eklenir, sonra diziden ayrılır.
    mapfile -d '' kayitlar < <(temizlik_adaylarini_bul 2>> "$log_dosyasi"; printf '%s\0' "$?")
    durum=${kayitlar[-1]}
    unset 'kayitlar[-1]'
    if (( durum != 0 || ${#kayitlar[@]} % 8 != 0 )); then
        echo "Temizlik taraması tamamlanamadı. Hiçbir şey silinmedi." >&2
        log_yaz "HATA" "Temizlik taraması tamamlanamadı. Hedef: $1"
        return 1
    fi

    if (( ${#kayitlar[@]} == 0 )); then
        echo "Temizlik adayı bulunamadı. Hiçbir şey silinmedi."
        log_yaz "BILGI" "Temizlik adayı bulunamadı. Hedef: $1" || return 1
        return 0
    fi

    liste="Hedef dizin: $(path "$1")"$'\n\n'
    if ! { liste+=$(printf '%s\0' "${kayitlar[@]}" | temizlik_adaylarini_listele); } 2>> "$log_dosyasi"; then
        echo "Temizlik listesi hazırlanamadı." >&2
        log_yaz "HATA" "Temizlik listesi hazırlanamadı. Hedef: $1"
        return 1
    fi

    "$onay" "$liste"
    case $? in
        0)
            log_yaz "BILGI" "Temizlik onaylandı. Hedef: $1" || return 1
            ;;
        1)
            echo "İptal edildi. Hiçbir şey silinmedi."
            log_yaz "BILGI" "Temizlik iptal edildi. Hedef: $1" || return 1
            return 0
            ;;
        *)
            log_yaz "HATA" "Temizlik onayı alınamadı. Hedef: $1"
            return 1
            ;;
    esac

    printf '\n'
    # Kayıt başına 8 alan: tip, boyut, blok, sert link, mtime, cihaz, inode, yol.
    # İki tur: önce dosyalar (f), sonra boş dizinler (d).
    for tur in f d; do
        for (( i = 0; i < ${#kayitlar[@]}; i += 8 )); do
            [[ ${kayitlar[i]} == "$tur" ]] || continue
            blok=${kayitlar[i + 2]}
            sert_link=${kayitlar[i + 3]}
            yol=${kayitlar[i + 7]}
            gosterim=$(path "$yol") || return 1

            # Silme izni dosyanın kendisinden değil, üst dizinden gelir.
            # ACL ve sticky bit gibi ek kısıtlar rm/rmdir sonucunda denetlenir.
            ust_dizin=${yol%/*}
            if [[ ! -w "$ust_dizin" || ! -x "$ust_dizin" ]]; then
                printf 'Üst dizinde silme izni yok: %s\n' "$gosterim" >&2
                log_yaz "HATA" "Üst dizinde silme izni yok: $gosterim" || return 1
                hatali=$((hatali + 1))
                continue
            fi

            if [[ $tur == f ]]; then
                # -f: salt okunur dosyada soru sormaz, izin hatalarını yine yazar
                if rm -f -- "$yol" 2>> "$log_dosyasi"; then
                    printf 'Silindi: %s\n' "$gosterim"
                    log_yaz "BILGI" "Dosya silindi: $gosterim" || return 1
                    silinen_dosya=$((silinen_dosya + 1))
                    # Link sayısı 1 değilse içerik başka adla durur, alan boşalmaz.
                    if (( sert_link == 1 )); then
                        bosalan=$((bosalan + blok * 512))
                    fi
                else
                    echo "Dosya silinemedi: $gosterim" >&2
                    log_yaz "HATA" "Dosya silinemedi: $gosterim" || return 1
                    hatali=$((hatali + 1))
                fi
            # rmdir yalnızca boş dizini siler.
            elif rmdir -- "$yol" 2>> "$log_dosyasi"; then
                printf 'Silindi (dizin): %s\n' "$gosterim"
                log_yaz "BILGI" "Dizin silindi: $gosterim" || return 1
                silinen_dizin=$((silinen_dizin + 1))
            else
                echo "Dizin silinemedi: $gosterim" >&2
                log_yaz "HATA" "Dizin silinemedi: $gosterim" || return 1
                hatali=$((hatali + 1))
            fi
        done
    done

    okunabilir_alan=$(birim_cevir --format='%.2f' --round=nearest "$bosalan" |
        sed -E 's/([0-9])([A-Z]+)$/\1 \2/') || return 1
    printf '\n----------------------------------------\n'
    printf 'Silinen dosya sayısı       : %d\n' "$silinen_dosya"
    printf 'Silinen dizin sayısı       : %d\n' "$silinen_dizin"
    printf 'Silinemeyen                : %d\n' "$hatali"
    printf 'Tahmini boşalan alan       : %s (%s bayt)\n' "$okunabilir_alan" "$bosalan"

    local seviye="BILGI"
    if (( hatali > 0 )); then
        seviye="HATA"
    fi
    log_yaz "$seviye" "Temizlik tamamlandı. Hedef: $1 | Dosya: $silinen_dosya | Dizin: $silinen_dizin | Hata: $hatali | Alan: $okunabilir_alan" || return 1

    (( hatali == 0 )) # silinemeyen varsa çıkış kodu 1
)

# ==================================================
# LOG İŞLEMLERİ
# ==================================================
log_hazirla(){
    local log_dizini="$HOME/.local/state/disk-araci" # kullanici ev dizini altinda log dizini
    #log_dosyasi
    #baska fonsiyonlarda kullanabilsin
    #dosyanin tam yolunu belirler
    log_dosyasi="$log_dizini/disk-araci.log"

    if ! mkdir -p -- "$log_dizini"; then # dizin yoksa olustur
        echo "Log dizini oluşturulamadı: $log_dizini" >&2 # hata mesajını standart hata kanalına yaz
        return 1 #hata
    fi
    if ! touch -- "$log_dosyasi"; then
        echo "Log dosyası hazırlanamadı: $log_dosyasi" >&2
        return 1 #hata
    fi
}

log_yaz() {
    local seviye=$1 # ilk parametreyi alır
    local mesaj=$2 #ikinci parametre
    local tarih # fonksiyona ozel tarih degiskeni

    tarih=$(date '+%Y-%m-%d %H:%M:%S') || return 1 # guncel tarih-saat al
    echo "$tarih [$seviye] $mesaj" >> "$log_dosyasi" || return 1 # log dosyasına yaz
}

# ==================================================
# KAPSAMLI RAPOR
# ==================================================
rapor_hatasi() {
    echo "$1" >&2
    log_yaz HATA "$1"
    return 1
}

kapsamli_rapor() (
    gerekli_komutlari_denetle realpath mkdir mktemp date cat sed || return 1
    local hedef durum dizin dosya tarih bolum hata=0
    local -a tarama_filtresi=() du_filtresi=()

    hedef=$(realpath -e -- "$1") || return 1
    durum=$(realpath -e -- "${log_dosyasi%/*}") || return 1
    dizin="$durum/raporlar"
    if [[ $hedef == "$durum" || $hedef == "$durum/"* ]]; then
        rapor_hatasi "Aracın kendi kayıt dizini analiz edilemez."
        return 1
    fi

    # Kayıt dizini hedefin içindeyse find ve du taramalarından çıkar.
    if [[ $durum == "${hedef%/}/"* ]]; then
        local goreli desen
        goreli="./${durum#"${hedef%/}/"}"
        tarama_filtresi=(-samefile "$durum" -prune -o)
        desen=$(printf '%s' "$goreli" | sed 's/[][?*\\]/\\&/g') || return 1
        du_filtresi=(--exclude="$desen")
    fi

    mkdir -p -- "$dizin" || { rapor_hatasi "Rapor dizini oluşturulamadı."; return 1; }
    tarih=$(date '+%Y-%m-%d_%H-%M-%S') || return 1
    dosya=$(mktemp -- "$dizin/rapor_${tarih}_XXXXXX.txt") ||
        { rapor_hatasi "Rapor dosyası oluşturulamadı."; return 1; }
    log_yaz BILGI "Kapsamlı rapor başlatıldı: $dosya" || return 1

    {
        printf 'KAPSAMLI DİSK ANALİZ RAPORU\nTarih: %s\n' "$tarih"
        printf 'Hedef: %s\nGün eşiği: %s\n' "$(path "$hedef")" "$TEMIZLIK_GUN"
        for bolum in disk_raporu en_buyukleri_listele yinelenenleri_bul temizlik_onizle; do
            case "$bolum" in
                disk_raporu) echo "1. Disk ve inode kullanımı" ;;
                en_buyukleri_listele) echo "2. En büyük dosya ve dizinler" ;;
                yinelenenleri_bul) echo "3. Yinelenen dosyalar" ;;
                temizlik_onizle) echo "4. Temizlik adayları" ;;
            esac
            if ! "$bolum" "$hedef"; then
                echo "Bu bölüm tamamlanamadı. Ayrıntılar işlem günlüğünde."
                hata=1
            fi
            echo
        done
        echo "Hiçbir dosya silinmedi."
        if (( hata )); then
            echo "Rapor eksik."
            exit 1
        fi
        echo "Rapor tamamlandı."
    } | cat > "$dosya"
    local -a sonuc=("${PIPESTATUS[@]}")
    if (( sonuc[1] != 0 )); then
        rapor_hatasi "Rapor yazılamadı: $dosya"
        return 1
    fi
    echo "Rapor dosyası: $dosya"
    if (( sonuc[0] != 0 )); then
        rapor_hatasi "Bazı bölümler eksik: $dosya"
        return 1
    fi
    log_yaz BILGI "Kapsamlı rapor tamamlandı: $dosya"
)

# ==================================================
# CRON İLE ZAMANLAMA
# ==================================================
cron_gorevlerini_oku() {
    local dosya=$1 hata # hata degisken komutun hata ciktisini saklamak icin

    # LC_ALL=C ile hata mesajlarını İngilizce alıyoruz,
    # "no crontab for user" gibi mesajları doğru şekilde kontrol edebiliriz.
    if ! hata=$(LC_ALL=C crontab -l 2>&1 > "$dosya"); then # gecici olarak dosyaya (normal cikti)
        if [[ $hata == "no crontab for "* && $hata != *$'\n'* ]]; then # (hata cikti) hata degiskeni
            return 0
        fi
        rapor_hatasi "Cron görevleri okunamadı: $hata"
        return 1
    fi
}

# {} mevcut kabuk, () alt kabuk
raporu_zamanla() (
    local dizin=$1 siklik=${2:-haftalik}
    local zaman gecici hedef

    gerekli_komutlari_denetle crontab mktemp sed realpath rm || return 1
    case "$siklik" in
        gunluk)   zaman="0 9 * * *" ;; # Her gün saat 09.00.
        haftalik) zaman="0 9 * * 0" ;; # Her pazar saat 09.00.
        aylik)    zaman="0 9 1 * *" ;; # Her ayın 1. günü saat 09.00.
        *)
            rapor_hatasi "Geçersiz zamanlama: $siklik"
            return 1
            ;;
    esac

    if [[ ! -d "$dizin" ]] || ! hedef=$(realpath -e -- "$dizin"); then
        rapor_hatasi "Geçersiz hedef dizin: $dizin"
        return 1
    fi
    # cron komutuna eklenecek dosya yollarini kontrol eder
    # script_path, disk-araci giriş dosyasında tanımlanır.
    # shellcheck disable=SC2154
    if [[ $hedef$script_path == *"'"* || $hedef$script_path == *%* ||
          $dizin$hedef$script_path == *[[:cntrl:]]* ]]; then
        rapor_hatasi "Dizin veya betik yolu cron için desteklenmeyen karakter içeriyor."
        return 1
    fi

    gecici=$(mktemp) || return 1 # mktemp : geçici dosya oluştur.
    trap 'rm -f -- "$gecici"' EXIT # trap 'komut' EXIT
    # Kabuk sona erdiğinde komutu çalıştır
    cron_gorevlerini_oku "$gecici" || return 1

    # Önceki rapor görevini çıkar, diğer görevleri koru.
    sed -i '/ # DISK_ARACI_RAPOR$/d' "$gecici" || return 1 # sed : dosya icindeki satirlari duzenler
    echo "$zaman TEMIZLIK_GUN=$TEMIZLIK_GUN /bin/bash '$script_path' kapsamli-rapor '$hedef' # DISK_ARACI_RAPOR" >> "$gecici" || return 1

    if ! crontab "$gecici" 2>> "$log_dosyasi"; then
        rapor_hatasi "Rapor zamanlanamadı."
        return 1
    fi
    echo "Rapor zamanlandı: $siklik"
    log_yaz "BILGI" "Rapor zamanlandı: $siklik | Hedef: $hedef"
)

zamanlamayi_kaldir() (
    local gecici
    gerekli_komutlari_denetle crontab mktemp grep sed rm || return 1

    gecici=$(mktemp) || return 1
    trap 'rm -f -- "$gecici"' EXIT
    cron_gorevlerini_oku "$gecici" || return 1

    grep -q ' # DISK_ARACI_RAPOR$' "$gecici" || { # grep -q : dosyada aranan satir yoksa true doner
        if (( $? != 1 )); then
            rapor_hatasi "Cron görevi aranamadı."
            return 1
        fi
        echo "Zamanlanmış rapor bulunamadı."
        log_yaz "BILGI" "Zamanlanmış rapor bulunamadı."
        return 0
    }

    sed -i '/ # DISK_ARACI_RAPOR$/d' "$gecici" || return 1
    if ! crontab "$gecici" 2>> "$log_dosyasi"; then
        rapor_hatasi "Zamanlama kaldırılamadı."
        return 1
    fi
    echo "Rapor zamanlaması kaldırıldı."
    log_yaz "BILGI" "Rapor zamanlaması kaldırıldı."
)
