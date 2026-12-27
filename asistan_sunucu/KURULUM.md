# Yardım Eli asistan sunucusu

Uygulamadaki Yardım Asistanı'nın yapay zekâ tarafı. Bir Cloudflare Worker olarak çalışır, ücretsiz planla kullanılır:

- Cloudflare'in ücretsiz planı kullanılır, kart gerekmez.
- Model, Cloudflare Workers AI üzerindeki açık kaynak bir modeldir (varsayılan `@cf/google/gemma-4-26b-a4b-it`).
- Ücretsiz planda günlük bir kullanım hakkı vardır. Hak dolunca istekler hata verir; hesapta kart yoksa ücret çıkmaz.
- Hak dolduğunda uygulama otomatik olarak hazır cevaplara döner.

## Dosyalar

- `src/index.ts`: Firebase oturum doğrulaması, kullanıcı başına gizli sınır (varsayılan: 5 saatte 100 mesaj) ve yapay zekâ çağrısı.
- `src/bilgi.ts`: asistanın uygulama hakkında bildikleri ve davranış kuralları. Uygulama değişirse bu dosyayı güncelleyip yeniden yayınla.
- `wrangler.toml`: ayarlar.
  - `MODEL`: kullanılacak model.
  - `SINIR_MESAJ` ve `SINIR_PENCERE_SAAT`: gizli sınır.
  - Firebase proje kimliği.

## İlk kurulum

1. https://dash.cloudflare.com adresinde ücretsiz hesap aç. Kart bilgisi girme.
2. Bu klasörde aşağıdaki komutları çalıştır:

   ```
   npm install
   npx wrangler login
   ```

   `npx wrangler login` tarayıcıyı açar; açılan sayfada **Allow**'a bas.

3. Mesaj sınırı deposunu oluştur:

   ```
   npx wrangler kv namespace create SINIR
   ```

   Çıktıdaki `id` değerini `wrangler.toml` dosyasındaki `BURAYA_KV_ID` yerine yaz.

4. Yayınla:

   ```
   npx wrangler deploy
   ```

   Çıktıdaki adresin sonuna `/sor` ekle ve bu tam adresi `lib/asistan.dart` dosyasındaki `_sunucuAdresi` değişkeninin `defaultValue` değeri olarak yaz. Ardından uygulamayı yeniden derle.

## Yerelde deneme

```
npx wrangler dev
```

Yapay zekâ isteği yerelde çalıştırılsa bile Cloudflare'e gider ve günlük ücretsiz haktan düşer.

Uygulamayı yerel sunucuya bağlamak için şöyle derle:

```
flutter build apk --debug --target-platform android-x64 --dart-define=ASISTAN_URL=http://10.0.2.2:8787/sor
```

## Davranış

- Oturum açmamış isteklere 401 döner.
- Sınır dolunca kullanıcıya yalnızca "Şu anda size yardımcı olamıyoruz…" mesajı ve destek düğmesi gösterilir. Sınırdan bahsedilmez.
- Yapay zekâ hata verirse (günlük hakkın dolması dahil) uygulama hazır cevaplara döner.
- Canlı logları görmek için `npx wrangler tail` komutunu çalıştır.
