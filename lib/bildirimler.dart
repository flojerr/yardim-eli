import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'cagri_listesi.dart';
import 'destek_ekrani.dart';
import 'gonullu_basvuru.dart';
import 'yardimcilar.dart';

class Bildirim {
  static Future<void> gonder(dynamic hedefId, String baslik, String mesaj,
      {String tur = 'bilgi', String? cagriId, String? destekId}) async {
    if (hedefId is! String || hedefId.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('bildirimler').add({
        'hedefId': hedefId,
        'baslik': baslik,
        'mesaj': mesaj,
        'tur': tur,
        'cagriId': cagriId,
        'destekId': destekId,
        'okundu': false,
        'gonderenId': FirebaseAuth.instance.currentUser?.uid,
        'tarih': FieldValue.serverTimestamp(),
      }).timeout(agSuresi);
    } catch (_) {}
  }

  /// Çağrıyı yıldızlayan (takip eden) herkese haber verir. [haric] içindekilere gönderilmez.
  static Future<void> yildizlilara(String cagriId, String baslik, String mesaj,
      {String tur = 'takip', Set<String> haric = const {}}) async {
    try {
      final ben = FirebaseAuth.instance.currentUser?.uid;
      final s = await FirebaseFirestore.instance
          .collection('yildizlar')
          .where('cagriId', isEqualTo: cagriId)
          .get()
          .timeout(const Duration(seconds: 15));
      for (final d in s.docs) {
        final h = d.data()['uid'];
        if (h is String && h != ben && !haric.contains(h)) {
          await gonder(h, baslik, mesaj, tur: tur, cagriId: cagriId);
        }
      }
    } catch (_) {}
  }
}

class BildirimZili extends StatelessWidget {
  const BildirimZili({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('bildirimler')
          .where('hedefId', isEqualTo: uid)
          .where('okundu', isEqualTo: false)
          .snapshots(),
      builder: (context, s) {
        final n = s.data?.docs.length ?? 0;
        return IconButton(
          tooltip: 'Bildirimler',
          // Okunmamış bildirim sayısı artınca zil sallanır
          icon: Salla(
            tetik: n,
            child: Badge(label: Text('$n'), isLabelVisible: n > 0, child: const Icon(Icons.notifications_outlined)),
          ),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BildirimlerEkrani())),
        );
      },
    );
  }
}

bool bildirimYonlendirilebilir(Map<String, dynamic> b) {
  final c = b['cagriId'], d = b['destekId'];
  return (c is String && c.isNotEmpty) || (d is String && d.isNotEmpty) || b['tur'] == 'basvuru';
}

void bildirimeGit(BuildContext context, Map<String, dynamic> b) {
  final c = b['cagriId'], d = b['destekId'];
  Widget? ekran;
  if (c is String && c.isNotEmpty) {
    ekran = CagriDetayEkrani(cagriId: c);
  } else if (d is String && d.isNotEmpty) {
    ekran = DestekSohbet(id: d);
  } else if (b['tur'] == 'basvuru') {
    ekran = const GonulluBasvuru();
  }
  if (ekran == null) return;
  final hedef = ekran;
  Navigator.push(context, MaterialPageRoute(builder: (_) => hedef));
}

class BildirimlerEkrani extends StatefulWidget {
  const BildirimlerEkrani({super.key});

  @override
  State<BildirimlerEkrani> createState() => _BildirimlerEkraniState();
}

class _BildirimlerEkraniState extends State<BildirimlerEkrani> {
  final Set<String> _yeniler = {}; // bu ziyarette okunmamış gelenler (vurgu için)
  final Set<String> _islenen = {};

  // Ekran açılınca okunmamışları otomatik okundu yapar
  void _okunduYap(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final yeni = docs.where((d) => d.data()['okundu'] != true && !_islenen.contains(d.id)).toList();
    if (yeni.isEmpty) return;
    for (final d in yeni) {
      _islenen.add(d.id);
      _yeniler.add(d.id);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final b = FirebaseFirestore.instance.batch();
        for (final d in yeni) {
          b.update(d.reference, {'okundu': true});
        }
        await b.commit().timeout(agSuresi);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('bildirimler').where('hedefId', isEqualTo: uid).snapshots(),
        builder: (context, s) {
          if (s.hasError) return const BosEkran(ikon: Icons.error_outline, baslik: 'Bildirimler yüklenemedi');
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = [...s.data!.docs];
          int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
            final t = d.data()['tarih'];
            return t is Timestamp ? t.millisecondsSinceEpoch : 0;
          }
          docs.sort((a, b) => ms(b).compareTo(ms(a)));
          if (docs.isEmpty) {
            return const BosEkran(
                ikon: Icons.notifications_none, baslik: 'Bildirimin yok', aciklama: 'Yeni gelişmeler burada görünür.');
          }
          _okunduYap(docs);
          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final b = docs[i].data();
              final yeni = _yeniler.contains(docs[i].id);
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: yeni ? tema.primaryContainer : tema.surfaceContainerHighest,
                  child: Icon(Icons.notifications, color: yeni ? tema.onPrimaryContainer : tema.onSurfaceVariant),
                ),
                title: Text(b['baslik'] ?? '', style: TextStyle(fontWeight: yeni ? FontWeight.w700 : FontWeight.w400)),
                subtitle: Text('${b['mesaj'] ?? ''}\n${tarihYaz(b['tarih'])}'),
                isThreeLine: true,
                trailing: bildirimYonlendirilebilir(b) ? const Icon(Icons.chevron_right) : null,
                onTap: () => bildirimeGit(context, b),
              );
            },
          );
        },
      ),
    );
  }
}
