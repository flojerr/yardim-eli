import 'package:flutter/material.dart';

const kullanimSartlari = '''YARDIM ELİ KULLANIM ŞARTLARI

Madde 1 – Amaç ve kapsam
Yardım Eli, yardıma ihtiyacı olan kişileri yönetici tarafından onaylanmış gönüllülerle buluşturan, ticari amaç taşımayan bir dayanışma uygulamasıdır. Bu şartlar, uygulamayı kullanan herkes için geçerlidir.

Madde 2 – Hesap
Kullanıcılar kayıt sırasında doğru ve güncel bilgi vermekle yükümlüdür. Çağrı açabilmek, çağrı üstlenebilmek, yorum yapabilmek ve yardıma katılabilmek için hesabın e-posta doğrulamasıyla ya da yönetici tarafından onaylanmış olması gerekir.

Madde 3 – Çağrı açma
Aynı anda en fazla 3 çözülmemiş çağrı açılabilir. İki çağrı arasında en az 10 dakika bulunmalıdır. Gerçeğe aykırı, yanıltıcı veya kötü niyetli çağrı açmak yasaktır.

Madde 4 – Gönüllüler
Gönüllüler, yönetici onayından sonra çağrı üstlenebilir ve Gönüllü Görev Kuralları’na uymakla yükümlüdür. Üstlenilen görev 24 saat içinde tamamlanıp onaya gönderilmeli ya da bırakılmalıdır. Bu süre içinde tamamlanmayan veya bırakılmayan görevlerde gönüllülük feshedilir ve fesih kaydı tutulur. Görevi bırakan gönüllünün puanından 10 puan düşülür; üçüncü bırakmada gönüllülük feshedilir.

Madde 5 – Belgelendirme
Tamamlanan görevler ve yardımlar fotoğraf ile belgelenir. Fotoğrafsız görevler onaylanmaz ve puan verilmez. Puanlar yönetici onayıyla verilir.

Madde 6 – Yasaklı davranışlar
Taciz, hakaret, tehdit, yasa dışı içerik paylaşımı, başkasına ait fotoğraf veya kimlik bilgisinin kullanılması ve hizmet karşılığında menfaat talep edilmesi yasaktır. İhlal hâlinde kullanıcı uyarılabilir, hesabı kısıtlanabilir, gönüllülükten veya uygulamadan yasaklanabilir.

Madde 7 – Sorumluluk
Yardım Eli, kullanıcılar arasında aracılık eder; yapılan işin niteliğinden ve kullanıcıların birbirine karşı davranışlarından sorumlu değildir. Gönüllülerin onaylanması bir güvenlik garantisi değildir. Her kullanıcı kendi güvenliğinden sorumludur. Acil durumlarda 112 aranmalıdır.

Madde 8 – İçerik
Kullanıcının yüklediği fotoğraf ve metinler kullanıcıya aittir. Kullanıcı, bu içeriklerin hizmetin yürütülmesi amacıyla uygulamada gösterilmesine izin verir.

Madde 9 – Üçüncü taraf hizmetler
• Harita verileri © OpenStreetMap katkıda bulunanlarına aittir ve ODbL lisansı ile sunulur.
• Yol tarifi için cihazdaki Google Maps uygulaması açılır ve kendi kullanım şartlarına tabidir.
• Kimlik doğrulama ve veri saklama Google Firebase hizmetleriyle yapılır.
• Uygulamada kullanılan açık kaynak yazılımların lisansları “Açık kaynak lisansları” bölümünde yer alır.

Madde 10 – Değişiklikler
Bu şartlar güncellenebilir. Güncel metin uygulama içinde yayınlanır ve yayımlandığı tarihte yürürlüğe girer.''';

