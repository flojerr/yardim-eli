import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'asistan.dart';
import 'cagri_bitir.dart';
import 'cagri_olustur.dart';
import 'animasyonlar.dart';
import 'ayarlar_ekrani.dart';
import 'bildirimler.dart';
import 'degerlendirme.dart';
import 'destek_ekrani.dart' show destekTalebiAc;
import 'gonullu_basvuru.dart';
import 'gorev_kurallari.dart';
import 'hesap_dogrulama.dart';
import 'konum_sec.dart' show mevcutKonumAl;
import 'yorumlar_ekrani.dart';
import 'package:geolocator/geolocator.dart';
import 'harita_ekrani.dart';
import 'profil_ekrani.dart';
import 'yardim_ekibi.dart';
import 'yardimcilar.dart';

class CagriListesi extends StatefulWidget {
  const CagriListesi({super.key});

  @override
  State<CagriListesi> createState() => _CagriListesiState();
}

class _CagriListesiState extends State<CagriListesi> {
  String? _durum;
  String? _kategori;
  String _sirala = 'yeni'; // yeni, eski, yakin
  bool _yildizli = false;
  double? _lat, _lng;
  bool _konumAliniyor = false;

  Widget _chipSatiri(Map<String, String> secenekler, String? secili, void Function(String?) degis) {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final e in secenekler.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 5, bottom: 5),
              child: FilterChip(
                label: Text(e.value),
                selected: secili == e.key,
                onSelected: (s) => degis(s ? e.key : null),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _siralaSec(String v) async {
    if (v != 'yakin') {
      setState(() => _sirala = v);
      return;
    }
    if (_lat == null) {
      setState(() => _konumAliniyor = true);
      try {
        final k = await mevcutKonumAl();
        _lat = k.latitude;
        _lng = k.longitude;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Konum alınamadı: $e')));
        }
        if (mounted) setState(() => _konumAliniyor = false);
        return;
      }
      if (!mounted) return;
      setState(() => _konumAliniyor = false);
    }
    setState(() => _sirala = v);
  }

