import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'ayarlar.dart';
import 'bildirimler.dart';
import 'cagri_listesi.dart' show RaporDialog, raporPenceresiAc;
import 'hesap_dogrulama.dart';
import 'profil_ekrani.dart';
import 'yardimcilar.dart';

String _zaman(dynamic z) {
  if (z is! Timestamp) return '';
  final d = z.toDate();
  String iki(int n) => n.toString().padLeft(2, '0');
  return '${iki(d.day)}.${iki(d.month)}.${d.year} ${iki(d.hour)}:${iki(d.minute)}';
}

/// Çağrıyı takip et (yıldızla): çağrıda gelişme olunca bildirim gelir.
class YildizDugmesi extends StatelessWidget {
  final String cagriId;
  const YildizDugmesi({super.key, required this.cagriId});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = FirebaseFirestore.instance.collection('yildizlar').doc('${cagriId}_$uid');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, s) {
        final var_ = s.data?.exists == true;
        return TextButton.icon(
          icon: Ziplat(
            deger: var_,
            child: Icon(var_ ? Icons.star_rounded : Icons.star_outline_rounded,
                color: var_ ? Colors.amber.shade700 : null),
          ),
          label: Text(var_ ? 'Takip ediyorsun' : 'Takip et'),
          onPressed: () async {
            final m = ScaffoldMessenger.of(context);
            try {
              if (var_) {
                await ref.delete().timeout(const Duration(seconds: 15));
                m.showSnackBar(const SnackBar(content: Text('Takip bırakıldı.')));
              } else {
                await ref
                    .set({'cagriId': cagriId, 'uid': uid, 'tarih': FieldValue.serverTimestamp()})
                    .timeout(const Duration(seconds: 15));
                Ses.tik();
                m.showSnackBar(const SnackBar(content: Text('Takip ediyorsun. Çağrıda gelişme olursa haber vereceğiz.')));
              }
            } catch (e) {
              m.showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${hataMetni(e)}')));
            }
          },
        );
      },
    );
  }
}

class YorumlarEkrani extends StatefulWidget {
  final String cagriId, baslik;
  const YorumlarEkrani({super.key, required this.cagriId, required this.baslik});

  @override
  State<YorumlarEkrani> createState() => _YorumlarEkraniState();
}

