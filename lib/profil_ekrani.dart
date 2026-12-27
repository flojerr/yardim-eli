import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'ayarlar_ekrani.dart';
import 'bildirimler.dart';
import 'cagri_listesi.dart';
import 'gonullu_basvuru.dart';
import 'profil_duzenle.dart';
import 'yardimcilar.dart';

class ProfilEkrani extends StatelessWidget {
  final String? uid; // boşsa kendi profilim
  final String? ad; // başkasının profili açılırken bilinen ad
  const ProfilEkrani({super.key, this.uid, this.ad});

  @override
  Widget build(BuildContext context) {
    final kendi = uid == null;
    final hedef = uid ?? FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(kendi ? 'Profilim' : 'Profil'),
        actions: [
          if (!kendi)
            IconButton(
              icon: const Icon(Icons.flag_outlined),
              tooltip: 'Kullanıcıyı bildir',
              onPressed: () async {
                final ben = await benimAdim();
                if (!context.mounted) return;
                raporPenceresiAc(
                  context,
                  RaporDialog(
                    bildirenAd: ben,
                    tur: 'kullanici',
                    ek: {'hedefId': hedef, 'hedefAd': ad ?? 'Kullanıcı'},
                  ),
                );
              },
            ),
          if (kendi) const BildirimZili(),
          if (kendi)
            IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ayarlar',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AyarlarEkrani()))),
          if (kendi) IconButton(icon: const Icon(Icons.logout), tooltip: 'Çıkış yap', onPressed: () => _cikisOnayi(context)),
        ],
      ),
      body: kendi
          ? StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: db.collection('users').doc(hedef).snapshots(),
              builder: (context, s) {
                final u = s.data?.data();
                if (u == null) return const Center(child: CircularProgressIndicator());
                return _Govde(hedef: hedef, rol: (u['rol'] ?? 'ihbarci') as String, u: u, kendi: true);
              })
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: db.collection('gonulluler').doc(hedef).snapshots(),
              builder: (context, s) {
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                // Gönüllü kaydı varsa gönüllü profili, yoksa herkese açık kullanıcı profili
                if (s.data!.exists) return _Govde(hedef: hedef, rol: 'gonullu', u: null, kendi: false);
                return _HerkesProfili(hedef: hedef, ad: ad ?? 'Kullanıcı');
              }),
    );
  }
}

class _Govde extends StatelessWidget {
  final String hedef, rol;
  final Map<String, dynamic>? u;
  final bool kendi;
  const _Govde({required this.hedef, required this.rol, required this.u, required this.kendi});

