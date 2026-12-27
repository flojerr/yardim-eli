import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'asistan.dart';
import 'ayarlar.dart';
import 'yardimcilar.dart';

class DestekEkrani extends StatelessWidget {
  const DestekEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Destek talepleri'), actions: [
        TextButton.icon(
          icon: const Icon(Icons.smart_toy_outlined),
          label: const Text('Asistana sor'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AsistanEkrani())),
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.support_agent),
        label: const Text('Yeni talep'),
        onPressed: () => destekTalebiAc(context),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('destek').where('kullaniciId', isEqualTo: uid).snapshots(),
        builder: (context, s) {
          if (s.hasError) return const BosEkran(ikon: Icons.error_outline, baslik: 'Talepler yüklenemedi');
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = [...s.data!.docs];
          int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
            final t = d.data()['guncelleme'] ?? d.data()['tarih'];
            return t is Timestamp ? t.millisecondsSinceEpoch : 0;
          }
          docs.sort((a, b) => ms(b).compareTo(ms(a)));
          if (docs.isEmpty) {
            return const BosEkran(
                ikon: Icons.support_agent,
                baslik: 'Destek talebin yok',
                aciklama: 'Bir sorunun ya da önerin varsa “Yeni talep”e bas.');
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data();
              final kapali = d['durum'] == 'kapali';
              return Card(
                child: ListTile(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DestekSohbet(id: docs[i].id))),
                  title: Text(d['konu'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text((d['sonMesaj'] ?? d['mesaj'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Chip(label: Text(kapali ? 'Kapalı' : 'Açık')),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Destek talebi sohbeti: yönetici talebi kapatana kadar yeni mesaj yazılabilir.
class DestekSohbet extends StatefulWidget {
  final String id;
  const DestekSohbet({super.key, required this.id});

  @override
  State<DestekSohbet> createState() => _DestekSohbetState();
}

class _DestekSohbetState extends State<DestekSohbet> {
  final _metin = TextEditingController();
  bool _bekle = false;

  @override
  void dispose() {
    _metin.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final m = _metin.text.trim();
    if (m.isEmpty) return;
    setState(() => _bekle = true);
    try {
      final db = FirebaseFirestore.instance;
      final ref = db.collection('destek').doc(widget.id);
      final batch = db.batch();
      batch.set(ref.collection('mesajlar').doc(), {
        'gonderen': 'kullanici',
        'gonderenId': FirebaseAuth.instance.currentUser!.uid,
        'metin': m,
        'tarih': FieldValue.serverTimestamp(),
      });
      batch.update(ref, {'sonGonderen': 'kullanici', 'sonMesaj': m, 'guncelleme': FieldValue.serverTimestamp()});
      await batch.commit().timeout(const Duration(seconds: 20));
      _metin.clear();
      Ses.tik();
    } catch (e) {
      Ses.hata();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gönderilemedi: ${hataMetni(e)}')));
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  Widget _balon(BuildContext context, String metin, bool benim, dynamic zaman) {
    final tema = Theme.of(context).colorScheme;
    return Align(
      alignment: benim ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: benim ? tema.primaryContainer : tema.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!benim) const Text('Destek ekibi', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          Text(metin),
          Text(tarihYaz(zaman), style: TextStyle(fontSize: 10, color: tema.onSurfaceVariant)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance.collection('destek').doc(widget.id);
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, ts) {
        final t = ts.data?.data();
        if (t == null) {
          return Scaffold(appBar: AppBar(title: const Text('Destek')), body: const Center(child: CircularProgressIndicator()));
        }
        final kapali = t['durum'] == 'kapali';
        return Scaffold(
          appBar: AppBar(title: Text((t['konu'] ?? 'Destek').toString())),
          body: Column(children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: ref.collection('mesajlar').orderBy('tarih').snapshots(),
                builder: (context, ms) {
                  final mesajlar = ms.data?.docs ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                  return ListView(padding: const EdgeInsets.all(12), children: [
                    _balon(context, (t['mesaj'] ?? '').toString(), true, t['tarih']),
                    // eski sistemden kalan tek cevap
                    if (t['cevap'] != null) _balon(context, t['cevap'].toString(), false, t['guncelleme']),
                    for (final d in mesajlar)
                      _balon(context, (d.data()['metin'] ?? '').toString(), d.data()['gonderen'] == 'kullanici',
                          d.data()['tarih']),
                  ]);
                },
              ),
            ),
            if (kapali)
              Container(
                width: double.infinity,
                color: tema.surfaceContainerHighest,
                padding: const EdgeInsets.all(14),
                child: const Text('Bu destek talebi kapatıldı. Yeni bir sorunun olursa yeni talep açabilirsin.',
                    textAlign: TextAlign.center),
              )
            else
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _metin,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 500,
                        decoration: const InputDecoration(hintText: 'Mesajını yaz...', border: OutlineInputBorder(), counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _bekle ? null : _gonder,
                      icon: _bekle
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                    ),
                  ]),
                ),
              ),
          ]),
        );
      },
    );
  }
}

/// Yeni destek talebi penceresi. Asistan, konu ve mesajı önceden doldurarak açabilir.
/// Talep gönderilirse true döner.
Future<bool> destekTalebiAc(BuildContext context, {String? konu, String? mesaj}) async {
  final sonuc = await showDialog<bool>(context: context, builder: (_) => _TalepDialog(konu: konu, mesaj: mesaj));
  return sonuc == true;
}

const destekKonulari = ['Hata bildirimi', 'Hesap sorunu', 'Ek süre talebi', 'Öneri', 'Diğer'];

class _TalepDialog extends StatefulWidget {
  final String? konu, mesaj;
  const _TalepDialog({this.konu, this.mesaj});

  @override
  State<_TalepDialog> createState() => _TalepDialogState();
}

class _TalepDialogState extends State<_TalepDialog> {
  static const _konular = destekKonulari;
  late String _konu = _konular.contains(widget.konu) ? widget.konu! : _konular.first;
  late final _mesaj = TextEditingController(text: widget.mesaj ?? '');
  bool _bekle = false;
  String? _hata;

  Future<void> _gonder() async {
    if (_mesaj.text.trim().length < 10) {
      setState(() => _hata = 'Sorununu en az 10 karakterle anlat.');
      return;
    }
    setState(() {
      _bekle = true;
      _hata = null;
    });
    try {
      final u = FirebaseAuth.instance.currentUser!;
      final k = (await FirebaseFirestore.instance.collection('users').doc(u.uid).get().timeout(agSuresi)).data() ?? {};
      await FirebaseFirestore.instance.collection('destek').add({
        'kullaniciId': u.uid,
        'kullaniciAd': (k['gorunenAd'] ?? k['ad'] ?? '').toString(),
        'eposta': u.email ?? '',
        'konu': _konu,
        'mesaj': _mesaj.text.trim(),
        'sonMesaj': _mesaj.text.trim(),
        'sonGonderen': 'kullanici',
        'durum': 'acik',
        'tarih': FieldValue.serverTimestamp(),
        'guncelleme': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 20));
      Ses.basari();
      if (!mounted) return;
      final m = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      m.showSnackBar(const SnackBar(content: Text('Destek talebin iletildi.')));
    } catch (e) {
      if (mounted) {
        setState(() {
          _bekle = false;
          _hata = 'Gönderilemedi: ${hataMetni(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Destek talebi'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final k in _konular) ChoiceChip(label: Text(k), selected: _konu == k, onSelected: (_) => setState(() => _konu = k)),
          ]),
          const SizedBox(height: 10),
          TextField(
            controller: _mesaj,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Mesajın', border: OutlineInputBorder()),
          ),
          if (_hata != null) Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _bekle ? null : () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: _bekle ? null : _gonder, child: const Text('Gönder')),
      ],
    );
  }
}
