# Linux ve Bash çalışma notlarım

## Komut nasıl çalışıyor?

`bash disk-araci en-buyuk .` komutunda `.` bulunduğum dizin, `..` üst dizin.
Boşluklu bir yol verirken tırnak kullanıyorum: `bash disk-araci en-buyuk "örnek dizin"`.

1. `disk-araci`, `source` ile diğer dosyalardaki fonksiyonları yükler.
2. `ui/cli.sh` içindeki `cli_calistir`, komutu ve dizini kontrol eder.
3. `lib/disk.sh` içindeki `en_buyukleri_listele` dizini tarar.

`$1` her fonksiyonun kendi ilk parametresidir. Bu örnekte `cli_calistir` için
`en-buyuk`, `en_buyukleri_listele` için `.` değerini alır.

## Bash'te sık kullandıklarım

| Yazım | Anlamı |
|---|---|
| `dizin=.`, `"$dizin"` | Atamada boşluk bırakmam. Tırnak, yolu tek argüman olarak korur. |
| `local komut liste` | Değişkenleri fonksiyon içinde tanımlarım. |
| `$#`, `"$@"`, `shift` | Argüman sayısı, tüm argümanlar ve ilkini atlayarak ilerleme. |
| `yardim_goster() { ...; }` | Fonksiyonu tanımlarım. Çağırırken sadece `yardim_goster` yazarım. |
| `cat <<'EOF'` | Tek başına yazılan `EOF` satırına kadar metni olduğu gibi okur. |
| `command -v df` | Bash'in `df` komutunu bulup bulamadığını kontrol eder. |
| `$?`, `return 1` | Son çıkış kodunu okurum. Fonksiyondan hata ile dönerim. Başarı kodu 0'dır. |
| `>&2`, `>/dev/null 2>&1` | Mesajı hata kanalına yazarım veya iki çıktı kanalını da sustururum. |
| `liste=$(...)` | Komutun standart çıktısını değişkene alırım. |

## Diskte neyi ölçüyorum?

- `df -h .` bulunduğum dosya sisteminin alanını, `df -i .` inode kullanımını gösterir.
- `find` gizli dosyalar dahil tüm alt dizinleri tarar. `%s` içerik boyutunu bayt olarak verir.
- `du -s -B1` dizinin diskte kapladığı alanı bayt olarak ölçer. Seyrek dosyalarda bu değer içerik boyutundan küçük olabilir.
- Dizin listesinde `-mindepth 1 -maxdepth 1` ile doğrudan alt dizinleri seçerim. Her birinin toplamına daha derindeki dosyalar da girer.

## En büyük 10 dosyayı nasıl buluyorum?

1. `find` her dosya için boyut ve yol üretir. `\t` alanları, `\0` kayıtları ayırır.
2. `sort -z -nr` kayıtları sayısal olarak büyükten küçüğe sıralar.
3. `sed -z -n '1,10p'` ilk 10 kaydı seçer. Buradaki sayılar kayıt adresidir, düzenli ifade değildir.
4. `numfmt --to=si --suffix=B` sıralama bittikten sonra boyutları okunabilir yapar. Örneğin 65536 bayt ekranda 66KB görünür.
5. `IFS= read -r -d ''` bir NUL ayracına kadar okur. `path` özel karakterli yolları tek satırda gösterir.

`set -o pipefail` zincirdeki bir hata son komut başarılı olsa bile fark edilsin diye kullanılır.
Fonksiyon gövdesindeki `( ... )` ayrı bir kabuk açar. Böylece `cd` ve `pipefail` çağıran kabuğu etkilemez.




### Teslim öncesi

- [ ] Pardus'ta kurulumu ve üç kipi dene.
- [ ] README'ye bağımlılıkları, kurulum adımlarını, ekran görüntülerini ve güncel dosya/satır tablosunu ekle.
- [ ] Kurulum ve üç kipi gösteren en az üç dakikalık sesli YouTube videosunu README'ye bağla.
- [ ] GitHub depo bağlantısını e-Kampüs'e gönder.