  Widget _siralaSatiri() {
    Widget chip(String k, String e) => Padding(
          padding: const EdgeInsets.only(right: 8, top: 5, bottom: 5),
          child: ChoiceChip(label: Text(e), selected: _sirala == k, onSelected: (_) => _siralaSec(k)),
        );
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          chip('yeni', 'En yeni'),
          chip('eski', 'En eski'),
          chip('yakin', _konumAliniyor ? 'Konum alınıyor…' : 'En yakın'),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 5, bottom: 5),
            child: FilterChip(
              avatar: Icon(Icons.star_rounded, size: 18, color: Colors.amber.shade700),
              label: const Text('Takip ettiklerim'),
              selected: _yildizli,
              onSelected: (v) => setState(() => _yildizli = v),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').doc(uid).snapshots(),
      builder: (context, userSnap) {
        final k = userSnap.data?.data();
        final rol = (k?['rol'] ?? 'ihbarci') as String;
        final ad = (k?['gorunenAd'] ?? k?['ad'] ?? '').toString();
        final telefon = (k?['telefon'] ?? '').toString();
        final onayli = k?['onayli'] == true;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Çağrılar'),
            actions: [
              IconButton(
                icon: const Icon(Icons.support_agent),
                tooltip: 'Yardım asistanı',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AsistanEkrani())),
              ),
              const BildirimZili(),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ayarlar',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AyarlarEkrani())),
              ),
              IconButton(
                icon: const Icon(Icons.map_outlined),
                tooltip: 'Harita',
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const HaritaEkrani())),
              ),
            ],
          ),
          floatingActionButton: rol != 'yonetici'
              ? Belir(
                  gecikme: const Duration(milliseconds: 350),
                  kayma: const Offset(0, 1.2),
                  sure: const Duration(milliseconds: 600),
                  child: FloatingActionButton.extended(
                  icon: const Icon(Icons.add),
                  label: const Text('Yardım İste'),
                  onPressed: () async {
                    if (!await hesapOnayIste(context, k, 'Çağrı açmak')) return;
                    if (!context.mounted) return;
                    // Spam önlemi: açık çağrı ve bekleme süresi sınırı
                    final engel = await cagriSiniriKontrol(uid, k);
                    if (!context.mounted) return;
                    if (engel != null) {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          icon: const Icon(Icons.hourglass_bottom, size: 36),
                          title: const Text('Şu an yeni çağrı açamazsın'),
                          content: Text(engel),
                          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tamam'))],
                        ),
                      );
                      return;
                    }
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CagriOlustur(kullaniciAdi: ad)));
                  },
                ))
              : null,
          body: Column(
            children: [
              DogrulamaSeridi(u: k),
              if (rol == 'gonullu' && !onayli)
                Container(
                  width: double.infinity,
                  color: Colors.amber.shade200,
                  padding: const EdgeInsets.all(10),
                  child: const Text(
                    'Gönüllü yetkin şu an aktif değil. Profil sekmesinden yeniden başvurabilirsin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black87, fontSize: 13),
                  ),
                ),
              _chipSatiri(Map<String, String>.from(durumlar), _durum, (v) => setState(() => _durum = v)),
              _chipSatiri({for (final x in kategoriler) x: x}, _kategori, (v) => setState(() => _kategori = v)),
              _siralaSatiri(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: db.collection('yildizlar').where('uid', isEqualTo: uid).snapshots(),
                  builder: (context, ys) {
                    final yildizSet = <String>{for (final y in ys.data?.docs ?? []) (y.data()['cagriId'] ?? '').toString()};
                    // Kendi çağrılarımdan yönetici onayı bekleyenler ya da yayınlanmayanlar (sadece bana görünür)
                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: db
                      .collection('cagrilar')
                      .where('olusturanId', isEqualTo: uid)
                      .where('durum', whereIn: ['inceleme', 'yayin_red']).snapshots(),
                  builder: (context, bs) {
                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  // Ana sayfada sadece yönetici onayından geçmiş (yayındaki) çağrılar
                  stream: db.collection('cagrilar').where('durum', whereIn: yayindakiDurumlar).snapshots(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return const BosEkran(ikon: Icons.error_outline, baslik: 'Çağrılar yüklenemedi');
                    }
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                    int tarihMs(QueryDocumentSnapshot<Map<String, dynamic>> d) {
                      final t = d.data()['tarih'];
                      return t is Timestamp ? t.millisecondsSinceEpoch : 1 << 50;
                    }
                    final tumu = [...snap.data!.docs]..sort((a, b) => tarihMs(b).compareTo(tarihMs(a)));
                    final bekleyenlerim = [...?bs.data?.docs]..sort((a, b) => tarihMs(b).compareTo(tarihMs(a)));
                    final liste = tumu.where((d) {
                      final c = d.data();
                      if (_durum != null && (c['durum'] ?? 'bekliyor') != _durum) return false;
                      if (_kategori != null && c['kategori'] != _kategori) return false;
                      if (_yildizli && !yildizSet.contains(d.id)) return false;
                      return true;
                    }).toList();
                    // Yayın onayı bekleyen ya da yayınlanmayan kendi çağrılarım en üstte (filtre yokken)
                    if (_durum == null && !_yildizli) {
                      liste.insertAll(
                          0, bekleyenlerim.where((d) => _kategori == null || d.data()['kategori'] == _kategori));
                    }
                    final mesafe = <String, double>{};
                    if (_sirala == 'eski') {
                      liste.sort((a, b) {
                        int ms(QueryDocumentSnapshot<Map<String, dynamic>> d) {
                          final t = d.data()['tarih'];
                          return t is Timestamp ? t.millisecondsSinceEpoch : 1 << 50;
                        }
                        return ms(a).compareTo(ms(b));
                      });
                    } else if (_sirala == 'yakin' && _lat != null && _lng != null) {
                      for (final d in liste) {
                        final c = d.data();
                        if (c['lat'] is num && c['lng'] is num) {
                          mesafe[d.id] = Geolocator.distanceBetween(
                              _lat!, _lng!, (c['lat'] as num).toDouble(), (c['lng'] as num).toDouble());
                        }
                      }
                      liste.sort((a, b) => (mesafe[a.id] ?? double.infinity).compareTo(mesafe[b.id] ?? double.infinity));
                    }
                    if (liste.isEmpty) {
                      return BosEkran(
                        ikon: Icons.inbox_outlined,
                        baslik: (_durum != null || _kategori != null)
                            ? 'Bu filtreyle eşleşen çağrı yok'
                            : 'Henüz çağrı yok',
                        aciklama: 'Yardıma ihtiyacın varsa “Yardım İste”ye bas.',
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                      itemCount: liste.length,
                      itemBuilder: (context, i) => Belir(
                          key: ValueKey(liste[i].id),
                          sira: i,
                          child: _Kart(
                              doc: liste[i],
                              uid: uid,
                              rol: rol,
                              ad: ad,
                              telefon: telefon,
                              onayli: onayli,
                              kullanici: k,
                              mesafe: mesafe[liste[i].id])),
                    );
                  },
                );
                  },
                );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Kart extends StatelessWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final String uid, rol, ad, telefon;
  final bool onayli;
  final Map<String, dynamic>? kullanici; // giriş yapan kişinin users kaydı
  final double? mesafe; // metre
  const _Kart(
      {required this.doc,
      required this.uid,
      required this.rol,
      required this.ad,
      required this.telefon,
      required this.onayli,
      required this.kullanici,
      this.mesafe});

  @override
  Widget build(BuildContext context) {
    final c = doc.data()!;
    final tema = Theme.of(context).colorScheme;
    final durum = (c['durum'] ?? 'bekliyor') as String;
    final ustlenen = c['ustlenenId'] == uid;
    final sahibi = c['olusturanId'] == uid;
    final renk = durumRengi(durum);
    void hata(Object e) =>
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${hataMetni(e)}')));

    final butonlar = <Widget>[];
    if (durum == 'bekliyor' && !sahibi && rol != 'yonetici') {
      butonlar.add(FilledButton.icon(
        icon: const Icon(Icons.handshake_outlined),
        label: const Text('Üstlen'),
        onPressed: () async {
          if (!await hesapOnayIste(context, kullanici, 'Çağrı üstlenmek')) return;
          if (!context.mounted) return;
          if (rol != 'gonullu' || !onayli) {
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                icon: const Icon(Icons.volunteer_activism, size: 36),
                title: const Text('Gönüllü olmalısınız'),
                content: Text(rol == 'gonullu'
                    ? 'Gönüllü başvurun henüz onaylanmadı. Onaylanınca bu çağrıyı yanıtlayabilirsin.'
                    : 'Bu çağrıyı yanıtlayabilmek için gönüllü olmalısınız.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const GonulluBasvuru()));
                    },
                    child: const Text('Gönüllü ol'),
                  ),
                ],
              ),
            );
            return;
          }
          if (!await gorevKurallariniOnayla(context, yardimci: false)) return;
          try {
            // Üstlenme ve kural onayı anı sunucu saatiyle kayda geçer; 24 saatlik görev süresi buradan başlar
            await doc.reference
                .update({
                  'durum': 'ilgileniliyor',
                  'ustlenenId': uid,
                  'ustlenenAd': ad,
                  'ustlenmeTarih': FieldValue.serverTimestamp(),
                  'kuralOnayTarih': FieldValue.serverTimestamp(),
                  // Önceki gönüllüye verilmiş ek süre yeni göreve taşınmaz
                  'gorevBitis': FieldValue.delete(),
                  'ekSureNotu': FieldValue.delete(),
                })
                .timeout(agSuresi);
            if (context.mounted) {
              basariGoster(context, 'Görev artık sizde!',
                  aciklama: '24 saat içinde tamamlayıp fotoğrafla onaya göndermeyi unutmayın.');
            }
            Bildirim.gonder(c['olusturanId'], 'Çağrın üstlenildi',
                '$ad “${c['baslik'] ?? ''}” çağrını üstlendi.', tur: 'ustlenildi', cagriId: doc.id);
            Bildirim.yildizlilara(doc.id, 'Takip ettiğin çağrı üstlenildi',
                '“${c['baslik'] ?? ''}” çağrısını $ad üstlendi.',
                tur: 'ustlenildi', haric: <String>{(c['olusturanId'] ?? '').toString()});
            try {
              await FirebaseFirestore.instance
                  .collection('iletisim')
                  .doc(doc.id)
                  .update({'ustlenenId': uid, 'ustlenenTelefon': telefon})
                  .timeout(agSuresi);
            } catch (_) {}
          } catch (e) {
            hata(e);
          }
        },
      ));
    }
    if (ustlenen && durum == 'ilgileniliyor') {
      butonlar.add(FilledButton.icon(
        icon: const Icon(Icons.task_alt),
        label: const Text('Çağrıyı bitir'),
        onPressed: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => CagriBitir(cagri: doc))),
      ));
    }
    // Düzenleme sadece gönüllü üstlenmeden önce yapılabilir; düzenlenen çağrı yeniden yayın onayına düşer
    if (sahibi && (durum == 'bekliyor' || durum == 'inceleme' || durum == 'yayin_red')) {
      butonlar.add(OutlinedButton.icon(
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Düzenle'),
        onPressed: () => cagriDuzenle(context, doc),
      ));
    }
    if (sahibi && (durum == 'bekliyor' || durum == 'ilgileniliyor' || durum == 'inceleme' || durum == 'yayin_red')) {
      butonlar.add(OutlinedButton.icon(
        icon: const Icon(Icons.cancel_outlined),
        label: const Text('İptal et'),
        onPressed: () => cagriIptalEt(context, doc),
      ));
    }
    // Yönetici her çağrıyı uygulamadan silebilir; düğme sadece yöneticiye görünür
    if (rol == 'yonetici') {
      butonlar.add(OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade400, side: BorderSide(color: Colors.red.shade400)),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Sil'),
        onPressed: () => cagriYoneticiSil(context, doc),
      ));
    }
    if (ustlenen && durum == 'ilgileniliyor') {
      butonlar.add(OutlinedButton.icon(
        icon: const Icon(Icons.undo),
        label: const Text('Çağrıyı bırak'),
        onPressed: () => _birak(context, doc, uid, c),
      ));
    }
    if (ustlenen && durum == 'onay_bekliyor') {
      butonlar.add(Text('Yönetici onayı bekleniyor', style: TextStyle(color: renk)));
    }
    if (sahibi && durum == 'cozuldu') {
      butonlar.add(c['degerlendirildi'] == true
          ? Text('Değerlendirdin ✓', style: TextStyle(color: tema.onSurfaceVariant))
          : FilledButton.tonalIcon(
              icon: const Icon(Icons.star_rounded),
              label: const Text('Yardım severi değerlendir'),
              onPressed: () => showDialog(
                  context: context, builder: (_) => DegerlendirmeDialog(cagri: doc, yazanAd: ad)),
            ));
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16), side: BorderSide(color: tema.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                    backgroundColor: tema.primaryContainer,
                    child: Icon(kategoriIkonu(c['kategori']), color: tema.onPrimaryContainer)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c['baslik'] ?? '',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      Text(c['kategori'] ?? '', style: TextStyle(color: tema.primary, fontSize: 12)),
                    ],
                  ),
                ),
                if (!sahibi && rol != 'yonetici')
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.flag_outlined, size: 20),
                    tooltip: 'Bildir',
                    onPressed: () => raporPenceresiAc(
                        context,
                        RaporDialog(
                            cagriId: doc.id,
                            baslik: c['baslik'] ?? '',
                            bildirenAd: ad,
                            sahibiId: (c['olusturanId'] ?? '').toString(),
                            sahibiAd: (c['olusturanAd'] ?? '').toString())),
                  ),
                if (c['aciliyet'] == 'acil')
                  const Padding(
                      padding: EdgeInsets.only(right: 6), child: Icon(Icons.warning_amber_rounded, color: Colors.red)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(20)),
                  child: Text(durumAdi(durum),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            if ((c['aciklama'] ?? '').toString().isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(c['aciklama'])),
            if (c['foto'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(base64Decode(c['foto']),
                      height: 170, width: double.infinity, fit: BoxFit.cover, gaplessPlayback: true),
                ),
              ),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.place_outlined, size: 16, color: tema.onSurfaceVariant),
              const SizedBox(width: 4),
              Expanded(child: Text('${c['adres'] ?? ''}${mesafe == null ? '' : '  •  ${mesafe! < 1000 ? '${mesafe!.round()} m' : '${(mesafe! / 1000).toStringAsFixed(1)} km'}'}')),
              if (c['lat'] != null && c['lng'] != null)
                IconButton(
                  icon: Icon(Icons.map_outlined, color: tema.primary),
                  tooltip: 'Haritada göster',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HaritaEkrani(
                        odakLat: (c['lat'] as num).toDouble(),
                        odakLng: (c['lng'] as num).toDouble(),
                        odakBaslik: c['baslik'] ?? 'Konum',
                      ),
                    ),
                  ),
                ),
            ]),
            InkWell(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ProfilEkrani(
                          uid: sahibi ? null : c['olusturanId']?.toString(), ad: (c['olusturanAd'] ?? '').toString()))),
              child: Text('Çağrıyı açan: ${c['olusturanAd'] ?? ''}',
                  style: TextStyle(color: tema.primary, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            if (yayindakiDurumlar.contains(durum) && durum != 'bekliyor' && (sahibi || ustlenen))
              _EsTelefon(cagriId: doc.id, sahibi: sahibi),
            if (sahibi && (durum == 'inceleme' || durum == 'yayin_red'))
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: durum == 'yayin_red' ? tema.errorContainer : tema.secondaryContainer,
                    borderRadius: BorderRadius.circular(10)),
                child: Text(
                    durum == 'inceleme'
                        ? 'Çağrın yönetici onayı bekliyor. Onaylanınca ana sayfada yayınlanacak; bu sırada sadece sen görüyorsun.'
                        : 'Çağrın yayınlanmadı${(c['redNotu'] ?? '').toString().isNotEmpty ? ': ${c['redNotu']}' : '.'} '
                            'Düzenleyip yeniden gönderebilir ya da iptal edebilirsin.',
                    style: TextStyle(
                        color: durum == 'yayin_red' ? tema.onErrorContainer : tema.onSecondaryContainer)),
              ),
            if (c['ustlenenId'] != null)
              InkWell(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ProfilEkrani(uid: c['ustlenenId']))),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('Yardım sever: ${c['ustlenenAd'] ?? ''}',
                      style: TextStyle(color: tema.primary, fontWeight: FontWeight.w600)),
                ),
              ),
            if (ustlenen && durum == 'ilgileniliyor' && gorevBitis(c) != null) _GorevSuresi(
                  bitis: gorevBitis(c)!,
                  baslik: (c['baslik'] ?? '').toString(),
                  ekSure: c['gorevBitis'] != null,
                  ekSureNotu: c['ekSureNotu']?.toString()),
            YardimBolumu(doc: doc, uid: uid, rol: rol, ad: ad, telefon: telefon, kullanici: kullanici),
            if (ustlenen && durum == 'ilgileniliyor' && c['redNotu'] != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: tema.errorContainer, borderRadius: BorderRadius.circular(10)),
                child: Text('Yönetici düzeltme istedi: ${c['redNotu']}',
                    style: TextStyle(color: tema.onErrorContainer)),
              ),
            if (durum == 'cozuldu' && c['tamamlamaAciklama'] != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: tema.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Yapılan iş  •  ${tarihYaz(c['kapanisTarih'])}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (c['tamamlamaFoto'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(base64Decode(c['tamamlamaFoto']),
                              height: 150, width: double.infinity, fit: BoxFit.cover),
                        ),
                      ),
                    Padding(padding: const EdgeInsets.only(top: 6), child: Text(c['tamamlamaAciklama'])),
                    if (((c['bonusPuan'] as num?) ?? 0) > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            'Ekstra puan: +${c['bonusPuan']} (${(c['bonusEtiketler'] as List?)?.join(', ') ?? ''})',
                            style: TextStyle(color: tema.primary, fontWeight: FontWeight.w600)),
                      ),
                  ],
                ),
              ),
            // Yayınlanmamış çağrıda takip ve yorum yok
            if (yayindakiDurumlar.contains(durum))
            Row(children: [
              if (!sahibi) YildizDugmesi(cagriId: doc.id),
              TextButton.icon(
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Yorumlar'),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => YorumlarEkrani(cagriId: doc.id, baslik: (c['baslik'] ?? '').toString()))),
              ),
            ]),
            if (butonlar.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(alignment: Alignment.centerRight, child: Wrap(spacing: 8, children: butonlar)),
              ),
          ],
        ),
      ),
    );
  }
}