  Widget _ust(BuildContext context, String ad, String rolYazisi, dynamic avatar) {
    final tema = Theme.of(context).colorScheme;
    return Column(children: [
      AvatarYuvarlak(foto: avatar, ad: ad, yaricap: 44),
      const SizedBox(height: 10),
      Text(ad, style: Theme.of(context).textTheme.titleLarge),
      if (kendi && u?['kimlik'] != null) Text('Kullanıcı no: ${u!['kimlik']}', style: TextStyle(color: tema.onSurfaceVariant)),
      if (kendi && u?['eposta'] != null) Text('${u!['eposta']}', style: TextStyle(color: tema.onSurfaceVariant)),
      if (kendi && (u?['telefon'] ?? '').toString().isNotEmpty)
        Text('${u!['telefon']}', style: TextStyle(color: tema.onSurfaceVariant)),
      const SizedBox(height: 6),
      Chip(label: Text(rolYazisi)),
      if (kendi && ((u?['uyariSayisi'] as num?) ?? 0) > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Uyarı sayın: ${u!['uyariSayisi']}',
              style: TextStyle(color: tema.error, fontWeight: FontWeight.w600)),
        ),
      if (kendi)
        TextButton.icon(
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Profili düzenle'),
          onPressed: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilDuzenle(u: u!, rol: rol))),
        ),
    ]);
  }

  Widget _gonulluOl(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('basvurular').doc(hedef).snapshots(),
      builder: (context, s) {
        final b = s.data?.data();
        final durum = b?['durum'];
        if (durum == 'yasaklandi') {
          return Card(
            color: tema.errorContainer,
            child: ListTile(
              leading: Icon(Icons.block, color: tema.onErrorContainer),
              title: Text('Gönüllü başvurusundan yasaklandın', style: TextStyle(color: tema.onErrorContainer)),
              subtitle: Text('Bir hata olduğunu düşünüyorsan Ayarlar > Destek’ten yaz.', style: TextStyle(color: tema.onErrorContainer)),
            ),
          );
        }
        if (durum == 'bekliyor') {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.hourglass_top),
              title: Text('Gönüllü başvurun inceleniyor'),
              subtitle: Text('Yönetici onaylayınca çağrı üstlenebilirsin.'),
            ),
          );
        }
        return Card(
          color: tema.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                Icon(Icons.volunteer_activism, color: tema.onPrimaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    durum == 'reddedildi'
                        ? 'Başvurun reddedildi. ${b?['redNotu'] ?? ''} Tekrar başvurabilirsin.'
                        : 'Yardım etmek ister misin? Gönüllü olup çağrıları üstlen.',
                    style: TextStyle(color: tema.onPrimaryContainer),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  icon: const Icon(Icons.how_to_reg),
                  label: const Text('Gönüllü ol'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GonulluBasvuru())),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _istatistik(BuildContext context, String deger, String etiket, {Widget? alt}) {
    return Expanded(
      child: Card(
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            if (int.tryParse(deger) case final sayi?)
              SayacMetni(sayi, stil: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))
            else
              Text(deger, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            ?alt,
            Text(etiket, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final tema = Theme.of(context).colorScheme;
    final tamAd = adSoyad(u?['ad'], u?['soyad'], false);

    if (rol != 'gonullu') {
      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: kendi
            ? db.collection('cagrilar').where('olusturanId', isEqualTo: hedef).snapshots()
            : db
                .collection('cagrilar')
                .where('olusturanId', isEqualTo: hedef)
                .where('durum', whereIn: yayindakiDurumlar)
                .snapshots(),
        builder: (context, s) {
          final docs = s.data?.docs ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          final cozulen = docs.where((d) => d.data()['durum'] == 'cozuldu').length;
          return ListView(padding: const EdgeInsets.all(16), children: [
            _ust(context, tamAd, rol == 'yonetici' ? 'Admin' : 'Kullanıcı', u?['avatar']),
            const SizedBox(height: 12),
            if (kendi && rol == 'ihbarci') _gonulluOl(context),
            const SizedBox(height: 12),
            SekmeyeGelince(child: Row(children: [
              _istatistik(context, '${docs.length}', 'Açtığım çağrı'),
              _istatistik(context, '$cozulen', 'Çözülen çağrı'),
            ])),
            const SizedBox(height: 16),
            if (kendi) ...[_DestekVerdiklerim(uid: hedef), const SizedBox(height: 16)],
            _CagrilarBolumu(hedef: hedef, kendi: kendi),
          ]);
        },
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('gonulluler').doc(hedef).snapshots(),
      builder: (context, gSnap) {
        final g = gSnap.data?.data();
        final adi = (g?['ad'] ?? tamAd).toString();
        final gorunenAd = kendi && tamAd.isNotEmpty ? tamAd : (adi.isEmpty ? 'Yardım sever' : adi);
        final puan = (g?['puan'] as num?)?.toInt() ?? 0;
        final cozulen = (g?['cozulen'] as num?)?.toInt() ?? 0;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection('degerlendirmeler').where('gonulluId', isEqualTo: hedef).snapshots(),
          builder: (context, dSnap) {
            final yorumlar = [...?dSnap.data?.docs];
            int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
              final t = d.data()['tarih'];
              return t is Timestamp ? t.millisecondsSinceEpoch : 0;
            }
            yorumlar.sort((a, b) => ms(b).compareTo(ms(a)));
            double toplam = 0;
            for (final d in yorumlar) {
              toplam += ((d.data()['puan'] as num?) ?? 0).toDouble();
            }
            final ort = yorumlar.isEmpty ? 0.0 : toplam / yorumlar.length;
            return ListView(padding: const EdgeInsets.all(16), children: [
              _ust(context, gorunenAd, 'Yardım sever', (kendi ? u : g)?['avatar']),
              const SizedBox(height: 12),
              if (kendi && u?['onayli'] != true) _gonulluOl(context),
              const SizedBox(height: 12),
              SekmeyeGelince(child: Row(children: [
                _istatistik(context, '$puan', 'Puan'),
                _istatistik(context, '$cozulen', 'Çözülen çağrı'),
                _istatistik(context, yorumlar.isEmpty ? '–' : ort.toStringAsFixed(1), '${yorumlar.length} değerlendirme',
                    alt: yorumlar.isEmpty ? null : Yildizlar(deger: ort, boyut: 14)),
              ])),
              const SizedBox(height: 16),
              _UstlenilenCagrilar(hedef: hedef),
              const SizedBox(height: 16),
              if (kendi) ...[_DestekVerdiklerim(uid: hedef), const SizedBox(height: 16)],
              _CagrilarBolumu(hedef: hedef, kendi: kendi),
              const SizedBox(height: 16),
              Text('Değerlendirmeler', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (yorumlar.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: BosEkran(
                        ikon: Icons.rate_review_outlined,
                        baslik: 'Henüz değerlendirme yok',
                        aciklama: 'Çağrıyı açan kişiler çağrı kapandıktan sonra yorum bırakabilir.'))
              else
                for (final d in yorumlar)
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Yildizlar(deger: ((d.data()['puan'] as num?) ?? 0).toDouble()),
                        if ((d.data()['yorum'] ?? '').toString().isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 6), child: Text(d.data()['yorum'])),
                        const SizedBox(height: 6),
                        Text('${d.data()['yazanAd'] ?? ''}  •  ${d.data()['cagriBaslik'] ?? ''}  •  ${tarihYaz(d.data()['tarih'])}',
                            style: TextStyle(fontSize: 12, color: tema.onSurfaceVariant)),
                      ]),
                    ),
                  ),
            ]);
          },
        );
      },
    );
  }
}

