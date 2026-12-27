import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'animasyonlar.dart';

/// Ağ işlemlerinde beklenecek en uzun süre. İnternet yokken butonların dönüp kalmaması için.
const agSuresi = Duration(seconds: 15);

/// Hata nesnesini kullanıcıya gösterilecek kısa Türkçe metne çevirir.
String hataMetni(Object e) {
  if (e is TimeoutException) return 'bağlantı zaman aşımına uğradı, internetini kontrol edip tekrar dene.';
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return 'bu işlem için yetkin yok.';
      case 'unavailable':
      case 'network-request-failed':
        return 'sunucuya ulaşılamadı, internetini kontrol et.';
      case 'not-found':
        return 'kayıt bulunamadı, silinmiş olabilir.';
    }
    return e.message ?? e.code;
  }
  return e.toString();
}

const kategoriler = [
  'Yaşlı / engelli yardımı',
  'Yaralı hayvan',
  'Çevre ve temizlik',
  'Eşya / gıda ihtiyacı',
  'Diğer',
];

const durumlar = {
  'bekliyor': 'Bekliyor',
  'ilgileniliyor': 'İlgileniliyor',
  'onay_bekliyor': 'Onay bekliyor',
  'cozuldu': 'Çözüldü',
};

/// Herkese görünen (yayındaki) çağrı durumları. Yeni çağrı 'inceleme' durumunda açılır,
/// yönetici yayınlayınca 'bekliyor' olur; reddederse 'yayin_red' olur. Bu ikisini sadece sahibi görür.
const yayindakiDurumlar = ['bekliyor', 'ilgileniliyor', 'onay_bekliyor', 'cozuldu'];

String durumAdi(String d) => const {
      ...durumlar,
      'inceleme': 'Yayın onayı bekliyor',
      'yayin_red': 'Yayınlanmadı',
    }[d] ??
    d;

Color durumRengi(String? d) {
  switch (d) {
    case 'ilgileniliyor':
      return Colors.blue.shade700;
    case 'onay_bekliyor':
      return Colors.purple.shade400;
    case 'cozuldu':
      return Colors.green.shade700;
    case 'inceleme':
      return Colors.blueGrey.shade500;
    case 'yayin_red':
      return Colors.red.shade700;
    default:
      return Colors.orange.shade800;
  }
}

IconData kategoriIkonu(String? k) {
  const ikonlar = [Icons.elderly, Icons.pets, Icons.eco, Icons.shopping_basket];
  final i = kategoriler.indexOf(k ?? '');
  return i >= 0 && i < ikonlar.length ? ikonlar[i] : Icons.volunteer_activism;
}

String tarihYaz(dynamic z) {
  if (z is! Timestamp) return '';
  final d = z.toDate();
  String iki(int n) => n.toString().padLeft(2, '0');
  return '${iki(d.day)}.${iki(d.month)}.${d.year}';
}

class BosEkran extends StatelessWidget {
  final IconData ikon;
  final String baslik;
  final String? aciklama;
  const BosEkran({super.key, required this.ikon, required this.baslik, this.aciklama});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Suzulen(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: tema.primaryContainer, shape: BoxShape.circle),
                child: Icon(ikon, size: 40, color: tema.onPrimaryContainer),
              ),
            ),
            const SizedBox(height: 16),
            Text(baslik, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (aciklama != null) ...[
              const SizedBox(height: 6),
              Text(aciklama!, textAlign: TextAlign.center, style: TextStyle(color: tema.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

class Yildizlar extends StatelessWidget {
  final double deger;
  final double boyut;
  const Yildizlar({super.key, required this.deger, this.boyut = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final fark = deger - i;
        final ikon = fark >= 0.75
            ? Icons.star_rounded
            : fark >= 0.25
                ? Icons.star_half_rounded
                : Icons.star_outline_rounded;
        return Icon(ikon, size: boyut, color: Colors.amber.shade700);
      }),
    );
  }
}

class YildizSecici extends StatelessWidget {
  final int deger;
  final ValueChanged<int> onChanged;
  const YildizSecici({super.key, required this.deger, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        5,
        (i) => IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: () => onChanged(i + 1),
          icon: Icon(i < deger ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 34, color: Colors.amber.shade700),
        ),
      ),
    );
  }
}

/// TC kimlik numarası algoritma kontrolü (11 hane, ilk hane 0 değil, 10. ve 11. hane sağlaması)
bool tcGecerli(String tc) {
  if (!RegExp(r'^[1-9]\d{10}$').hasMatch(tc)) return false;
  final h = tc.split('').map(int.parse).toList();
  final tek = h[0] + h[2] + h[4] + h[6] + h[8];
  final cift = h[1] + h[3] + h[5] + h[7];
  if ((tek * 7 - cift) % 10 != h[9]) return false;
  return h.take(10).reduce((a, b) => a + b) % 10 == h[10];
}

String adSoyad(dynamic ad, dynamic soyad, bool gizli) {
  final a = (ad ?? '').toString().trim();
  final s = (soyad ?? '').toString().trim();
  if (s.isEmpty) return a;
  return gizli ? '$a ${s[0].toUpperCase()}.' : '$a $s';
}