class _EsTelefon extends StatelessWidget {
  final String cagriId;
  final bool sahibi;
  const _EsTelefon({required this.cagriId, required this.sahibi});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('iletisim').doc(cagriId).snapshots(),
      builder: (context, s) {
        final d = s.data?.data();
        if (s.hasError || d == null) return const SizedBox.shrink();
        final tel = (sahibi ? d['ustlenenTelefon'] : d['sahibiTelefon'])?.toString() ?? '';
        final adres = d['tamAdres']?.toString() ?? '';
        if (tel.isEmpty && adres.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (adres.isNotEmpty)
              Row(children: [
                const Icon(Icons.home_outlined, size: 16),
                const SizedBox(width: 4),
                Expanded(child: Text('Tam adres: $adres')),
              ]),
            if (tel.isNotEmpty)
              Row(children: [
                const Icon(Icons.phone_outlined, size: 16),
                const SizedBox(width: 4),
                Text(sahibi ? 'Yardım severin telefonu: $tel' : 'Çağrıyı açanın telefonu: $tel'),
              ]),
          ]),
        );
      },
    );
  }
}

/// Bildir (rapor) penceresini açar. Onaysız hesap bildirim yapamaz:
/// önce e-posta doğrulaması istenir (kurallarda da aynı denetim var).
Future<void> raporPenceresiAc(BuildContext context, RaporDialog pencere) async {
  final uid = FirebaseAuth.instance.currentUser!.uid;
  Map<String, dynamic>? k;
  try {
    k = (await FirebaseFirestore.instance.collection('users').doc(uid).get().timeout(agSuresi)).data();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hataMetni(e))));
    }
    return;
  }
  if (!context.mounted) return;
  if (!await hesapOnayIste(context, k, 'Bildirim yapmak')) return;
  if (!context.mounted) return;
  await showDialog(context: context, builder: (_) => pencere);
}

