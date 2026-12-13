# Pardus Disk Analizi ve Temizleme Aracı

BLM0365 Linux Araçları ve Kabuk Programlama dersi için geliştirilecek
bir Bash sistem yönetim aracı.

## Amaç

Proje klasörlerinde disk alanını hangi dosya ve dizinlerin kullandığını
görmek, aynı içerikteki dosyaları bulmak ve temizlenebilecek dosyaları
silmeden önce incelemek.

İlk kullanım senaryosu, bir geliştirme klasöründe yer açmaya nereden
başlanacağını belirlemektir. Araç önce bir analiz raporu sunar.
Temizlik işlemi, kullanıcı adayları inceleyip onayladıktan sonra çalışır.

## İlk sürümün kapsamı

- Seçilen dizindeki en büyük dosya ve dizinleri listeleme
- Aynı içeriğe sahip dosyaları bulma
- Belirlenen günden eski geçici dosyaları ve boş dizinleri listeleme
- Temizlik adaylarını önizleme ve onayla silme
- Disk ve inode doluluğunu raporlama
- Rapor görevini crontab'a ekleme ve kaldırma
- İşlemleri ve hataları tarih bilgisiyle günlüğe kaydetme

Zamanlanmış görev yalnızca rapor üretir. İlk sürüm, aynı içerikteki
dosyaları raporlar. Sert linkle birleştirme sonraki sürümler için değerlendirilebilir.

## Kullanım biçimleri

- CLI — Parametrelerle, pencere açmadan çalıştırma
- TUI — whiptail ile terminal içi menüler
- GUI — Zenity ile grafik arayüz

Üç kullanım biçimi de aynı Bash fonksiyonlarını çağırır. Araç
Pardus üzerinde test edilecek.

## Geliştirme sırası

1. CLI iskeleti ve temel disk raporu
2. Yinelenen dosya analizi ve onaylı temizlik
3. Ayarlar, işlem günlüğü ve cron
4. Terminal ve grafik arayüzleri
5. Pardus testleri, kullanım kılavuzu ve tanıtım videosu

## Depo yapısı

- `disk-araci` — Kip seçimi ve ana giriş komutu
- `lib/disk.sh` — Tüm kiplerin paylaşacağı disk işlemleri
- `ui/cli.sh` — Komut satırı seçenekleri ve yardım ekranı
- `ui/tui.sh` — whiptail arayüzünün taslağı
- `ui/gui.sh` — Zenity arayüzünün taslağı

Taslağın yardım ekranını depo kökünde `bash disk-araci --help` ile açabilirsin.
Linux'ta depoyu sabit bir konuma klonladıktan sonra komutu `PATH` içinde olan
bir dizine sembolik bağlantıyla ekleyebilirsin. Örneğin `~/.local/bin` zaten
`PATH` içindeyse depo kökünde şu komutları çalıştır:

```bash
mkdir -p ~/.local/bin
ln -s "$PWD/disk-araci" ~/.local/bin/disk-araci
disk-araci --help
```

`disk-araci rapor .` ve `disk-araci --cli rapor .` aynı komutu seçer.
Bu aşamada yardım, parametre doğrulama ve kip yönlendirmesi çalışır.
Disk işlemleri ve arayüzler taslak durumundadır.
