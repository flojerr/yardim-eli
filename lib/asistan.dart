import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'package:http/http.dart' as http;
import 'ayarlar.dart';
import 'destek_ekrani.dart';
import 'gonullu_basvuru.dart';
import 'gorev_kurallari.dart';
import 'hesap_dogrulama.dart';
import 'yasal_metinler.dart';

/// Yardım asistanı. Yazılan sorular asistan sunucusuna (Cloudflare Worker;
/// bkz. asistan_sunucu/) gider. Sunucuya ulaşılamazsa soru, aşağıdaki hazır cevaplarla anahtar
/// kelime eşleştirmesiyle yanıtlanır. Öneri düğmeleri her zaman hazır cevapları kullanır.
/// Çözülemeyen sorunlarda kullanıcı destek talebine yönlendirilir.

/// Asistan sunucusunun adresi. Yayından sonra buraya yazılır; denemede
/// `--dart-define=ASISTAN_URL=http://10.0.2.2:8787/sor` ile değiştirilebilir. Boşsa yalnızca hazır cevaplar kullanılır.
const _sunucuAdresi = String.fromEnvironment('ASISTAN_URL',
    defaultValue: 'https://yardim-eli-asistan.yardimeli.workers.dev/sor');

enum _Islem { gonulluBasvuru, dogrulama, gorevKurallari, kullanimSartlari, aydinlatma, destekTaleplerim }

class _Konu {
  final String baslik;
  final List<String> kelimeler; // eşleşme için; birden çok kelimeli ifadeler daha yüksek puan alır
  final String cevap;
  final List<_Islem> islemler;
  final String destekKonusu; // destek talebine düşerse seçilecek konu
  const _Konu(this.baslik, this.kelimeler, this.cevap,
      {this.islemler = const [], this.destekKonusu = 'Diğer'});
}