Future<void> _cikisOnayi(BuildContext context) async {
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Çıkış yap'),
      content: const Text('Çıkış yapmak istediğine emin misin?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çıkış yap')),
      ],
    ),
  );
  if (onay == true) await FirebaseAuth.instance.signOut();
}

/// Gönüllünün şu an üstlendiği ve daha önce üstlendiği çağrılar (herkese açık)
class _UstlenilenCagrilar extends StatelessWidget {
  final String hedef;
  const _UstlenilenCagrilar({required this.hedef});

  Widget _satir(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final c = d.data();
    final tema = Theme.of(context).colorScheme;
    final durum = (c['durum'] ?? 'bekliyor').toString();
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
      child: ListTile(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CagriDetayEkrani(cagriId: d.id))),
        leading: CircleAvatar(
            backgroundColor: tema.primaryContainer,
            child: Icon(kategoriIkonu(c['kategori']), color: tema.onPrimaryContainer)),
        title: Text((c['baslik'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${c['adres'] ?? ''}'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: durumRengi(durum), borderRadius: BorderRadius.circular(20)),
          child: Text(durumAdi(durum),
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('cagrilar')
          .where('ustlenenId', isEqualTo: hedef)
          .where('durum', whereIn: yayindakiDurumlar)
          .snapshots(),
      builder: (context, s) {
        final docs = [...?s.data?.docs];
        int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
          final t = d.data()['tarih'];
          return t is Timestamp ? t.millisecondsSinceEpoch : 0;
        }
        docs.sort((a, b) => ms(b).compareTo(ms(a)));
        final aktif = docs.where((d) => d.data()['durum'] != 'cozuldu').toList();
        final eski = docs.where((d) => d.data()['durum'] == 'cozuldu').toList();
        Widget baslik(String t) => Padding(
            padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: Theme.of(context).textTheme.titleMedium));
        Widget bos(String t) =>
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(color: tema.onSurfaceVariant)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          baslik('Şu an üstlendiği çağrılar'),
          if (aktif.isEmpty) bos('Şu an üstlendiği çağrı yok.') else for (final d in aktif) _satir(context, d),
          const SizedBox(height: 8),
          baslik('Daha önce üstlendiği çağrılar'),
          if (eski.isEmpty) bos('Henüz tamamlanmış çağrı yok.') else for (final d in eski) _satir(context, d),
        ]);
      },
    );
  }
}