const aydinlatmaMetni = '''KİŞİSEL VERİLERİN İŞLENMESİNE İLİŞKİN AYDINLATMA METNİ

6698 sayılı Kişisel Verilerin Korunması Kanunu’nun (KVKK) 10. maddesi kapsamında bilgilendirme:

Veri sorumlusu
Yardım Eli (Arda Durak). Başvurular uygulama içindeki Ayarlar > Destek bölümünden yapılır.

İşlenen veriler
Ad, soyad, telefon numarası, e-posta adresi, şifre (Firebase Authentication tarafından şifrelenmiş olarak saklanır), soyad gizleme tercihi, çağrı açarken eklenen konum, adres ve fotoğraflar, çağrılara ilişkin yazışma ve değerlendirmeler, görev kabul ve tamamlama kayıtları.

İşleme amaçları
Hesabın oluşturulması ve yönetilmesi, yardım çağrılarının açılması ve gönüllülerle eşleştirilmesi, görevlerin takibi, güvenliğin sağlanması, gerçeğe aykırı veya uygunsuz içeriğin denetlenmesi ve bildirimlerin yapılması.

Hukuki sebep
Açık rızanız, sözleşmenin kurulması ve ifası ile veri sorumlusunun meşru menfaati.

Aktarım
Veriler, hizmetin sunulması için Google Firebase altyapısında saklanır; bu sunucular yurt dışında bulunabilir. Telefon numaranız yalnızca yönetici ile çağrıda eşleştiğiniz kişi tarafından görülür. Soyadınızı gizlemeyi seçerseniz diğer kullanıcılar yalnızca baş harfini görür.

Saklama süresi
Hesabınız silinene kadar. Güvenlik amacıyla tutulan uyarı ve fesih kayıtları, kötüye kullanımın önlenmesi için hesap silindikten sonra da saklanabilir.

Haklarınız
KVKK’nın 11. maddesi uyarınca verilerinizin işlenip işlenmediğini öğrenme, bilgi talep etme, düzeltme, silme ve itiraz etme haklarına sahipsiniz. Taleplerinizi uygulama içindeki Destek bölümünden iletebilirsiniz.''';

const gonulluAydinlatma = '''GÖNÜLLÜ BAŞVURUSU AYDINLATMA METNİ VE AÇIK RIZA

6698 sayılı KVKK’nın 10. maddesi kapsamında bilgilendirme:

Bu bilgiler neden istenir?
Gönüllüler, yardıma ihtiyacı olan kişilerin bulunduğu yere gidebildiği için güvenlik amacıyla yönetici tarafından tanınır ve onaylanır.

İşlenen veriler
• Başvuru sırasında kamerayla çekilen yüz fotoğrafınız (başkasına ait fotoğraf kullanılmasını önlemek için galeriden fotoğraf kabul edilmez)
• Telefon numaranız
• TC kimlik numaranız
• Kamerayla çekilen kimlik kartınızın ön yüz fotoğrafı
• Yaş, cinsiyet, eğitim durumu ve meslek bilgileriniz
• Müsaitlik durumunuz, ilgi alanlarınız, araç sahipliği ve gönüllülük deneyiminiz
• Kendinizi tanıttığınız metin
• Üstlendiğiniz görevlere ilişkin kabul, tamamlama, bırakma ve fesih kayıtları

Kimler görür?
Bu bilgilerin tamamını yalnızca yönetici görür. Çağrıda eşleştiğiniz kişi yalnızca telefon numaranızı ve görünen adınızı görür.

Yüz fotoğrafı nasıl kullanılır?
Fotoğraf yalnızca yöneticinin kişiyi gözle doğrulaması için kullanılır. Yüz tanıma veya biyometrik eşleştirme yapılmaz.

Kimlik kartı fotoğrafı nasıl kullanılır?
Yönetici, kimlik kartındaki ad, soyad, TC kimlik numarası ve fotoğrafı başvurudaki bilgilerle gözle karşılaştırır. Kimlik kartı fotoğrafı, başvuru onaylandığında, reddedildiğinde veya yasaklandığında silinir; yalnızca kontrolün yapıldığı tarih saklanır.

Saklama süresi
Başvuru sonuçlanana ve gönüllülüğünüz sürdüğü müddetçe saklanır. Başvurunuz reddedilirse veya gönüllülükten ayrılırsanız silinmesini talep edebilirsiniz. Güvenlik sebebiyle yasaklanan başvuranların hesap kimliği ile fesih kayıtları, yeniden başvuruyu değerlendirmek amacıyla saklanabilir.

Aktarım
Veriler Google Firebase altyapısında saklanır; sunucular yurt dışında bulunabilir.

Haklarınız
KVKK’nın 11. maddesi uyarınca bilgi talep etme, düzeltme, silme ve itiraz etme haklarına sahipsiniz. Taleplerinizi uygulama içindeki Destek bölümünden iletebilirsiniz.

Yukarıdaki bilgilerin gönüllü doğrulaması amacıyla işlenmesine açık rıza veriyorum.''';

Future<void> metinGoster(BuildContext context, String baslik, String metin) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(baslik),
      content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: Text(metin))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))],
    ),
  );
}