const _konular = <_Konu>[
  _Konu(
    'Nasıl yardım çağrısı açarım?',
    ['cagri ac', 'cagri olustur', 'yardim iste', 'ilan', 'talep olustur', 'yardima ihtiyac', 'nasil cagri'],
    'Çağrılar sekmesinin sağ altındaki “Yardım İste” düğmesine dokunun. Kategoriyi seçin, başlık ve açıklama yazın, '
        'adresi “Mevcut konumum” ya da “Haritadan seç” ile belirleyin. İsterseniz fotoğraf ekleyip aciliyeti seçerek '
        '“Çağrıyı Gönder”e dokunun.\n\nÇağrınız önce yönetici onayına gider; onaylanınca ana sayfada yayınlanır ve size bildirim gelir. '
        'Yayınlanmazsa sebebi kartta yazar, düzenleyip yeniden gönderebilirsiniz.\n\n'
        'Mahalle ve cadde herkese görünür; bina no, kat ve telefonunuz yalnızca çağrıyı üstlenen gönüllüye gösterilir.',
  ),
  _Konu(
    'Neden yeni çağrı açamıyorum?',
    ['acamiyorum', 'cagri acamiyorum', '10 dakika', 'on dakika', 'sinir', 'limit', 'cok fazla cagri', 'bekle'],
    'Kötüye kullanımı önlemek için iki sınır vardır:\n\n'
        '• Aynı anda en fazla 3 çözülmemiş çağrınız olabilir. Yeni çağrı için birinin çözülmesini bekleyin ya da gerekmeyen birini iptal edin.\n'
        '• İki çağrı arasında en az 10 dakika olmalıdır.\n\n'
        'Hesabınız onaylı değilse de çağrı açamazsınız; bunun için e-posta adresinizi doğrulayın.',
    islemler: [_Islem.dogrulama],
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Hesabımı nasıl onaylarım?',
    ['hesap onay', 'onayli hesap', 'onaysiz', 'dogrula', 'dogrulama', 'e-posta', 'eposta', 'mail', 'gelmedi', 'baglanti'],
    'Kayıt olduğunuzda e-posta adresinize bir doğrulama bağlantısı gönderilir. Bağlantıya tıkladıktan sonra uygulamada '
        '“Doğruladım” düğmesine dokunmanız yeterlidir.\n\n'
        'E-posta gelmediyse önce gereksiz (spam) klasörünü kontrol edin, ardından doğrulama ekranındaki “Doğrulama bağlantısını tekrar gönder” ile yeni bağlantı isteyin. '
        'Onaysız hesaplar çağrı açamaz, üstlenemez, yorum yapamaz ve yardıma katılamaz.',
    islemler: [_Islem.dogrulama],
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Nasıl gönüllü olurum?',
    ['gonullu ol', 'gonullu olmak', 'basvur', 'basvuru yap', 'gonulluluk'],
    'Profil sekmesindeki “Gönüllü ol” düğmesinden başvuru formunu doldurun. Formda kamerayla çekilen yüz fotoğrafı, '
        'telefon, TC kimlik numarası ve kısa bir tanıtım istenir. Başvurunuz yönetici tarafından incelenir; onaylanınca '
        'çağrı üstlenebilirsiniz. Gönüllü olmak için 18 yaşından büyük olmalısınız.',
    islemler: [_Islem.gonulluBasvuru],
  ),
  _Konu(
    'Gönüllü başvurum ne durumda?',
    ['basvurum', 'basvuru onay', 'basvuru red', 'reddedildi', 'onaylanmadi', 'inceleniyor', 'ne zaman onay'],
    'Başvurunuzun durumunu Profil sekmesinde görebilirsiniz. “İnceleniyor” yazıyorsa yönetici henüz değerlendirmedi. '
        'Reddedildiyse sebebi aynı yerde yazar; bilgilerinizi düzeltip yeniden başvurabilirsiniz. Onaylandığında bildirim alırsınız.',
    islemler: [_Islem.gonulluBasvuru],
  ),
  _Konu(
    'Bir çağrıyı nasıl üstlenirim?',
    ['ustlen', 'cagri al', 'gorev al', 'kabul et', 'cagriyi al'],
    'Onaylı gönüllüyseniz “Bekliyor” durumundaki bir çağrının kartında “Üstlen” düğmesine dokunun. Gönüllü Görev '
        'Kuralları açılır; kuralları okuyup onay kutusunu işaretledikten sonra “Kabul ediyorum” ile görevi alırsınız. '
        'Bundan sonra çağrı sahibinin telefonunu ve tam adresini görebilirsiniz.',
    islemler: [_Islem.gorevKurallari],
  ),
  _Konu(
    '24 saat kuralı nedir?',
    ['24 saat', 'yirmi dort', 'sure', 'gorev suresi', 'fesih', 'feshedildi', 'kalan sure', 'sure doldu', 'ek sure', 'uzat'],
    'Üstlendiğiniz bir görevi 24 saat içinde tamamlayıp onaya göndermeniz ya da bırakmanız gerekir. Kalan süre çağrı '
        'kartında görünür; son 3 saatte kırmızıya döner.\n\n'
        'Süre dolduğunda görev hâlâ tamamlanmamışsa gönüllülüğünüz feshedilir ve fesih kaydı tutulur. Çağrı başka gönüllüler '
        'için yeniden açılır. Yeniden gönüllü olmak için tekrar başvurabilirsiniz.\n\n'
        'Süre yetmeyecekse, süre dolmadan karttaki "Ek süre iste" düğmesiyle destek talebi açabilirsiniz. Yönetici uygun '
        'görürse ek süre verir; yeni son teslim zamanı kartta görünür ve size bildirim gelir.',
    islemler: [_Islem.gorevKurallari],
  ),
  _Konu(
    'Üstlendiğim çağrıyı nasıl bırakırım?',
    ['birak', 'vazgec', 'yapamayacagim', 'gorevi birak', 'ceza', 'eksi 10'],
    'Çağrı kartındaki “Çağrıyı bırak” düğmesine dokunun. Bırakılan çağrı yeniden bekleme listesine düşer ve puanınızdan 10 puan '
        'düşülür. Üçüncü bırakmada gönüllülüğünüz feshedilir. Görevi yapamayacaksanız 24 saati beklemeden erkenden bırakmanız önerilir.',
    islemler: [_Islem.gorevKurallari],
  ),
  _Konu(
    'Görevi nasıl tamamlarım?',
    ['bitir', 'tamamla', 'tamamladim', 'fotograf', 'kanit', 'onaya gonder', 'is bitti'],
    'İş bitince çağrı kartındaki “Çağrıyı bitir” düğmesine dokunun, yapılan işin fotoğrafını çekin ve kısa bir açıklama '
        'yazıp “Çağrıyı bitir ve onaya gönder”e dokunun. Görev yönetici onayına gider; onaylanınca puanınız hesabınıza eklenir. Fotoğrafsız görevler onaylanmaz.\n\n'
        'Yönetici düzeltme isterse kartta notunu görürsünüz ve size yeniden 24 saat verilir.',
  ),
  _Konu(
    'Puan nasıl kazanılır?',
    ['puan', 'siralama', 'ekstra puan', 'kac puan', 'lider'],
    'Onaylanan her görev için temel 10 puan verilir. Yönetici; dürüstlük, düzen, hız, güler yüz ve ekstra emek için ek '
        'puan ekleyebilir. Yardıma açık çağrılarda yardımcı olarak katılıp onay alırsanız 5 puan kazanırsınız. '
        'Bırakılan her görev 10 puan düşürür. Puan sıralamasını Sıralama sekmesinde görebilirsiniz.',
  ),
  _Konu(
    'Yardıma açık çağrı ve “Yardım et” nedir?',
    ['yardim et', 'yardima acik', 'ekip', 'katil', 'destek ver', 'yardimci'],
    'Çağrıyı üstlenen gönüllü, tek başına yapamayacağı işlerde çağrıyı “yardıma açık” olarak işaretleyebilir. Onaylı '
        'kullanıcılar bu çağrılarda “Yardım et” ile katılır; gönüllüyle telefon numaraları karşılıklı görünür.\n\n'
        'Çağrı çözüldükten sonra “Yardımımı doğrula” ile fotoğraf ve açıklama gönderirsiniz; yönetici onaylarsa 5 puan alırsınız. '
        'Destek verdiğiniz çağrıları Profil sekmesinde görebilirsiniz.',
    islemler: [_Islem.gorevKurallari],
  ),
  _Konu(
    'Çağrımı nasıl iptal ederim?',
    ['iptal', 'cagrimi sil', 'cagri sil', 'geri al', 'artik gerek yok'],
    'Çağrınızın kartındaki “İptal et” düğmesine dokunun. Yalnızca “Bekliyor” ve “İlgileniliyor” durumundaki çağrılar '
        'iptal edilebilir. İptal edilen çağrı, yorumları ve takipleri kalıcı olarak silinir; üstlenen gönüllüye bildirim gider.',
  ),
  _Konu(
    'Çağrımı nasıl düzenlerim?',
    ['duzenle', 'degistir', 'guncelle', 'yanlis yazdim', 'adresi degistir', 'baslik degistir'],
    'Çağrınızın kartındaki “Düzenle” düğmesine dokunun; başlık, açıklama, kategori, adres, fotoğraf ve aciliyeti '
        'değiştirebilirsiniz. Düzenleme yalnızca çağrı “Bekliyor” durumundayken yapılabilir. Bir gönüllü çağrıyı '
        'üstlendikten sonra çağrı kilitlenir ve artık düzenlenemez.',
  ),
  _Konu(
    'Telefonum ve adresim kimlere görünür?',
    ['telefon', 'numara', 'adres', 'gizlilik', 'kim gorur', 'gorunur', 'kisisel veri', 'kvkk'],
    'Telefon numaranız ve tam adresiniz yalnızca yöneticiye ve çağrınızı üstlenen gönüllüye gösterilir. Diğer '
        'kullanıcılar yalnızca mahalle ve cadde bilgisini görür. Soyadınızı gizlemeyi seçerseniz başkaları yalnızca baş harfini görür. '
        'Ayrıntılar Aydınlatma Metni’nde yer alır.',
    islemler: [_Islem.aydinlatma],
  ),
  _Konu(
    'Profil bilgilerimi nasıl değiştiririm?',
    ['profil', 'ad degistir', 'isim', 'soyad', 'soyadimi gizle', 'avatar', 'profil fotografi', 'telefon degistir'],
    'Profil sekmesinde “Profili düzenle”ye dokunun. Buradan profil fotoğrafınızı, telefonunuzu ve soyadınızın '
        'görünürlüğünü değiştirebilirsiniz. Adınızı değiştirmeniz gerekiyorsa destek talebi açın.',
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Şifremi unuttum',
    ['sifre', 'parola', 'sifremi unuttum', 'giris yapamiyorum', 'giremiyorum'],
    'Giriş ekranındaki “Şifremi unuttum” bağlantısına dokunup e-posta adresinizi yazın. Şifre yenileme bağlantısı '
        'e-postanıza gönderilir; gereksiz (spam) klasörünü de kontrol edin. Güvenliğiniz için şifrenizi kimseyle, '
        'destek ekibiyle de paylaşmayın.',
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Bildirimler nasıl çalışır?',
    ['bildirim', 'haber', 'uyari gelmiyor', 'bildirim gelmiyor', 'zil'],
    'Bildirimler uygulama içindedir: sağ üstteki zil simgesinde toplanır. Uygulama açıkken yeni bildirim ekranın altında '
        'kısa bir uyarı olarak da görünür. Bu uyarıları Ayarlar > “Uygulama içi bildirimler” ile açıp kapatabilirsiniz.',
  ),
  _Konu(
    'Konum veya harita çalışmıyor',
    ['konum', 'harita', 'gps', 'yer bulunamadi', 'adres bulunamadi', 'konum izni'],
    '“Mevcut konumum” için telefonunuzun konum servisinin açık olması ve uygulamaya konum izni verilmesi gerekir. '
        'Konum bulunamazsa “Haritadan seç” ile haritada yeri işaretleyebilir ya da arama kutusuna adres yazabilirsiniz. '
        'Harita yüklenmiyorsa internet bağlantınızı kontrol edin.',
    destekKonusu: 'Hata bildirimi',
  ),
  _Konu(
    'Uyarı aldım veya hesabım kısıtlandı',
    ['uyari aldim', 'yasak', 'yasaklandim', 'engellendim', 'kisitlandi', 'banlandim'],
    'Kurallara aykırı davranışlarda yönetici uyarı verebilir; tekrarlanırsa hesap gönüllülükten ya da uygulamadan '
        'yasaklanabilir. Uyarı sayınızı Profil sekmesinde görebilirsiniz. Bir hata olduğunu düşünüyorsanız destek talebi açın; '
        'yasaklı hesaplar da yasak ekranından talep açabilir.',
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Bir kullanıcıyı veya çağrıyı nasıl bildiririm?',
    ['sikayet', 'rapor', 'bildir', 'taciz', 'hakaret', 'sahte', 'dolandirici', 'uygunsuz'],
    'Çağrı kartındaki bayrak simgesiyle çağrıyı, yorumun yanındaki menüyle yorumu, profil sayfasındaki bayrakla '
        'kullanıcıyı bildirebilirsiniz. Bildirimler yönetici tarafından incelenir. Can güvenliğiniz tehlikedeyse önce 112’yi arayın.',
  ),
  _Konu(
    'Hesabımı nasıl silerim?',
    ['hesabimi sil', 'hesap sil', 'hesabi kapat', 'uyeligi sil', 'verilerimi sil'],
    'Hesap silme talepleri destek ekibi tarafından işleme alınır. Destek talebi açarak hesabınızın silinmesini isteyebilirsiniz. '
        'KVKK kapsamındaki haklarınız Aydınlatma Metni’nde yer alır.',
    islemler: [_Islem.aydinlatma],
    destekKonusu: 'Hesap sorunu',
  ),
  _Konu(
    'Acil bir durum var',
    ['acil', '112', 'tehlike', 'kaza oldu', 'kaza gecir', 'kaza yap', 'yangin', 'yarali', 'saglik'],
    'Can veya mal güvenliğini tehdit eden acil durumlarda lütfen hemen 112 Acil Çağrı Merkezi’ni arayın. Yardım Eli bir acil '
        'müdahale servisi değildir; çağrılar gönüllüler tarafından uygun oldukları zaman üstlenilir.',
  ),
];

