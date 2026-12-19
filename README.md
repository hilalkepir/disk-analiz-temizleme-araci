# Pardus Disk Analizi ve Temizleme Aracı

Bash ile geliştirilmiştir.
CLI, whiptail tabanlı TUI ve Zenity tabanlı GUI aynı disk işlevlerini kullanır.

## Gereksinimler

Linux, Bash 4.4 veya üzeri, GNU coreutils, findutils, sed, grep ve diffutils gerekir.
TUI için whiptail, GUI için Zenity ve grafik oturumu, zamanlama için crontab gerekir.

## Paket ile kurulum (Pardus / Debian / Ubuntu)

WSL veya Linux terminalinde, depo kökünde paketi oluşturun:

```bash
bash build-deb.sh
dpkg-deb --info dist/disk-araci_1.0.0_all.deb
dpkg-deb --contents dist/disk-araci_1.0.0_all.deb
sudo apt install ./dist/disk-araci_1.0.0_all.deb
disk-araci --help
```

Paket oluşturmak için `dpkg-deb` gerekir (`dpkg` paketi). Paketleme betiği
CRLF içeren kaynakları reddeder; dosyaları LF satır sonuyla kaydedin.
Sürüm `packaging/control` dosyasından okunur.

Uygulama sistem genelinde `/usr/lib/disk-araci` altına, başlatıcı
`/usr/bin/disk-araci` konumuna kurulur. PATH ayarı gerekmez; uygulama normal
kullanıcı olarak çalıştırılır. Zenity önerilen bağımlılıktır; apt varsayılan
olarak kurar. GUI gerekmiyorsa `sudo apt install --no-install-recommends
./dist/disk-araci_1.0.0_all.deb` kullanılabilir.

Önceden `install.sh` ile kurduysanız paket kurulumundan önce eski komutla
`disk-araci zamanlama-kaldir`, ardından
`bash "$HOME/.local/share/disk-araci/uninstall.sh"` ve `hash -r` çalıştırın.
Böylece kullanıcı dizinindeki eski komut paket sürümünü gölgelemez.

Paket kaldırma:

```bash
disk-araci zamanlama-kaldir
sudo apt remove disk-araci
```

Paket yöneticisi kullanıcıların kişisel cron kayıtlarını kaldırmaz. Her kullanıcı
kaldırmadan önce kendi rapor görevini kaldırmalıdır; aksi hâlde görev artık
bulunmayan programa erişmeye çalışır. Günlükler ve raporlar korunur.

## Betik ile kullanıcıya özel kurulum

Bu yöntem Debian tabanlı olmayan Linux sistemleri için de korunmuştur.

Depo kökünde normal kullanıcı olarak çalıştırın:

```bash
bash install.sh
export PATH="$HOME/.local/bin:$PATH"
disk-araci --help
```

PATH satırını kalıcı olması için kullandığınız kabuğun ayar dosyasına ekleyin.
Uygulama `~/.local/share/disk-araci` altına kopyalanır; komut bağlantısı
`~/.local/bin/disk-araci` konumundadır. Mevcut kurulum veya aynı adlı bir komutun
üzerine yazılmaz. Güncelleme için önce eski kurulumu kaldırın.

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

## Betik kurulumunu kaldırma

Varsa önce zamanlamayı kaldırın:

```bash
disk-araci zamanlama-kaldir
bash ~/.local/share/disk-araci/uninstall.sh
```

Kaldırma uygulama dosyalarını ve komut bağlantısını siler; günlük ve raporları korur.
Başka bir konuma yönelen komut bağlantısı varsa veya cron kontrolü başarısızsa durur.

## Depo yapısı

- `disk-araci`: ana giriş ve kip seçimi
- `lib/disk.sh`: disk analizi, temizlik, günlük ve cron işlevleri
- `ui/cli.sh`, `ui/tui.sh`, `ui/gui.sh`: arayüzler
- `install.sh`, `uninstall.sh`: kullanıcıya özel kurulum ve kaldırma
- `build-deb.sh`, `packaging/`: Debian paketi oluşturma ve paket bilgileri