class RaporDialog extends StatefulWidget {
  final String cagriId, baslik, bildirenAd;
  final String sahibiId, sahibiAd;
  final String tur; // cagri, yorum, kullanici
  final Map<String, dynamic> ek;
  const RaporDialog(
      {super.key,
      this.cagriId = '',
      this.baslik = '',
      required this.bildirenAd,
      this.sahibiId = '',
      this.sahibiAd = '',
      this.tur = 'cagri',
      this.ek = const {}});

  @override
  State<RaporDialog> createState() => _RaporDialogState();
}

class _RaporDialogState extends State<RaporDialog> {
  List<String> get _sebepler => widget.tur == 'cagri'
      ? const ['Sahte ya da yanıltıcı', 'Uygunsuz içerik', 'Tekrar eden çağrı', 'Diğer']
      : const ['Küfür / hakaret', 'Spam / reklam', 'Uygunsuz içerik', 'Diğer'];
  late String _sebep = _sebepler.first;
  final _aciklama = TextEditingController();
  bool _bekle = false;
  String? _hata;

  Future<void> _gonder() async {
    setState(() {
      _bekle = true;
      _hata = null;
    });
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final belgeId = widget.tur == 'yorum'
          ? 'y_${widget.ek['yorumId']}_$uid'
          : widget.tur == 'kullanici'
              ? 'k_${widget.ek['hedefId']}_$uid'
              : '${widget.cagriId}_$uid';
      await FirebaseFirestore.instance.collection('raporlar').doc(belgeId).set({
        'tur': widget.tur,
        if (widget.tur == 'cagri') ...{
          'cagriId': widget.cagriId,
          'cagriBaslik': widget.baslik,
          'cagriSahibiId': widget.sahibiId,
          'cagriSahibiAd': widget.sahibiAd,
        } else
          ...widget.ek,
        'bildirenId': uid,
        'bildirenAd': widget.bildirenAd,
        'sebep': _sebep,
        'aciklama': _aciklama.text.trim(),
        'durum': 'acik',
        'tarih': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 20));
      if (!mounted) return;
      final m = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      m.showSnackBar(const SnackBar(content: Text('Bildirimin yöneticiye iletildi.')));
    } catch (e) {
      if (mounted) {
        setState(() {
          _bekle = false;
          _hata = e.toString().contains('permission-denied')
              ? 'Bunu daha önce bildirmiş olabilirsin.'
              : 'Gönderilemedi: ${hataMetni(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.tur == 'yorum'
          ? 'Yorumu bildir'
          : widget.tur == 'kullanici'
              ? 'Kullanıcıyı bildir'
              : 'Çağrıyı bildir'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final x in _sebepler)
              ChoiceChip(label: Text(x), selected: _sebep == x, onSelected: (_) => setState(() => _sebep = x)),
          ]),
          const SizedBox(height: 10),
          TextField(
            controller: _aciklama,
            maxLines: 3,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)', border: OutlineInputBorder()),
          ),
          if (_hata != null) Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _bekle ? null : () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: _bekle ? null : _gonder, child: const Text('Bildir')),
      ],
    );
  }
}