const _oneriler = [0, 2, 3, 6, 9, 14];

/// Türkçe karakterleri sadeleştirir, küçük harfe çevirir (eşleşme için)
String _sade(String s) {
  const harita = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'İ': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};
  final b = StringBuffer();
  for (final r in s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().split('')) {
    b.write(harita[r] ?? r);
  }
  return b.toString().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Soruya en uygun konuları puanıyla döndürür (büyükten küçüğe)
List<(int, int)> _eslestir(String soru) {
  final s = ' ${_sade(soru)} ';
  final sonuc = <(int, int)>[];
  for (var i = 0; i < _konular.length; i++) {
    var puan = 0;
    for (final k in _konular[i].kelimeler) {
      // Kelime başında eşleşme: "basvur" -> "basvurum" da yakalanır
      if (s.contains(' ${_sade(k)}')) puan += k.split(' ').length * 2;
    }
    if (puan > 0) sonuc.add((i, puan));
  }
  sonuc.sort((a, b) => b.$2.compareTo(a.$2));
  return sonuc;
}

class _Mesaj {
  final bool benim;
  final String metin;
  final List<_Islem> islemler; // cevabın altındaki ekran düğmeleri
  final List<int> oneriler; // altında gösterilecek soru önerileri
  final bool geriBildirim; // "işinize yaradı mı?" sorusu
  final bool destekTeklifi; // destek talebi düğmesi
  final bool sunucuya; // sunucuya gönderilen konuşma geçmişine dahil mi
  _Mesaj(this.benim, this.metin,
      {this.islemler = const [],
      this.oneriler = const [],
      this.geriBildirim = false,
      this.destekTeklifi = false,
      this.sunucuya = true});
}