/// Kendi profilimde: "Yardım et" ile katıldığım çağrılar ve destek verdiğim gönüllüler
class _DestekVerdiklerim extends StatelessWidget {
  final String uid;
  const _DestekVerdiklerim({required this.uid});

  (String, Color) _rozet(ColorScheme tema, Map<String, dynamic> y, String? cagriDurum) {
    switch (y['durum']) {
      case 'onaylandi':
        return ('+${y['puan'] ?? 0} puan', durumRengi('cozuldu'));
      case 'onay_bekliyor':
        return ('Onay bekliyor', durumRengi('onay_bekliyor'));
      case 'reddedildi':
        return ('Düzeltme istendi', tema.error);
      default:
        return cagriDurum == 'cozuldu'
            ? ('Fotoğraf gönder', durumRengi('bekliyor'))
            : ('Destek veriyorsun', durumRengi('ilgileniliyor'));
    }
  }

  Widget _satir(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final y = d.data();
    final tema = Theme.of(context).colorScheme;
    final cagriId = (y['cagriId'] ?? '').toString();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('cagrilar').doc(cagriId).snapshots(),
      builder: (context, s) {
        final c = s.data?.data();
        final (yazi, renk) = _rozet(tema, y, c?['durum']?.toString());
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
          child: ListTile(
            onTap: c == null
                ? null
                : () => Navigator.push(context, MaterialPageRoute(builder: (_) => CagriDetayEkrani(cagriId: cagriId))),
            leading: CircleAvatar(
                backgroundColor: tema.primaryContainer,
                child: Icon(kategoriIkonu(c?['kategori']), color: tema.onPrimaryContainer)),
            title: Text((y['cagriBaslik'] ?? c?['baslik'] ?? '').toString(),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(c == null
                ? 'Çağrı silinmiş'
                : 'Gönüllü: ${c['ustlenenAd'] ?? '—'}  •  ${tarihYaz(y['tarih'])}'),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(20)),
              child: Text(yazi, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('yardimlar').where('uid', isEqualTo: uid).snapshots(),
      builder: (context, s) {
        final docs = [...?s.data?.docs];
        int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
          final t = d.data()['tarih'];
          return t is Timestamp ? t.millisecondsSinceEpoch : 0;
        }
        docs.sort((a, b) => ms(b).compareTo(ms(a)));
        final aktif = docs.where((d) => d.data()['durum'] != 'onaylandi').toList();
        final biten = docs.where((d) => d.data()['durum'] == 'onaylandi').toList();
        Widget baslik(String t) => Padding(
            padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: Theme.of(context).textTheme.titleMedium));
        Widget bos(String t) =>
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(color: tema.onSurfaceVariant)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          baslik('Şu an destek verdiğim çağrılar'),
          if (aktif.isEmpty)
            bos('Gönüllülerin “yardıma açık” çağrılarında “Yardım et”e basınca burada görünür.')
          else
            for (final d in aktif) _satir(context, d),
          const SizedBox(height: 8),
          baslik('Destek verdiğim çağrılar'),
          if (biten.isEmpty) bos('Henüz onaylanmış yardımın yok.') else for (final d in biten) _satir(context, d),
        ]);
      },
    );
  }
}