class _YorumlarEkraniState extends State<YorumlarEkrani> {
  final _metin = TextEditingController();
  final _odak = FocusNode();
  bool _bekle = false;
  bool _yonetici = false; // yönetici her yorumu silebilir

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    FirebaseFirestore.instance.collection('users').doc(uid).get().timeout(agSuresi).then((s) {
      if (mounted && s.data()?['rol'] == 'yonetici') setState(() => _yonetici = true);
    }).catchError((_) {});
  }

  Future<void> _yorumSil(DocumentReference ref, Map<String, dynamic> d, bool benim) async {
    final m = ScaffoldMessenger.of(context);
    if (!benim) {
      final onay = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yorum silinsin mi?'),
          content: const Text('Bu yorum yönetici olarak kalıcı olarak silinecek.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil'),
            ),
          ],
        ),
      );
      if (onay != true) return;
    }
    try {
      final b = FirebaseFirestore.instance.batch();
      b.delete(ref);
      kayitEkle(b,
          islem: 'silme',
          tur: 'yorum',
          hedefId: ref.id,
          baslik: '“${widget.baslik}” çağrısındaki yorum',
          eski: {...d, 'cagriBaslik': widget.baslik},
          not: benim ? 'Yazan kendisi sildi' : 'Yönetici uygulamadan sildi');
      await b.commit().timeout(agSuresi);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Silinemedi: ${hataMetni(e)}')));
    }
  }

  /// Cevap verilen yorum (null ise normal yorum yazılıyor).
  ({String ustId, String yazanId, String yazanAd})? _cevap;

  @override
  void dispose() {
    _metin.dispose();
    _odak.dispose();
    super.dispose();
  }

  /// Bir yorumun altındaki "Cevap yaz"a basılınca. Cevaplar tek seviyedir:
  /// bir cevaba cevap verilirse de ana yorumun altına eklenir.
  void _cevapla(String id, Map<String, dynamic> d) {
    final ust = (d['ustYorumId'] ?? '').toString();
    setState(() => _cevap = (
          ustId: ust.isNotEmpty ? ust : id,
          yazanId: (d['yazanId'] ?? '').toString(),
          yazanAd: (d['yazanAd'] ?? 'Kullanıcı').toString(),
        ));
    _odak.requestFocus();
  }

  Future<void> _gonder() async {
    final t = _metin.text.trim();
    if (t.isEmpty) return;
    setState(() => _bekle = true);
    final db = FirebaseFirestore.instance;
    final cevap = _cevap;
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final k = (await db.collection('users').doc(uid).get().timeout(const Duration(seconds: 15))).data() ?? {};
      if (!mounted) return;
      if (!await hesapOnayIste(context, k, 'Yorum yapmak')) return;
      final ad = (k['gorunenAd'] ?? k['ad'] ?? 'Kullanıcı').toString();
      await db.collection('yorumlar').add({
        'cagriId': widget.cagriId,
        'yazanId': uid,
        'yazanAd': ad,
        'metin': t,
        'tarih': FieldValue.serverTimestamp(),
        if (cevap != null) ...{
          'ustYorumId': cevap.ustId,
          'cevaplananId': cevap.yazanId,
          'cevaplananAd': cevap.yazanAd,
        },
      }).timeout(const Duration(seconds: 20));
      _metin.clear();
      if (mounted) setState(() => _cevap = null);
      Ses.tik();
      final haric = <String>{uid};
      if (cevap != null && cevap.yazanId.isNotEmpty && !haric.contains(cevap.yazanId)) {
        haric.add(cevap.yazanId);
        Bildirim.gonder(cevap.yazanId, 'Yorumuna cevap geldi', '$ad “${widget.baslik}” çağrısında cevap yazdı: $t',
            tur: 'yorum', cagriId: widget.cagriId);
      }
      final c = (await db.collection('cagrilar').doc(widget.cagriId).get().timeout(agSuresi)).data();
      for (final h in [c?['olusturanId'], c?['ustlenenId']]) {
        if (h is String && h.isNotEmpty && !haric.contains(h)) {
          haric.add(h);
          Bildirim.gonder(h, 'Çağrına yorum yapıldı', '$ad: $t', tur: 'yorum', cagriId: widget.cagriId);
        }
      }
      Bildirim.yildizlilara(widget.cagriId, 'Takip ettiğin çağrıya yorum yapıldı',
          '$ad “${widget.baslik}” çağrısına yazdı: $t', tur: 'yorum', haric: haric);
    } catch (e) {
      Ses.hata();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gönderilemedi: ${hataMetni(e)}')));
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.baslik, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('yorumlar')
                .where('cagriId', isEqualTo: widget.cagriId)
                .snapshots(),
            builder: (context, s) {
              if (s.hasError) return const BosEkran(ikon: Icons.error_outline, baslik: 'Yorumlar yüklenemedi');
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final docs = [...s.data!.docs];
              int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
                final t = d.data()['tarih'];
                return t is Timestamp ? t.millisecondsSinceEpoch : 1 << 50;
              }
              docs.sort((a, b) => ms(a).compareTo(ms(b)));
              if (docs.isEmpty) {
                return const BosEkran(
                    ikon: Icons.chat_bubble_outline,
                    baslik: 'Henüz yorum yok',
                    aciklama: 'İlk yorumu sen yaz.');
              }
              // Ana yorumlar sırayla, her birinin cevapları hemen altında.
              // Ana yorumu silinmiş cevaplar ana yorum gibi gösterilir.
              final idler = docs.map((d) => d.id).toSet();
              String ustu(QueryDocumentSnapshot<Map<String, dynamic>> d) {
                final u = (d.data()['ustYorumId'] ?? '').toString();
                return idler.contains(u) ? u : '';
              }

              final sirali = <(QueryDocumentSnapshot<Map<String, dynamic>>, bool)>[];
              for (final a in docs.where((d) => ustu(d).isEmpty)) {
                sirali.add((a, false));
                sirali.addAll(docs.where((d) => ustu(d) == a.id).map((d) => (d, true)));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: sirali.length,
                itemBuilder: (context, i) {
                  final (yorum, cevapMi) = sirali[i];
                  final d = yorum.data();
                  final benim = d['yazanId'] == uid;
                  final cevaplanan = (d['cevaplananAd'] ?? '').toString();
                  return Padding(
                    padding: EdgeInsets.only(left: cevapMi ? 28 : 0),
                    child: Card(
                    elevation: 0,
                    color: cevapMi ? tema.surfaceContainerHighest.withValues(alpha: 0.4) : null,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _YorumYazani(uid: (d['yazanId'] ?? '').toString(), ad: (d['yazanAd'] ?? '').toString()),
                            const SizedBox(height: 4),
                            Text.rich(TextSpan(children: [
                              if (cevapMi && cevaplanan.isNotEmpty)
                                TextSpan(
                                    text: '@$cevaplanan ',
                                    style: TextStyle(color: tema.primary, fontWeight: FontWeight.w600)),
                              TextSpan(text: (d['metin'] ?? '').toString()),
                            ])),
                            Row(children: [
                              Text(_zaman(d['tarih']), style: TextStyle(fontSize: 11, color: tema.onSurfaceVariant)),
                              const SizedBox(width: 4),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                icon: const Icon(Icons.reply_rounded, size: 16),
                                label: const Text('Cevap yaz'),
                                onPressed: () => _cevapla(yorum.id, d),
                              ),
                            ]),
                          ]),
                        ),
                        if (benim || _yonetici)
                          IconButton(
                            tooltip: benim ? 'Yorumu sil' : 'Yorumu sil (yönetici)',
                            icon: Icon(Icons.delete_outline, size: 20, color: benim ? null : Colors.red.shade400),
                            onPressed: () => _yorumSil(yorum.reference, d, benim),
                          )
                        else
                          IconButton(
                            tooltip: 'Yorumu bildir',
                            icon: const Icon(Icons.flag_outlined, size: 20),
                            onPressed: () async {
                              final ben = await benimAdim();
                              if (!context.mounted) return;
                              raporPenceresiAc(
                                context,
                                RaporDialog(
                                  bildirenAd: ben,
                                  tur: 'yorum',
                                  ek: {
                                    'cagriId': widget.cagriId,
                                    'cagriBaslik': widget.baslik,
                                    'yorumId': yorum.id,
                                    'yorumMetin': (d['metin'] ?? '').toString(),
                                    'yorumYazanId': (d['yazanId'] ?? '').toString(),
                                    'yorumYazanAd': (d['yazanAd'] ?? '').toString(),
                                  },
                                ),
                              );
                            },
                          ),
                      ]),
                    ),
                  ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_cevap != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Icon(Icons.reply_rounded, size: 18, color: tema.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${_cevap!.yazanAd} adlı kullanıcıya cevap veriyorsun',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: tema.primary)),
                    ),
                    IconButton(
                      tooltip: 'Cevabı iptal et',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _cevap = null),
                    ),
                  ]),
                ),
              Row(children: [
              Expanded(
                child: TextField(
                  controller: _metin,
                  focusNode: _odak,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 300,
                  decoration: InputDecoration(
                      hintText: _cevap == null ? 'Yorum yaz...' : 'Cevap yaz...',
                      border: const OutlineInputBorder(),
                      counterText: ''),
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
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Yorumu yazanın fotoğrafı ve adı; dokununca profiline gider. Yöneticilerin yanında kırmızı "Admin" yazar.
class _YorumYazani extends StatelessWidget {
  final String uid, ad;
  const _YorumYazani({required this.uid, required this.ad});

  @override
  Widget build(BuildContext context) {
    final ben = FirebaseAuth.instance.currentUser!.uid;
    return FutureBuilder<Map<String, dynamic>?>(
      future: ProfilOnbellek.al(uid),
      builder: (context, s) {
        final p = s.data;
        final admin = p?['admin'] == true;
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: uid.isEmpty
              ? null
              : () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => ProfilEkrani(uid: uid == ben ? null : uid, ad: ad))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AvatarYuvarlak(foto: p?['avatar'], ad: ad, yaricap: 16),
            const SizedBox(width: 8),
            Flexible(child: Text(ad, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (admin)
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Text('Admin', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
          ]),
        );
      },
    );
  }
}