class CagriDetayEkrani extends StatelessWidget {
  final String cagriId;
  const CagriDetayEkrani({super.key, required this.cagriId});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Çağrı')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: db.collection('users').doc(uid).snapshots(),
        builder: (context, us) {
          final k = us.data?.data();
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: db.collection('cagrilar').doc(cagriId).snapshots(),
            builder: (context, cs) {
              if (cs.hasError) return const BosEkran(ikon: Icons.error_outline, baslik: 'Çağrı yüklenemedi');
              if (!cs.hasData) return const Center(child: CircularProgressIndicator());
              if (!cs.data!.exists) {
                return const BosEkran(ikon: Icons.search_off, baslik: 'Bu çağrı artık yok', aciklama: 'Silinmiş olabilir.');
              }
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _Kart(
                    doc: cs.data!,
                    uid: uid,
                    rol: (k?['rol'] ?? 'ihbarci').toString(),
                    ad: (k?['gorunenAd'] ?? k?['ad'] ?? '').toString(),
                    telefon: (k?['telefon'] ?? '').toString(),
                    onayli: k?['onayli'] == true,
                    kullanici: k,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Üstlenen gönüllüye kalan görev süresini gösterir (dakikada bir güncellenir)
class _GorevSuresi extends StatelessWidget {
  final DateTime bitis;
  final String baslik;
  final bool ekSure; // yönetici süreyi değiştirdi mi
  final String? ekSureNotu;
  const _GorevSuresi({required this.bitis, this.baslik = '', this.ekSure = false, this.ekSureNotu});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(minutes: 1), (i) => i),
      builder: (context, _) {
        final kalan = bitis.difference(DateTime.now());
        final kritik = kalan < const Duration(hours: 3);
        final yazi = kritik ? tema.onErrorContainer : tema.onSecondaryContainer;
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
              color: kritik ? tema.errorContainer : tema.secondaryContainer, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Icon(Icons.timer_outlined, size: 20, color: yazi),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  kalan.isNegative
                      ? 'Görev süresi doldu. Gönüllülüğün feshedilecek.'
                      : 'Görev süresi: ${kalanSureYaz(kalan)} kaldı. Bu süre içinde tamamla ya da bırak.',
                  style: TextStyle(color: yazi, fontWeight: FontWeight.w600),
                ),
                if (ekSure)
                  Text(
                    'Yönetici görev süreni güncelledi${ekSureNotu != null && ekSureNotu!.isNotEmpty ? ': $ekSureNotu' : '.'}',
                    style: TextStyle(color: yazi, fontSize: 12.5),
                  ),
                if (!kalan.isNegative)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                          foregroundColor: yazi, padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                      icon: const Icon(Icons.more_time, size: 18),
                      label: const Text('Ek süre iste'),
                      onPressed: () => destekTalebiAc(context,
                          konu: 'Ek süre talebi',
                          mesaj: '“$baslik” görevi için ek süre istiyorum.\nSebep: \nNe kadar süre gerekiyor: '),
                    ),
                  ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

const int _birakmaCezasi = 10;
const int _birakmaSiniri = 3;

/// Üstlenilen çağrıyı bırakır: -10 puan; 3. bırakışta gönüllülük feshedilir.
Future<void> _birak(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc, String uid,
    Map<String, dynamic> c) async {
  final db = FirebaseFirestore.instance;
  final m = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  try {
    final k = (await db.collection('users').doc(uid).get().timeout(const Duration(seconds: 15))).data() ?? {};
    final onceki = (k['birakma'] is num) ? (k['birakma'] as num).toInt() : 0;
    final son = onceki + 1 >= _birakmaSiniri;
    // Veri gelene kadar ekran kapandıysa diyalog açma (kapanmış ekranda açmak çökmeye yol açar)
    if (!nav.mounted) return;
    final onay = await showDialog<bool>(
      context: nav.context,
      builder: (_) => AlertDialog(
        title: const Text('Çağrı bırakılsın mı?'),
        content: Text(
          'Çağrıyı bırakırsan $_birakmaCezasi puan kaybedersin ve çağrı başkası için yeniden açılır.\n\n'
          'Şimdiye kadar bıraktığın çağrı: $onceki/$_birakmaSiniri.'
          '${son ? '\n\nBu, $_birakmaSiniri. bırakışın olacak: gönüllülüğün feshedilir.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(nav.context, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(nav.context, true), child: const Text('Evet, bırak')),
        ],
      ),
    );
    if (onay != true) return;

    final g = await db.collection('gonulluler').doc(uid).get().timeout(agSuresi);
    final bv = await db.collection('basvurular').doc(uid).get().timeout(agSuresi);
    final b = db.batch();
    b.update(doc.reference, {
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
    final yardimcilar = await yardimKayitlariniSil(b, doc.id, 'gonulluId', uid);
    b.update(db.collection('iletisim').doc(doc.id), {'ustlenenId': null, 'ustlenenTelefon': null});
    if (son) {
      b.update(db.collection('users').doc(uid), {
        'puan': FieldValue.increment(-_birakmaCezasi),
        'birakma': 0,
        'rol': 'ihbarci',
        'fesihSayisi': FieldValue.increment(1),
        'fesihTarih': FieldValue.serverTimestamp(),
        'fesihSebep': '$_birakmaSiniri çağrı bırakıldı',
      });
      if (g.exists) b.update(g.reference, {'puan': FieldValue.increment(-_birakmaCezasi), 'aktif': false});
      if (bv.exists && bv.data()?['durum'] == 'onaylandi') {
        b.update(bv.reference, {'durum': 'kaldirildi', 'redNotu': '3 çağrı bırakıldığı için gönüllülüğün feshedildi.'});
      }
      b.set(db.collection('fesihKayitlari').doc(), {
        'uid': uid,
        'ad': (k['gorunenAd'] ?? k['ad'] ?? '').toString(),
        'sebep': 'birakma',
        'aciklama': '$_birakmaSiniri çağrı bırakıldı (son: “${c['baslik'] ?? ''}”)',
        'cagriIdler': [doc.id],
        'isleyen': 'uygulama',
        'tarih': FieldValue.serverTimestamp(),
      });
    } else {
      b.update(db.collection('users').doc(uid),
          {'puan': FieldValue.increment(-_birakmaCezasi), 'birakma': FieldValue.increment(1)});
      if (g.exists) b.update(g.reference, {'puan': FieldValue.increment(-_birakmaCezasi)});
    }
    await b.commit().timeout(const Duration(seconds: 20));
    for (final h in yardimcilar) {
      Bildirim.gonder(h, 'Yardım ettiğin çağrı bırakıldı',
          'Gönüllü “${c['baslik'] ?? ''}” çağrısını bıraktı, yardım kaydın kaldırıldı.',
          tur: 'birakildi', cagriId: doc.id);
    }
    Bildirim.gonder(c['olusturanId'], 'Gönüllü çağrını bıraktı',
        '“${c['baslik'] ?? ''}” çağrın yeniden bekleme listesinde.', tur: 'birakildi', cagriId: doc.id);
    Bildirim.yildizlilara(doc.id, 'Takip ettiğin çağrı yeniden bekliyor',
        'Gönüllü “${c['baslik'] ?? ''}” çağrısını bıraktı.',
        tur: 'birakildi', haric: <String>{(c['olusturanId'] ?? '').toString()});
    m.showSnackBar(SnackBar(
        content: Text(son
            ? 'Çağrı bırakıldı. 3 çağrı bıraktığın için gönüllülüğün feshedildi.'
            : 'Çağrı bırakıldı, $_birakmaCezasi puan düşüldü.')));
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${hataMetni(e)}')));
  }
}

/// Çağrı sahibinin düzenleme ekranı (sadece "bekliyor" durumunda; kurallar da denetler)
void cagriDuzenle(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => CagriOlustur(cagri: doc)));
}

/// Çağrı sahibi çağrısını iptal eder: çağrı, yorumları ve takipleri silinir.
Future<void> cagriIptalEt(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc) async {
  final c = doc.data();
  if (c == null) return;
  final m = ScaffoldMessenger.of(context);
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Çağrı iptal edilsin mi?'),
      content: const Text(
          'Çağrı ve altındaki yorumlar kalıcı olarak silinir. Üstlenen gönüllüye ve takip edenlere haber verilir.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çağrıyı iptal et')),
      ],
    ),
  );
  if (onay != true) return;
  final db = FirebaseFirestore.instance;
  try {
    final baslik = (c['baslik'] ?? '').toString();
    final ustlenen = (c['ustlenenId'] ?? '').toString();
    if (ustlenen.isNotEmpty) {
      await Bildirim.gonder(ustlenen, 'Çağrı iptal edildi', '“$baslik” çağrısı sahibi tarafından iptal edildi.',
          tur: 'iptal');
    }
    await Bildirim.yildizlilara(doc.id, 'Takip ettiğin çağrı iptal edildi', '“$baslik” çağrısı iptal edildi.',
        tur: 'iptal', haric: <String>{ustlenen});
    final yorum = await db.collection('yorumlar').where('cagriId', isEqualTo: doc.id).get().timeout(agSuresi);
    final yildiz = await db.collection('yildizlar').where('cagriId', isEqualTo: doc.id).get().timeout(agSuresi);
    final b = db.batch();
    for (final d in [...yorum.docs, ...yildiz.docs]) {
      b.delete(d.reference);
    }
    final yardimcilar = await yardimKayitlariniSil(b, doc.id, 'sahibiId', FirebaseAuth.instance.currentUser!.uid);
    b.delete(db.collection('iletisim').doc(doc.id));
    b.delete(doc.reference);
    kayitEkle(b,
        islem: 'silme',
        tur: 'cagri',
        hedefId: doc.id,
        baslik: baslik,
        eski: c,
        not: 'Çağrı sahibi iptal etti (${yorum.size} yorum, ${yildiz.size} takip de silindi)');
    await b.commit().timeout(const Duration(seconds: 20));
    for (final h in yardimcilar) {
      Bildirim.gonder(h, 'Yardım ettiğin çağrı iptal edildi', '“$baslik” çağrısı sahibi tarafından iptal edildi.',
          tur: 'iptal');
    }
    m.showSnackBar(const SnackBar(content: Text('Çağrı iptal edildi.')));
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text('İptal edilemedi: ${hataMetni(e)}')));
  }
}

