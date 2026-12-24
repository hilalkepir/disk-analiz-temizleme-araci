# Pardus Disk Analizi ve Temizleme Aracı

Bash ile geliştirilen bu araç; seçilen dizindeki disk kullanımını incelemek,
yinelenen dosyaları bulmak ve eski temizlik adaylarını kullanıcı onayıyla silmek
için hazırlanmıştır. CLI, whiptail tabanlı TUI ve Zenity tabanlı GUI aynı disk
işlevlerini kullanır.

## Tanıtım

- Disk alanı ve inode kullanımını raporlar.
- En büyük dosyaları ve alt dizinleri listeler.
- Aynı içerikli dosyaları gruplar; bu dosyaları otomatik silmez.
- Eski geçici dosyalar ve boş dizinler için önizleme ve onaylı temizlik sunar.
- Kapsamlı rapor oluşturur; rapor üretimini cron ile zamanlar.
- İşlemleri ve hataları tarih bilgisiyle kullanıcıya özel günlüğe kaydeder.

## Tanıtım videosu

Kurulum ve CLI, TUI, GUI kullanımını videodan inceleyebilirsiniz.

[▶ Tanıtım videosunu YouTube’da izle](https://youtu.be/37DEOImOiPY)

## Ekran görüntüleri

| CLI — Komut satırı | TUI — Terminal | GUI — Grafik arayüz |
|:---:|:---:|:---:|
| ![Komut satırı arayüzü](docs/cli.png) | ![whiptail terminal arayüzü](docs/tui.png) | ![Zenity grafik arayüzü](docs/gui.png) |

## Zorunlu özellikler tablosu

| No | Gereksinim | Projedeki karşılığı |
|---|---|---|
| 1 | GUI, TUI ve CLI; parametreyle kip seçimi | [disk-araci](disk-araci) içindeki `case`; [CLI](ui/cli.sh), [TUI](ui/tui.sh), [GUI](ui/gui.sh) |
| 2 | Cron kaydı ekleme ve kaldırma | [lib/disk.sh](lib/disk.sh): `raporu_zamanla`, `zamanlamayi_kaldir` |
| 3 | İşlem ve hataların tarihli logu; `>>` ve `2>>` | `log_yaz` tarihli kayıt ekler; disk komutlarının stderr çıktıları `2>>` ile kaydedilir |
| 4 | En az üç fonksiyon | `disk_raporu`, `en_buyukleri_listele`, `yinelenenleri_bul`, `temizle` ve diğer yardımcılar |
| 5 | `if`, `case` ve döngü | Dizin/izin kontrollerinde `if`, yönlendirmelerde `case`, tarama ve menülerde `for`/`while` |
| 6 | Bash dizisi | `TEMIZLIK_DESENLERI`, `kayitlar` ve dosya gruplama dizileri |
| 7 | En az üç komutlu pipe zinciri | `en_buyukleri_listele`: `find → sort → sed → birim_cevir → boyut_listesini_bicimlendir` |
| 8 | grep, sed veya awk ile düzenli ifade | `birim_cevir` içindeki `sed` dönüşümü; cron kaydını bulma/kaldırma ifadeleri |
| 9 | Dosyadan veya ortam değişkeninden ayar okuma | `ayarlari_yukle`: `TEMIZLIK_GUN` ortam değişkeni; varsayılan `30` |
| 10 | Çıkış kodu, bağımlılık ve izin kontrolü | `gerekli_komutlari_denetle`, `hedef_dizine_gir`, silme izinleri, `$?` ve `PIPESTATUS` kontrolleri |

Tablo kod karşılıklarını gösterir; gerçek GUI/TUI ve cron hizmeti testlerinin
durumu aşağıdaki doğrulama bölümünde ayrıca belirtilmiştir.

## Gereksinimler

Linux, Bash 4.4 veya üzeri, GNU coreutils, findutils, sed, grep ve diffutils gerekir.
TUI için whiptail, GUI için Zenity ve grafik oturumu, zamanlama için crontab gerekir.

## Paket ile kurulum (Pardus / Debian / Ubuntu)

Hazır `.deb` paketinin GitHub Releases üzerinden paylaşılması planlanmaktadır.
Sürüm yayınlandığında indirme bağlantısı bu bölüme eklenecek.

Hazır paketi edindiğinizde, indirdiğiniz dosyanın bulunduğu dizinde:

```bash
sudo apt install ./disk-araci_1.0.0_all.deb
disk-araci --help
```

Uygulama sistem genelinde `/usr/lib/disk-araci` altına, başlatıcı
`/usr/bin/disk-araci` konumuna kurulur. PATH ayarı gerekmez; uygulama normal
kullanıcı olarak çalıştırılır. Zenity önerilen bağımlılıktır; apt varsayılan
olarak kurar. GUI gerekmiyorsa indirdiğiniz paketi şu komutla kurabilirsiniz:

```bash
sudo apt install --no-install-recommends ./disk-araci_1.0.0_all.deb
```

Paket kaldırma:

```bash
disk-araci zamanlama-kaldir
sudo apt remove disk-araci
```

Paket yöneticisi kullanıcıların kişisel cron kayıtlarını kaldırmaz. Her kullanıcı
kaldırmadan önce kendi rapor görevini kaldırmalıdır; aksi hâlde görev artık
bulunmayan programa erişmeye çalışır. Günlükler ve raporlar korunur.

## Kullanım

```bash
disk-araci rapor .
disk-araci en-buyuk .
disk-araci yinelenenler .
disk-araci onizle .
disk-araci temizle .
disk-araci kapsamli-rapor .
disk-araci --tui
disk-araci --gui
TEMIZLIK_GUN=7 disk-araci onizle .
disk-araci zamanla haftalik /tam/dizin/yolu
disk-araci zamanlama-kaldir
```

`--cli` isteğe bağlıdır. Temizlik önce adayları gösterir ve açık onay ister.
Varsayılan yaş eşiği 30 tam gündür. Aday desenleri: `*.tmp`, `*.temp`, `*~`,
`*.bak`, `*.swp`, `*.csv`, `.DS_Store`, `Thumbs.db`; eski boş dizinler de listelenir.
CSV ve yedek dosyaları değerli veri içerebilir; silme listesini inceleyin.
Cihaz ve inode bilgisi kaydedilir; onay sonrası dosya kimliği yeniden karşılaştırılmaz.
Yinelenen dosyalar yalnızca raporlanır. Zamanlanmış görev yalnızca rapor üretir.

## Günlük ve raporlar

- Günlük: `~/.local/state/disk-araci/disk-araci.log`
- Raporlar: `~/.local/state/disk-araci/raporlar/`
- Cron: günlük 09.00, haftalık pazar 09.00, aylık ayın ilk günü 09.00.
- Her kullanıcı için bu araca ait tek rapor görevi tutulur; yeni ayar eskisini değiştirir.

## Depo yapısı

```text
.
├── README.md
├── LICENSE                # MIT lisans metni
├── disk-araci             # Ana giriş ve kip seçimi
├── build-deb.sh           # .deb paketini oluşturur
├── lib/
│   └── disk.sh            # Disk işlemleri, günlük ve cron
├── ui/
│   ├── cli.sh             # Komut satırı arayüzü
│   ├── tui.sh             # whiptail terminal arayüzü
│   └── gui.sh             # Zenity grafik arayüzü
└── packaging/
    ├── control           # Paket bilgileri ve bağımlılıklar
    └── disk-araci        # /usr/bin/disk-araci başlatıcısı
```


Kod kontrollerini depo kökünde yeniden çalıştırmak için:

```bash
for dosya in disk-araci build-deb.sh lib/disk.sh ui/*.sh packaging/disk-araci; do
    bash -n "$dosya" || break
done
shellcheck -x disk-araci build-deb.sh lib/disk.sh ui/*.sh packaging/disk-araci
```

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.

