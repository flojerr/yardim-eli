import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'bildirimler.dart';
import 'yardim_ekibi.dart' show yardimKayitlariniSil;
import 'yardimcilar.dart';

/// Üstlenilen görevin tamamlanması (onaya gönderilmesi) ya da bırakılması için verilen süre.
const gorevSuresi = Duration(hours: 24);

/// Görevin son teslim zamanı. Yönetici süreyi değiştirdiyse (ek süre) `gorevBitis`,
/// yoksa üstlenmeden itibaren 24 saat; üstlenme zamanı yoksa (eski kayıt) null.
DateTime? gorevBitis(Map<String, dynamic> c) {
  final ozel = c['gorevBitis'];
  if (ozel is Timestamp) return ozel.toDate();
  final t = c['ustlenmeTarih'];
  return t is Timestamp ? t.toDate().add(gorevSuresi) : null;
}

String kalanSureYaz(Duration d) {
  if (d.isNegative) return 'süre doldu';
  final sa = d.inHours, dk = d.inMinutes % 60;
  return sa > 0 ? '$sa sa $dk dk' : '$dk dk';
}

/// Gönüllü görev kuralları (uygulama içinde ve ayarlarda gösterilir)
const gonulluGorevKurallari = [
  ('Görev süresi',
      'Üstlenilen çağrı 24 saat içinde tamamlanıp onaya gönderilmeli ya da bırakılmalıdır. Bu süre içinde '
          'tamamlanmayan veya bırakılmayan görevlerde gönüllülük feshedilir ve fesih kaydı tutulur. Haklı bir sebeple '
          'süre yetmeyecekse gönüllü, süre dolmadan destek talebiyle ek süre isteyebilir; ek süre yönetici onayıyla verilir.'),
  ('Fotoğraflı belgelendirme',
      'Gönüllü, işe başlamadan önce ve iş tamamlandıktan sonra fotoğraf çekmekle yükümlüdür. Tamamlanan işin '
          'fotoğrafı “Çağrıyı bitir” ekranından gönderilir. Fotoğrafsız görevler onaylanmaz ve puan verilmez.'),
  ('İletişim',
      'Gönüllü, çağrıyı üstlendikten sonra çağrı sahibiyle iletişime geçer, kendini tanıtır ve ziyaret zamanını bildirir.'),
  ('Güvenlik',
      'Gönüllü kendi güvenliğini ön planda tutar. Tek başına yapılamayacak işlerde çağrı “yardıma açık” '
          'olarak işaretlenir. Acil veya tehlikeli durumlarda 112 aranır.'),
  ('Gizlilik',
      'Çağrı sahibinin telefon ve adres bilgileri yalnızca bu görev için kullanılır, üçüncü kişilerle paylaşılmaz.'),
  ('Karşılıksızlık',
      'Gönüllülük karşılıksızdır. Gönüllü, hizmet karşılığında para, hediye veya başka bir menfaat kabul etmez.'),
  ('Görevden çekilme',
      'Görevi bırakan gönüllünün puanından 10 puan düşülür. Üçüncü bırakmada gönüllülük feshedilir.'),
];

const yardimciGorevKurallari = [
  ('Koordinasyon',
      'Yardımcı, çağrıyı üstlenen gönüllüyle iletişime geçer ve gönüllünün yönlendirmesine uyar. '
          'Telefon numarası gönüllüyle karşılıklı olarak paylaşılır.'),
  ('Fotoğraflı belgelendirme',
      'Yardımcı, yaptığı işi fotoğrafla belgelemekle yükümlüdür. Çağrı çözüldükten sonra fotoğraf ve açıklama '
          '“Yardımımı doğrula” ekranından gönderilir. Fotoğrafsız yardımlar onaylanmaz ve puan verilmez.'),
  ('Güvenlik',
      'Yardımcı kendi güvenliğini ön planda tutar. Acil veya tehlikeli durumlarda 112 aranır.'),
  ('Gizlilik', 'Görev sırasında öğrenilen telefon ve adres bilgileri üçüncü kişilerle paylaşılmaz.'),
  ('Karşılıksızlık', 'Yardım karşılıksızdır. Para, hediye veya başka bir menfaat kabul edilmez.'),
];