/// Gönüllü olmayan bir kullanıcının herkese açık profili (sadece ad ve açtığı çağrılar)
class _HerkesProfili extends StatelessWidget {
  final String hedef, ad;
  const _HerkesProfili({required this.hedef, required this.ad});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('profiller').doc(hedef).snapshots(),
      builder: (context, s) {
        final p = s.data?.data();
        final admin = p?['admin'] == true;
        return ListView(padding: const EdgeInsets.all(16), children: [
          Column(children: [
            AvatarYuvarlak(foto: p?['avatar'], ad: ad, yaricap: 44),
            const SizedBox(height: 10),
            Text(ad, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Chip(
              label: Text(admin ? 'Admin' : 'Kullanıcı',
                  style: admin ? const TextStyle(color: Colors.red, fontWeight: FontWeight.w800) : null),
            ),
          ]),
          const SizedBox(height: 16),
          _CagrilarBolumu(hedef: hedef, kendi: false),
        ]);
      },
    );
  }
}

/// Kullanıcının açtığı çağrılar (herkese açık). Kendi profilinde iptal edilebilir.
class _CagrilarBolumu extends StatelessWidget {
  final String hedef;
  final bool kendi;
  const _CagrilarBolumu({required this.hedef, required this.kendi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      // Başkasının profilinde sadece yayındaki çağrılar (yayınlanmamışları sadece sahibi görür)
      stream: kendi
          ? FirebaseFirestore.instance.collection('cagrilar').where('olusturanId', isEqualTo: hedef).snapshots()
          : FirebaseFirestore.instance
              .collection('cagrilar')
              .where('olusturanId', isEqualTo: hedef)
              .where('durum', whereIn: yayindakiDurumlar)
              .snapshots(),
      builder: (context, s) {
        final docs = [...?s.data?.docs];
        int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
          final t = d.data()['tarih'];
          return t is Timestamp ? t.millisecondsSinceEpoch : 0;
        }
        docs.sort((a, b) => ms(b).compareTo(ms(a)));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(kendi ? 'Çağrılarım' : 'Açtığı çağrılar', style: Theme.of(context).textTheme.titleMedium),
          ),
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(kendi ? 'Henüz çağrı açmadın.' : 'Henüz çağrı açmamış.',
                  style: TextStyle(color: tema.onSurfaceVariant)),
            ),
          for (final d in docs)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(children: [
                  ListTile(
                    onTap: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => CagriDetayEkrani(cagriId: d.id))),
                    leading: CircleAvatar(
                        backgroundColor: tema.primaryContainer,
                        child: Icon(kategoriIkonu(d.data()['kategori']), color: tema.onPrimaryContainer)),
                    title: Text((d.data()['baslik'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${d.data()['adres'] ?? ''}  •  ${tarihYaz(d.data()['tarih'])}'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: durumRengi((d.data()['durum'] ?? 'bekliyor').toString()),
                          borderRadius: BorderRadius.circular(20)),
                      child: Text(durumAdi('${d.data()['durum'] ?? 'bekliyor'}'),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  if (kendi && (d.data()['durum'] == 'bekliyor' || d.data()['durum'] == 'ilgileniliyor'))
                    Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(spacing: 4, children: [
                        if (d.data()['durum'] == 'bekliyor')
                          TextButton.icon(
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Düzenle'),
                            onPressed: () => cagriDuzenle(context, d),
                          ),
                        TextButton.icon(
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Çağrıyı iptal et'),
                          onPressed: () => cagriIptalEt(context, d),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
        ]);
      },
    );
  }
}