const _islemKodlari = {
  'gonullu_basvuru': _Islem.gonulluBasvuru,
  'dogrulama': _Islem.dogrulama,
  'gorev_kurallari': _Islem.gorevKurallari,
  'kullanim_sartlari': _Islem.kullanimSartlari,
  'aydinlatma': _Islem.aydinlatma,
  'destek_taleplerim': _Islem.destekTaleplerim,
};

/// Sunucunun cevabı; null ise sunucuya ulaşılamadı (hazır cevaplara dönülür)
class _SunucuCevabi {
  final String cevap;
  final bool destek;
  final String destekKonusu;
  final _Islem? islem;
  _SunucuCevabi(this.cevap, this.destek, this.destekKonusu, this.islem);
}

class AsistanEkrani extends StatefulWidget {
  const AsistanEkrani({super.key});

  @override
  State<AsistanEkrani> createState() => _AsistanEkraniState();
}

class _AsistanEkraniState extends State<AsistanEkrani> {
  final _metin = TextEditingController();
  final _kaydir = ScrollController();
  final _mesajlar = <_Mesaj>[];
  final _sorular = <String>[]; // kullanıcının yazdıkları (destek talebine aktarılır)
  String? _destekKonusu;
  int _anlasilamayan = 0;
  bool _bekliyor = false; // sunucu cevabı bekleniyor
  Map<String, dynamic>? _baglam; // rol, hesap onayı, ad (sunucuya bağlam olarak)