/// Çağrı üstlenirken (gönüllü) ya da yardıma katılırken (yardımcı) gösterilen kurallar.
/// Kullanıcı onay kutusunu işaretleyip kabul ederse true döner.
Future<bool> gorevKurallariniOnayla(BuildContext context, {required bool yardimci, String? ekBilgi}) async {
  final sonuc = await showDialog<bool>(
    context: context,
    builder: (_) => _KurallarDialog(yardimci: yardimci, ekBilgi: ekBilgi),
  );
  return sonuc == true;
}

class _KurallarDialog extends StatefulWidget {
  final bool yardimci;
  final String? ekBilgi;
  const _KurallarDialog({required this.yardimci, this.ekBilgi});

  @override
  State<_KurallarDialog> createState() => _KurallarDialogState();
}

class _KurallarDialogState extends State<_KurallarDialog> {
  bool _kabul = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    final yazi = Theme.of(context).textTheme;
    final maddeler = widget.yardimci ? yardimciGorevKurallari : gonulluGorevKurallari;
    return AlertDialog(
      icon: Icon(Icons.gavel_outlined, size: 34, color: tema.primary),
      title: Text(widget.yardimci ? 'Yardımcı Görev Kuralları' : 'Gönüllü Görev Kuralları', textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(
            widget.yardimci
                ? 'Çağrıya yardımcı olarak katılmadan önce aşağıdaki kuralları okuyunuz.'
                : 'Çağrıyı üstlenmeden önce aşağıdaki kuralları okuyunuz. Kabul ettiğiniz an kayıt altına alınır.',
            style: TextStyle(color: tema.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: tema.errorContainer, borderRadius: BorderRadius.circular(12)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.photo_camera, color: tema.onErrorContainer, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.yardimci
                      ? 'Yaptığınız işi mutlaka fotoğrafla belgeleyiniz. Fotoğrafsız yardımlar onaylanmaz.'
                      : 'Mutlaka fotoğraf çekiniz ve görevi 24 saat içinde tamamlayınız ya da bırakınız. '
                          'Aksi hâlde gönüllülüğünüz feshedilir.',
                  style: yazi.bodyMedium?.copyWith(color: tema.onErrorContainer, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          for (final (i, (baslik, aciklama)) in maddeler.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Madde ${i + 1} – $baslik', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(aciklama, style: TextStyle(color: tema.onSurfaceVariant, fontSize: 13)),
              ]),
            ),
          if (widget.ekBilgi != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(widget.ekBilgi!, style: TextStyle(color: tema.onSurfaceVariant, fontSize: 13)),
            ),
          const Divider(),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _kabul,
            onChanged: (v) => setState(() => _kabul = v ?? false),
            title: Text(widget.yardimci
                ? 'Yardımcı görev kurallarını okudum, anladım ve kabul ediyorum.'
                : 'Gönüllü görev kurallarını okudum, anladım ve kabul ediyorum.'),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: _kabul ? () => Navigator.pop(context, true) : null,
          child: const Text('Kabul ediyorum'),
        ),
      ],
    );
  }
}

Future<void> gorevKurallariniGoster(BuildContext context) {
  final tema = Theme.of(context).colorScheme;
  Widget bolum(String baslik, List<(String, String)> maddeler) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(baslik, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final (i, (b, a)) in maddeler.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Madde ${i + 1} – $b\n', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: a, style: TextStyle(color: tema.onSurfaceVariant)),
            ])),
          ),
      ]);
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Görev kuralları'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            bolum('Gönüllüler için', gonulluGorevKurallari),
            const SizedBox(height: 8),
            bolum('Yardımcılar için', yardimciGorevKurallari),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))],
    ),
  );
}