/// Yazılırken 05XX XXX XX XX biçimine çevirir.
class TelefonFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue eski, TextEditingValue yeni) {
    final r = yeni.text.replaceAll(RegExp(r'\D'), '');
    final s = r.length > 11 ? r.substring(0, 11) : r;
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i == 4 || i == 7 || i == 9) b.write(' ');
      b.write(s[i]);
    }
    final t = b.toString();
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

class AvatarYuvarlak extends StatelessWidget {
  final dynamic foto;
  final String ad;
  final double yaricap;
  const AvatarYuvarlak({super.key, required this.foto, required this.ad, this.yaricap = 22});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    if (foto is String && (foto as String).isNotEmpty) {
      try {
        return CircleAvatar(radius: yaricap, backgroundImage: MemoryImage(base64Decode(foto as String)));
      } catch (_) {}
    }
    return CircleAvatar(
      radius: yaricap,
      backgroundColor: tema.primaryContainer,
      child: Text(ad.isEmpty ? '?' : ad[0].toUpperCase(),
          style: TextStyle(color: tema.onPrimaryContainer, fontWeight: FontWeight.bold, fontSize: yaricap * 0.9)),
    );
  }
}

/// 8 haneli kullanıcı no: ilk 4 hane rastgele, son 4 hane hesabın açıldığı ay ve yıl (AAYY).
/// Aynı numara başkasına verilmesin diye `kimlikler` koleksiyonunda yer ayrılır.
Future<String?> kimlikAl(String uid) async {
  final r = Random.secure();
  final simdi = DateTime.now();
  final ay = '${simdi.month.toString().padLeft(2, '0')}${(simdi.year % 100).toString().padLeft(2, '0')}';
  for (var i = 0; i < 15; i++) {
    final no = '${r.nextInt(10000).toString().padLeft(4, '0')}$ay';
    try {
      await FirebaseFirestore.instance
          .collection('kimlikler')
          .doc(no)
          .set({'uid': uid, 'tarih': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 10));
      return no;
    } on TimeoutException {
      return null; // internet yok: 15 kez beklemek yerine vazgeç, numara sonra ana ekranda verilir
    } catch (_) {
      // numara dolu: yenisini dene
    }
  }
  return null;
}

/// Herkese açık profil kartları (ad, fotoğraf, admin işareti) için önbellek
class ProfilOnbellek {
  static final Map<String, Future<Map<String, dynamic>?>> _m = {};
  static Future<Map<String, dynamic>?> al(String uid) => _m.putIfAbsent(uid, () async {
        try {
          return (await FirebaseFirestore.instance.collection('profiller').doc(uid).get().timeout(agSuresi))
              .data();
        } catch (_) {
          _m.remove(uid); // hata önbellekte kalmasın, sonraki açılışta yeniden denensin
          return null;
        }
      });
  static void temizle(String uid) => _m.remove(uid);
}

/// Kendi herkese açık profil kaydını (ad, fotoğraf, admin işareti) günceller.
Future<void> profilKaydiSenkronla() async {
  try {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final u = (await FirebaseFirestore.instance.collection('users').doc(uid).get().timeout(agSuresi)).data();
    if (u == null) return;
    await FirebaseFirestore.instance.collection('profiller').doc(uid).set({
      'ad': (u['gorunenAd'] ?? u['ad'] ?? '').toString(),
      'avatar': u['avatar'],
      'admin': u['rol'] == 'yonetici',
    }).timeout(agSuresi);
    ProfilOnbellek.temizle(uid);
  } catch (_) {}
}

Future<String> benimAdim() async {
  try {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final u = (await FirebaseFirestore.instance.collection('users').doc(uid).get().timeout(agSuresi)).data();
    return (u?['gorunenAd'] ?? u?['ad'] ?? 'Kullanıcı').toString();
  } catch (_) {
    return 'Kullanıcı';
  }
}

/// Değişiklik kaydı (`kayitlar` koleksiyonu): silinen ve düzenlenen veriler yönetici
/// panelinin "Kayıtlar" sayfasında görünür. Kurallar gereği kayıtları kimse (yönetici de)
/// silemez ya da değiştiremez; sadece yönetici okur. Silme/düzenlemeyle aynı batch'e yazılır.
void kayitEkle(WriteBatch b,
    {required String islem,
    required String tur,
    required String hedefId,
    required String baslik,
    Map<String, dynamic>? eski,
    Map<String, dynamic>? yeni,
    String? not}) {
  b.set(FirebaseFirestore.instance.collection('kayitlar').doc(), {
    'tarih': FieldValue.serverTimestamp(),
    'kaynak': 'uygulama',
    'yapanId': FirebaseAuth.instance.currentUser?.uid,
    'islem': islem,
    'tur': tur,
    'hedefId': hedefId,
    'baslik': baslik,
    if (eski != null) 'eski': kayitSade(eski),
    if (yeni != null) 'yeni': kayitSade(yeni),
    if (not != null && not.isNotEmpty) 'not': not,
  });
}

/// Kayda girecek veriyi küçültür: fotoğraf gibi uzun metinler yerine "[fotoğraf]" yazılır
/// (Firestore belgesi 1 MB'ı geçmesin).
Map<String, dynamic> kayitSade(Map<String, dynamic> m) => {
      for (final e in m.entries)
        if (e.value is! FieldValue)
          e.key: e.value is String && (e.value as String).length > 1000
              ? '[fotoğraf]'
              : e.value is Map<String, dynamic>
                  ? kayitSade(e.value as Map<String, dynamic>)
                  : e.value,
    };