/// Yönetici herhangi bir çağrıyı uygulamadan siler: çağrı, yorumları, takipleri,
/// yardım kayıtları ve iletişim bilgisi silinir; sahibine ve ilgililere haber verilir.
Future<void> cagriYoneticiSil(BuildContext context, DocumentSnapshot<Map<String, dynamic>> doc) async {
  final c = doc.data() ?? {};
  final m = ScaffoldMessenger.of(context);
  final sebep = TextEditingController();
  final onay = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.delete_forever_outlined, size: 32),
      title: const Text('Çağrı silinsin mi?'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Çağrı, yorumları, takipleri ve iletişim bilgisi kalıcı olarak silinir. Bu işlem geri alınamaz.'),
        const SizedBox(height: 12),
        TextField(
          controller: sebep,
          maxLength: 200,
          decoration: const InputDecoration(
              labelText: 'Sebep (çağrı sahibine iletilir)', border: OutlineInputBorder()),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Kalıcı olarak sil'),
        ),
      ],
    ),
  );
  final not = sebep.text.trim();
  sebep.dispose();
  if (onay != true) return;
  final db = FirebaseFirestore.instance;
  try {
    final baslik = (c['baslik'] ?? '').toString();
    final [yorum, yildiz, yardim] = await Future.wait([
      db.collection('yorumlar').where('cagriId', isEqualTo: doc.id).get(),
      db.collection('yildizlar').where('cagriId', isEqualTo: doc.id).get(),
      db.collection('yardimlar').where('cagriId', isEqualTo: doc.id).get(),
    ]).timeout(agSuresi);
    final b = db.batch();
    for (final d in [...yorum.docs, ...yildiz.docs, ...yardim.docs]) {
      b.delete(d.reference);
    }
    b.delete(db.collection('iletisim').doc(doc.id));
    b.delete(db.collection('yardimIletisim').doc(doc.id));
    b.delete(doc.reference);
    kayitEkle(b,
        islem: 'silme',
        tur: 'cagri',
        hedefId: doc.id,
        baslik: baslik,
        eski: c,
        not: [
          'Yönetici uygulamadan sildi (${yorum.size} yorum, ${yildiz.size} takip, ${yardim.size} yardım kaydı da silindi)',
          if (not.isNotEmpty) 'Sebep: $not',
        ].join('. '));
    await b.commit().timeout(const Duration(seconds: 20));
    final ek = not.isEmpty ? '' : ' Sebep: $not';
    final sahip = (c['olusturanId'] ?? '').toString();
    final ustlenen = (c['ustlenenId'] ?? '').toString();
    if (sahip.isNotEmpty) {
      Bildirim.gonder(sahip, 'Çağrın kaldırıldı', '“$baslik” çağrın yönetici tarafından kaldırıldı.$ek', tur: 'iptal');
    }
    final digerleri = <String>{
      if (ustlenen.isNotEmpty) ustlenen,
      ...yardim.docs.map((d) => (d.data()['uid'] ?? '').toString()).where((s) => s.isNotEmpty),
    }..remove(sahip);
    for (final h in digerleri) {
      Bildirim.gonder(h, 'Çağrı kaldırıldı', '“$baslik” çağrısı yönetici tarafından kaldırıldı.', tur: 'iptal');
    }
    m.showSnackBar(const SnackBar(content: Text('Çağrı silindi.')));
  } catch (e) {
    m.showSnackBar(SnackBar(content: Text('Silinemedi: ${hataMetni(e)}')));
  }
}