  @override
  void initState() {
    super.initState();
    _mesajlar.add(_Mesaj(false,
        'Merhaba, ben Yardım Eli asistanı. Uygulamayla ilgili sorularınızı yanıtlayabilirim. '
        'Aşağıdaki konulardan birini seçebilir ya da sorunuzu yazabilirsiniz.',
        oneriler: _oneriler,
        sunucuya: false));
    _baglamYukle();
  }

  Future<void> _baglamYukle() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final k = (await FirebaseFirestore.instance.collection('users').doc(uid).get().timeout(const Duration(seconds: 8)))
              .data() ??
          {};
      _baglam = {
        'rol': (k['rol'] ?? 'ihbarci').toString(),
        'hesapOnayli': k['hesapOnayli'] != false,
        'ad': (k['ad'] ?? '').toString().split(' ').first,
      };
    } catch (_) {}
  }

  @override
  void dispose() {
    _metin.dispose();
    _kaydir.dispose();
    super.dispose();
  }

  void _ekle(_Mesaj m) {
    setState(() => _mesajlar.add(m));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_kaydir.hasClients) {
        _kaydir.animateTo(_kaydir.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _konuCevapla(int i, {String? soru, bool kullaniciMesajiEkle = true}) {
    final k = _konular[i];
    if (kullaniciMesajiEkle) _ekle(_Mesaj(true, soru ?? k.baslik));
    _sorular.add(soru ?? k.baslik);
    _destekKonusu = k.destekKonusu;
    _anlasilamayan = 0;
    _ekle(_Mesaj(false, k.cevap, islemler: k.islemler, geriBildirim: true));
  }

  /// Son konuşmayı sunucuya gönderir; ulaşılamazsa null döner
  Future<_SunucuCevabi?> _sunucuyaSor() async {
    if (_sunucuAdresi.isEmpty) return null;
    final kullanici = FirebaseAuth.instance.currentUser;
    if (kullanici == null) return null;
    try {
      final jeton = await kullanici.getIdToken().timeout(const Duration(seconds: 10));
      final gecmis = _mesajlar
          .where((m) => m.sunucuya)
          .map((m) => {'rol': m.benim ? 'kullanici' : 'asistan', 'metin': m.metin})
          .toList();
      final son = gecmis.length > 12 ? gecmis.sublist(gecmis.length - 12) : gecmis;
      final yanit = await http
          .post(Uri.parse(_sunucuAdresi),
              headers: {'content-type': 'application/json', 'authorization': 'Bearer $jeton'},
              body: jsonEncode({'mesajlar': son, 'baglam': ?_baglam}))
          .timeout(const Duration(seconds: 30));
      if (yanit.statusCode != 200) return null;
      final v = jsonDecode(utf8.decode(yanit.bodyBytes)) as Map<String, dynamic>;
      final cevap = (v['cevap'] ?? '').toString().trim();
      if (cevap.isEmpty) return null;
      return _SunucuCevabi(cevap, v['destek'] == true, (v['destekKonusu'] ?? 'Diğer').toString(),
          _islemKodlari[v['islem']]);
    } catch (_) {
      return null;
    }
  }

  Future<void> _sor() async {
    final soru = _metin.text.trim();
    if (soru.isEmpty || _bekliyor) return;
    _metin.clear();
    Ses.tik();
    _ekle(_Mesaj(true, soru));

    if (_sunucuAdresi.isNotEmpty) {
      setState(() => _bekliyor = true);
      final c = await _sunucuyaSor();
      if (!mounted) return;
      setState(() => _bekliyor = false);
      if (c != null) {
        _sorular.add(soru);
        _destekKonusu = c.destekKonusu;
        _ekle(_Mesaj(false, c.cevap, islemler: [?c.islem], destekTeklifi: c.destek));
        return;
      }
    }
    _hazirCevapla(soru);
  }

  /// Sunucu yoksa ya da ulaşılamazsa: anahtar kelimeyle hazır cevap
  void _hazirCevapla(String soru) {
    final sade = _sade(soru);

    if (RegExp(r'^(merhaba|selam|selamlar|iyi gunler|gunaydin|hey|slm|mrb)\b').hasMatch(sade) && sade.split(' ').length <= 3) {
      _ekle(_Mesaj(false, 'Merhaba, size nasıl yardımcı olabilirim?', oneriler: _oneriler));
      return;
    }
    if (RegExp(r'\b(nasilsin|nasilsiniz|naber|ne haber|iyi misin|nasil gidiyor|ne yapiyorsun)').hasMatch(sade)) {
      _ekle(_Mesaj(false, 'İyiyim, teşekkür ederim! Size nasıl yardımcı olabilirim? Bir sorununuz ya da sorunuz varsa yazabilirsiniz.',
          oneriler: _oneriler));
      return;
    }
    if (RegExp(r'\b(kimsin|adin ne|ne yapabilirsin|neler yapabilirsin)').hasMatch(sade)) {
      _ekle(_Mesaj(false,
          'Ben Yardım Eli asistanıyım. Çağrı açma, gönüllülük, görev kuralları, puanlar ve hesabınızla ilgili '
          'sorularınızı yanıtlayabilirim; çözemediğim konularda sizi destek ekibine yönlendiririm.',
          oneriler: _oneriler));
      return;
    }
    if (RegExp(r'\b(tesekkur|sagol|sag ol|eyvallah|tamamdir|cozuldu)').hasMatch(sade)) {
      _ekle(_Mesaj(false, 'Rica ederim. Başka bir sorunuz olursa buradayım.'));
      return;
    }
    if (RegExp(r'\b(canli destek|temsilci|yetkili|insanla|musteri hizmetleri|destek ekibi|destek talebi)').hasMatch(sade)) {
      _ekle(_Mesaj(false, 'Sizi destek ekibimize yönlendirebilirim. Destek talebi açarak sorununuzu yazabilirsiniz; '
          'yanıtı Ayarlar > Destek talepleri bölümünden takip edersiniz.', destekTeklifi: true));
      return;
    }

    final eslesme = _eslestir(soru);
    if (eslesme.isEmpty) {
      _sorular.add(soru);
      _destekKonusu = null;
      _anlasilamayan++;
      _ekle(_Mesaj(
        false,
        _anlasilamayan >= 2
            ? 'Üzgünüm, bu konuda size yardımcı olamadım. Sorununuzu destek ekibimize iletebilirsiniz.'
            : 'Sorunuzu tam anlayamadım. Farklı kelimelerle yazabilir ya da aşağıdaki konulardan birini seçebilirsiniz.',
        oneriler: _anlasilamayan >= 2 ? const [] : _oneriler,
        destekTeklifi: _anlasilamayan >= 2,
      ));
      return;
    }
    _konuCevapla(eslesme.first.$1, soru: soru, kullaniciMesajiEkle: false);
    // Yakın puanlı başka konular varsa öner
    final digerleri = eslesme.skip(1).where((e) => e.$2 >= eslesme.first.$2 - 2).take(2).map((e) => e.$1).toList();
    if (digerleri.isNotEmpty) _ekle(_Mesaj(false, 'Şunlardan birini mi soruyordunuz?', oneriler: digerleri));
  }

  void _geriBildirim(bool isineYaradi) {
    Ses.tik();
    if (isineYaradi) {
      _ekle(_Mesaj(true, 'Evet, sorunum çözüldü'));
      _ekle(_Mesaj(false, 'Yardımcı olabildiğime sevindim. Başka bir sorunuz var mı?', oneriler: _oneriler));
    } else {
      _ekle(_Mesaj(true, 'Hayır, sorunum devam ediyor'));
      _ekle(_Mesaj(false,
          'Bunun için üzgünüm. Sorununuzu destek ekibimize iletebilirim; yazdıklarınız talebe otomatik eklenir.',
          destekTeklifi: true));
    }
  }

  Future<void> _destekAc() async {
    final son = _sorular.length > 3 ? _sorular.sublist(_sorular.length - 3) : _sorular;
    final mesaj = son.isEmpty ? null : 'Asistana yazdıklarım:\n${son.map((q) => '• $q').join('\n')}\n\n';
    final gonderildi = await destekTalebiAc(context, konu: _destekKonusu, mesaj: mesaj);
    if (!mounted || !gonderildi) return;
    _ekle(_Mesaj(false,
        'Destek talebiniz oluşturuldu. Yanıt geldiğinde bildirim alacaksınız; talebinizi Ayarlar > Destek talepleri bölümünden takip edebilirsiniz.'));
  }

  void _islem(_Islem i) {
    Ses.tik();
    switch (i) {
      case _Islem.gonulluBasvuru:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const GonulluBasvuru()));
      case _Islem.dogrulama:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const DogrulamaEkrani()));
      case _Islem.gorevKurallari:
        gorevKurallariniGoster(context);
      case _Islem.kullanimSartlari:
        metinGoster(context, 'Kullanım şartları', kullanimSartlari);
      case _Islem.aydinlatma:
        metinGoster(context, 'Aydınlatma metni', aydinlatmaMetni);
      case _Islem.destekTaleplerim:
        Navigator.push(context, MaterialPageRoute(builder: (_) => const DestekEkrani()));
    }
  }

  static const _islemAdlari = {
    _Islem.gonulluBasvuru: ('Gönüllü başvurusu', Icons.how_to_reg),
    _Islem.dogrulama: ('Hesabımı doğrula', Icons.mark_email_read_outlined),
    _Islem.gorevKurallari: ('Görev kuralları', Icons.rule_outlined),
    _Islem.kullanimSartlari: ('Kullanım şartları', Icons.description_outlined),
    _Islem.aydinlatma: ('Aydınlatma metni', Icons.privacy_tip_outlined),
    _Islem.destekTaleplerim: ('Destek taleplerim', Icons.inbox_outlined),
  };

  Widget _yaziyor(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Row(children: [
      CircleAvatar(radius: 16, backgroundColor: tema.primary, child: Icon(Icons.support_agent, size: 18, color: tema.onPrimary)),
      const SizedBox(width: 8),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: tema.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
        child: YaziyorNoktalari(renk: tema.primary),
      ),
    ]);
  }

  Widget _balon(BuildContext context, _Mesaj m, bool son) {
    final tema = Theme.of(context).colorScheme;
    final balon = Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
      decoration: BoxDecoration(
        color: m.benim ? tema.primaryContainer : tema.surfaceContainerHighest,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(m.benim ? 16 : 4),
          bottomRight: Radius.circular(m.benim ? 4 : 16),
        ),
      ),
      child: Text(m.metin, style: TextStyle(color: m.benim ? tema.onPrimaryContainer : tema.onSurface, height: 1.35)),
    );
    if (m.benim) return Align(alignment: Alignment.centerRight, child: balon);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        CircleAvatar(
            radius: 16,
            backgroundColor: tema.primary,
            child: Icon(Icons.support_agent, size: 18, color: tema.onPrimary)),
        const SizedBox(width: 8),
        Flexible(child: balon),
      ]),
      Padding(
        padding: const EdgeInsets.only(left: 40),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in m.islemler)
            OutlinedButton.icon(
              icon: Icon(_islemAdlari[i]!.$2, size: 18),
              label: Text(_islemAdlari[i]!.$1),
              onPressed: () => _islem(i),
            ),
          // Öneri ve geri bildirim düğmeleri yalnızca son mesajlarda etkin
          for (final o in m.oneriler)
            ActionChip(label: Text(_konular[o].baslik), onPressed: son ? () => _konuCevapla(o) : null),
          if (m.geriBildirim && son) ...[
            const SizedBox(width: double.infinity, child: Text('Bu yanıt işinize yaradı mı?', style: TextStyle(fontSize: 13))),
            FilledButton.tonalIcon(
                icon: const Icon(Icons.thumb_up_alt_outlined, size: 18),
                label: const Text('Evet'),
                onPressed: () => _geriBildirim(true)),
            OutlinedButton.icon(
                icon: const Icon(Icons.thumb_down_alt_outlined, size: 18),
                label: const Text('Hayır'),
                onPressed: () => _geriBildirim(false)),
          ],
          if (m.destekTeklifi)
            FilledButton.icon(
                icon: const Icon(Icons.support_agent, size: 18),
                label: const Text('Destek talebi aç'),
                onPressed: _destekAc),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    // Son asistan mesajları (kullanıcı yeni bir şey yazana kadar) etkin kalır
    final sonKullanici = _mesajlar.lastIndexWhere((m) => m.benim);
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.support_agent),
          SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Yardım Asistanı'),
            Text('7/24 çevrimiçi', style: TextStyle(fontSize: 12)),
          ]),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.inbox_outlined),
            tooltip: 'Destek taleplerim',
            onPressed: () => _islem(_Islem.destekTaleplerim),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView.builder(
            controller: _kaydir,
            padding: const EdgeInsets.all(12),
            itemCount: _mesajlar.length + (_bekliyor ? 1 : 0),
            itemBuilder: (context, i) =>
                i == _mesajlar.length
                    ? Belir(child: _yaziyor(context))
                    : Belir(
                        key: ObjectKey(_mesajlar[i]),
                        kayma: Offset(_mesajlar[i].benim ? 0.15 : -0.15, 0.1),
                        sure: const Duration(milliseconds: 320),
                        child: _balon(context, _mesajlar[i], i > sonKullanici && !_bekliyor)),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: tema.outlineVariant))),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _metin,
                  maxLength: 200,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sor(),
                  decoration: const InputDecoration(
                      hintText: 'Sorunuzu yazın…', border: OutlineInputBorder(), counterText: '', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _bekliyor ? null : _sor, icon: const Icon(Icons.send), tooltip: 'Gönder'),
            ]),
          ),
        ),
      ]),
    );
  }
}
