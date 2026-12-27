# Yardım Eli

Yaşlı, engelli ya da günlük bir işte desteğe ihtiyacı olan kişileri gönüllülerle buluşturan Android uygulaması ve web yönetici paneli. Kullanıcı yardım çağrısı açar, yönetici yayınlar, bir gönüllü üstlenir. İş bitince gönüllü fotoğraf gönderir ve onaylanınca puan kazanır.

<p align="center">
  <img src="docs/ekranlar/olustur.png" width="19%" alt="Çağrı oluşturma">
  <img src="docs/ekranlar/harita.png" width="19%" alt="Harita">
  <img src="docs/ekranlar/asistan.png" width="19%" alt="Yardım asistanı">
</p>
<p align="center">
  <img src="docs/ekranlar/panel.png" width="78%" alt="Yönetici paneli">
</p>

## Özellikler

**Mobil uygulama (Android)**
- Kategori, açıklama, fotoğraf, adres ve aciliyet bilgisiyle yardım çağrısı açma
- Çağrıları listede ve haritada görme; duruma, kategoriye ve yakınlığa göre filtreleme
- Gönüllü başvurusu (T.C. kimlik numarası doğrulaması ve kimlik kartı fotoğrafı)
- Görev akışı: üstlenme → 24 saat içinde fotoğraf ve açıklamayla teslim → yönetici onayı
- Puan ve "Yardım sever sıralaması"
- Yardıma açık çağrılar: başka gönüllülerin ekibe katılması
- Yorumlar ve yorumlara cevap, çağrı takibi, uygulama içi bildirimler
- Raporlama (çağrı, yorum, kullanıcı), destek talepleri
- Yardım asistanı: uygulamayla ilgili soruları yapay zekâ ile yanıtlayan sohbet ekranı
- Açık / koyu tema, çevrimdışı ekranı

**Yönetici paneli (web)**
- Özet istatistikler
- Yayın onayı: yeni çağrıları yayınlama ya da gerekçeyle reddetme
- Çağrı, kullanıcı, gönüllü başvurusu ve yardım onayları
- Görev süreleri ve ek süre verme, süre aşımında otomatik fesih
- Raporlar, uyarılar, hesap ve gönüllülük yasakları
- Destek talepleri ve toplu bildirim gönderme
- Değişiklik kayıtları: silinen ve düzenlenen verilerin silinemez kaydı

## Çağrı akışı

```
inceleme ──(yönetici yayınlar)──► bekliyor ──(gönüllü üstlenir)──► ilgileniliyor
                                                                        │
                    ┌──────(düzeltme istenir)──────┐       (fotoğraf + açıklama)
                    ▼                              │                    ▼
              ilgileniliyor ◄──────────────── onay_bekliyor ──(onay)──► çözüldü (+10 puan)
```

- Gönüllü çağrıyı bırakırsa −10 puan alır; üçüncü bırakışta gönüllülüğü sona erer.
- Görev 24 saat içinde teslim edilmezse gönüllülük sona erer.
- Bir kullanıcı aynı anda en fazla 3 çözülmemiş çağrı açabilir; iki çağrı arasında 10 dakika olmalıdır.

## Roller

| Rol | Yapabildikleri |
|---|---|
| İhtiyaç sahibi (`ihbarci`) | Çağrı açar, düzenler, iptal eder, süreci takip eder |
| Gönüllü (`gonullu`) | Onaylı başvurudan sonra çağrı üstlenir, teslim eder, puan kazanır |
| Yönetici (`yonetici`) | Panelden yayınlar, onaylar, denetler; uygulamada çağrı ve yorum silebilir |

## Kullanılan teknolojiler

| Teknoloji | Kullanım amacı |
|---|---|
| Flutter · Dart | Android uygulaması |
| Firebase Authentication | Kayıt, giriş, e-posta doğrulama |
| Cloud Firestore | Gerçek zamanlı veritabanı ve güvenlik kuralları |
| HTML · CSS · JavaScript | Yönetici paneli (Firebase JS SDK) |
| OpenStreetMap · flutter_map | Harita, konum seçme, adres arama |
| Cloudflare Workers · Workers AI (TypeScript) | Yardım asistanı sunucusu |
| Git | Sürüm kontrolü |

Tüm servisler ücretsiz planlarla çalışır. Fotoğraflar Firestore belgelerinde sıkıştırılmış olarak tutulur; Firebase Storage kullanılmaz.

## Klasör yapısı

```
lib/                  Flutter uygulaması (ekranlar ve yardımcılar)
assets/               Logo ve uygulama ikonları
yardim_eli_panel/     Tek dosyalık web yönetici paneli (index.html)
asistan_sunucu/       Yardım asistanının Cloudflare Worker sunucusu
firestore_kurallari.txt  Firestore güvenlik kuralları
docs/ekranlar/        README ekran görüntüleri
```

## Kurulum

### Gereksinimler
- Flutter SDK (Dart ^3.13)
- Android Studio ve bir Android emülatörü ya da cihaz
- Python (paneli yerelde açmak için)
- Node.js (asistan sunucusu için, isteğe bağlı)

### Mobil uygulama
```bash
flutter pub get
flutter run
```

### Yönetici paneli
Panel `file://` ile açılmaz; klasörde basit bir sunucu başlatın:
```bash
cd yardim_eli_panel
python -m http.server 5500
```
Ardından tarayıcıda `http://localhost:5500` adresini açın. Yönetici rolü Firestore'da `users/{uid}.rol = "yonetici"` olarak verilir.

### Firestore kuralları
```bash
firebase deploy --only firestore:rules --dry-run
firebase deploy --only firestore:rules
```

### Yardım asistanı sunucusu
Kurulum adımları için [asistan_sunucu/KURULUM.md](asistan_sunucu/KURULUM.md) dosyasına bakın.

## Lisans ve atıflar
- Harita verileri © [OpenStreetMap katkıda bulunanları](https://www.openstreetmap.org/copyright)