/// Gönüllünün 24 saati dolan görevlerini kontrol eder. Varsa görevleri bırakır, gönüllülüğü
/// fesheder ve fesih kaydını tutar. (Yönetici paneli açıkken aynı işlemi panel de yapar.)
Future<void> gorevSuresiKontrol(BuildContext context) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return;
  final db = FirebaseFirestore.instance;
  final nav = Navigator.of(context);
  try {
    final u = (await db.collection('users').doc(uid).get().timeout(agSuresi)).data();
    if (u == null || u['rol'] != 'gonullu') return;
    final s = await db.collection('cagrilar').where('ustlenenId', isEqualTo: uid).get().timeout(agSuresi);
    // Sunucu saatiyle karşılaştırılacağı için cihaz saati kaymasına karşı 1 dk pay bırakılır
    final simdi = DateTime.now().subtract(const Duration(minutes: 1));
    final gecenler = s.docs.where((d) {
      final bitis = gorevBitis(d.data());
      return d.data()['durum'] == 'ilgileniliyor' && bitis != null && bitis.isBefore(simdi);
    }).toList();
    if (gecenler.isEmpty) return;

    final ilk = gecenler.first;
    final basliklar = gecenler.map((d) => '“${d.data()['baslik'] ?? ''}”').join(', ');
    final sebep = 'Görev süresi içinde tamamlanmayan görev: $basliklar';
    final g = await db.collection('gonulluler').doc(uid).get().timeout(agSuresi);
    final bv = await db.collection('basvurular').doc(uid).get().timeout(agSuresi);
    final b = db.batch();
    final yardimcilar = <String>[];
    for (final d in gecenler) {
      b.update(d.reference, {
        'durum': 'bekliyor',
        'ustlenenId': null,
        'ustlenenAd': null,
        'ustlenmeTarih': FieldValue.delete(),
        'kuralOnayTarih': FieldValue.delete(),
        'gorevBitis': FieldValue.delete(),
        'ekSureNotu': FieldValue.delete(),
        'redNotu': FieldValue.delete(),
        'yardimaAcik': false,
      });
      yardimcilar.addAll(await yardimKayitlariniSil(b, d.id, 'gonulluId', uid));
      b.update(db.collection('iletisim').doc(d.id), {'ustlenenId': null, 'ustlenenTelefon': null});
    }
    b.update(db.collection('users').doc(uid), {
      'rol': 'ihbarci',
      'birakma': 0,
      'fesihSayisi': FieldValue.increment(1),
      'fesihTarih': FieldValue.serverTimestamp(),
      'fesihSebep': sebep,
      'fesihCagriId': ilk.id,
    });
    if (g.exists) b.update(g.reference, {'aktif': false});
    if (bv.exists && bv.data()?['durum'] == 'onaylandi') {
      b.update(bv.reference, {'durum': 'kaldirildi', 'redNotu': 'Gönüllülüğün feshedildi. Sebep: $sebep.'});
    }
    b.set(db.collection('fesihKayitlari').doc(), {
      'uid': uid,
      'ad': (u['gorunenAd'] ?? u['ad'] ?? '').toString(),
      'sebep': 'sure_asimi',
      'aciklama': sebep,
      'cagriIdler': gecenler.map((d) => d.id).toList(),
      'isleyen': 'uygulama',
      'tarih': FieldValue.serverTimestamp(),
    });
    await b.commit().timeout(const Duration(seconds: 20));

    for (final d in gecenler) {
      final c = d.data();
      Bildirim.gonder(c['olusturanId'], 'Çağrın yeniden bekliyor',
          '“${c['baslik'] ?? ''}” çağrısı 24 saat içinde tamamlanmadığı için yeniden açıldı.',
          tur: 'birakildi', cagriId: d.id);
    }
    for (final h in yardimcilar.toSet()) {
      Bildirim.gonder(h, 'Yardım ettiğin çağrı yeniden açıldı',
          'Görev süresi dolduğu için yardım kaydın kaldırıldı.', tur: 'birakildi');
    }
    if (!nav.mounted) return;
    await showDialog(
      context: nav.context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.timer_off_outlined, size: 36, color: Theme.of(ctx).colorScheme.error),
        title: const Text('Gönüllülüğünüz feshedildi'),
        content: Text('Üstlendiğiniz $basliklar 24 saat içinde tamamlanmadığı veya bırakılmadığı için '
            'Gönüllü Görev Kuralları’nın 1. maddesi gereğince gönüllülüğünüz feshedilmiş ve kayıt altına alınmıştır.\n\n'
            'Çağrı başka gönüllüler için yeniden açıldı. Yeniden gönüllü olmak için başvuru yapabilirsiniz.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Anladım'))],
      ),
    );
  } catch (_) {
    // Bağlantı yoksa bir sonraki açılışta tekrar denenir; panel de aynı kontrolü yapar.
  }
}
