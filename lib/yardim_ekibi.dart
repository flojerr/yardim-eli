import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'animasyonlar.dart';
import 'ayarlar.dart';
import 'bildirimler.dart';
import 'gorev_kurallari.dart';
import 'hesap_dogrulama.dart';
import 'yardimcilar.dart';

// "Yardıma açık" çağrılar
//
// Çağrıyı üstlenen gönüllü, çağrıyı yardıma açık olarak işaretleyebilir. Başka kullanıcılar
// "Yardım et" diyerek katılır; gönüllünün telefonunu görür, gönüllü de onların telefonunu görür.
// Çağrı çözülünce yardımcılar fotoğraf ve açıklamayla katkılarını gönderir; yönetici onaylarsa puan alırlar.
//
// Firestore:
//   yardimlar/{cagriId}_{uid}     yardımcının kaydı (durum: katildi → onay_bekliyor → onaylandi / reddedildi)
//   yardimIletisim/{cagriId}      gönüllünün iletişim bilgisi (sadece gönüllü, yardımcılar ve yönetici okur)

const yardimDurumlari = {
  'katildi': 'Yardıma katıldı',
  'onay_bekliyor': 'Onay bekliyor',
  'onaylandi': 'Onaylandı',
  'reddedildi': 'Düzeltme istendi',
};

/// Çağrı kartının içindeki yardım bölümü. Kim baktığına göre farklı şeyler gösterir.
class YardimBolumu extends StatelessWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final String uid, rol, ad, telefon;
  final Map<String, dynamic>? kullanici;
  const YardimBolumu({
    super.key,
    required this.doc,
    required this.uid,
    required this.rol,
    required this.ad,
    required this.telefon,
    required this.kullanici,
  });

  @override
  Widget build(BuildContext context) {
    final c = doc.data()!;
    final durum = (c['durum'] ?? 'bekliyor').toString();
    final ustlenen = c['ustlenenId'] == uid;
    final sahibi = c['olusturanId'] == uid;
    final acik = c['yardimaAcik'] == true && durum == 'ilgileniliyor';

    if (ustlenen && durum != 'bekliyor') return _GonulluGorunumu(doc: doc, uid: uid, ad: ad, telefon: telefon);
    if (sahibi || rol == 'yonetici' || c['ustlenenId'] == null) {
      return acik ? const _AcikEtiketi() : const SizedBox.shrink();
    }
    // Diğer kullanıcılar: kendi yardım kaydına göre
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('yardimlar').doc('${doc.id}_$uid').snapshots(),
      builder: (context, s) {
        final y = s.data?.data();
        if (y == null) {
          if (!acik) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const _AcikEtiketi(),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.groups_outlined),
                label: const Text('Yardım et'),
                onPressed: () => _katil(context, c),
              ),
            ),
          ]);
        }
        return _YardimciGorunumu(doc: doc, yardim: y);
      },
    );
  }

  Future<void> _katil(BuildContext context, Map<String, dynamic> c) async {
    if (!await hesapOnayIste(context, kullanici, 'Çağrıya yardım etmek')) return;
    if (!context.mounted) return;
    final onay = await gorevKurallariniOnayla(context,
        yardimci: true,
        ekBilgi: '“${c['ustlenenAd'] ?? 'Gönüllü'}” bu çağrıyla ilgileniyor ve yardım arıyor. '
            'Gönüllü de senin telefonunu ($telefon) görecek.');
    if (!onay || !context.mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance.collection('yardimlar').doc('${doc.id}_$uid').set({
        'cagriId': doc.id,
        'cagriBaslik': (c['baslik'] ?? '').toString(),
        'uid': uid,
        'ad': ad,
        'telefon': telefon,
        'gonulluId': c['ustlenenId'],
        'sahibiId': c['olusturanId'],
        'durum': 'katildi',
        'tarih': FieldValue.serverTimestamp(),
        'kuralOnayTarih': FieldValue.serverTimestamp(),
      }).timeout(agSuresi);
      Bildirim.gonder(c['ustlenenId'], 'Çağrına yardımcı katıldı',
          '$ad “${c['baslik'] ?? ''}” çağrısında sana yardım etmek istiyor.', tur: 'yardim', cagriId: doc.id);
      if (context.mounted) {
        basariGoster(context, 'Ekibe katıldınız!', aciklama: 'Gönüllünün iletişim bilgisi çağrı kartında.');
      }
    } catch (e) {
      Ses.hata();
      m.showSnackBar(SnackBar(content: Text('Katılamadın: ${hataMetni(e)}')));
    }
  }
}

class _AcikEtiketi extends StatelessWidget {
  const _AcikEtiketi();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(Icons.campaign_outlined, size: 18, color: tema.tertiary),
        const SizedBox(width: 4),
        Text('Yardıma açık: gönüllü destek arıyor',
            style: TextStyle(color: tema.tertiary, fontWeight: FontWeight.w600, fontSize: 13)),
      ]),
    );
  }
}

/// Çağrıyı üstlenen gönüllünün gördüğü kısım: yardıma aç/kapat ve katılanların listesi.
class _GonulluGorunumu extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final String uid, ad, telefon;
  const _GonulluGorunumu({required this.doc, required this.uid, required this.ad, required this.telefon});

  @override
  State<_GonulluGorunumu> createState() => _GonulluGorunumuState();
}

class _GonulluGorunumuState extends State<_GonulluGorunumu> {
  bool _bekle = false;

  Future<void> _degistir(bool ac) async {
    setState(() => _bekle = true);
    final db = FirebaseFirestore.instance;
    try {
      final b = db.batch();
      b.update(widget.doc.reference, {'yardimaAcik': ac});
      if (ac) {
        // Katılanlar gönüllüye bu kayıttan ulaşır
        b.set(db.collection('yardimIletisim').doc(widget.doc.id), {
          'cagriId': widget.doc.id,
          'gonulluId': widget.uid,
          'gonulluAd': widget.ad,
          'gonulluTelefon': widget.telefon,
        });
      }
      await b.commit().timeout(agSuresi);
      Ses.tik();
      if (ac) {
        final c = widget.doc.data() ?? {};
        Bildirim.yildizlilara(widget.doc.id, 'Takip ettiğin çağrı yardım arıyor',
            '“${c['baslik'] ?? ''}” çağrısındaki gönüllü destek istiyor.',
            tur: 'yardim', haric: <String>{(c['olusturanId'] ?? '').toString()});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Değiştirilemedi: ${hataMetni(e)}')));
      }
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.doc.data()!;
    final durum = (c['durum'] ?? '').toString();
    final tema = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (durum == 'ilgileniliyor')
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          secondary: const Icon(Icons.campaign_outlined),
          title: const Text('Yardıma açık'),
          subtitle: const Text('Açarsan başka kullanıcılar bu çağrıda sana yardım edebilir.'),
          value: c['yardimaAcik'] == true,
          onChanged: _bekle ? null : _degistir,
        ),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('yardimlar')
            .where('cagriId', isEqualTo: widget.doc.id)
            .where('gonulluId', isEqualTo: widget.uid)
            .snapshots(),
        builder: (context, s) {
          final liste = s.data?.docs ?? [];
          if (liste.isEmpty) return const SizedBox.shrink();
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: tema.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Yardıma katılanlar (${liste.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
              for (final d in liste)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    const Icon(Icons.person_outline, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('${d.data()['ad'] ?? ''}  •  ${d.data()['telefon'] ?? ''}'
                          '${d.data()['durum'] == 'katildi' ? '' : '  •  ${yardimDurumlari[d.data()['durum']] ?? ''}'}'),
                    ),
                  ]),
                ),
            ]),
          );
        },
      ),
    ]);
  }
}

class _YardimciGorunumu extends StatelessWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final Map<String, dynamic> yardim;
  const _YardimciGorunumu({required this.doc, required this.yardim});

  Future<void> _vazgec(BuildContext context) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yardımdan vazgeçilsin mi?'),
        content: const Text('Gönüllünün iletişim bilgisini artık göremezsin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hayır')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Vazgeç')),
        ],
      ),
    );
    if (onay != true || !context.mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      await FirebaseFirestore.instance
          .collection('yardimlar')
          .doc('${doc.id}_${yardim['uid']}')
          .delete()
          .timeout(agSuresi);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('İşlem yapılamadı: ${hataMetni(e)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    final c = doc.data()!;
    final cagriDurum = (c['durum'] ?? '').toString();
    final durum = (yardim['durum'] ?? 'katildi').toString();
    final butonlar = <Widget>[];
    if (cagriDurum == 'cozuldu' && (durum == 'katildi' || durum == 'reddedildi')) {
      butonlar.add(FilledButton.icon(
        icon: const Icon(Icons.task_alt),
        label: const Text('Yardımımı doğrula'),
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => YardimDogrulaEkrani(cagriId: doc.id, uid: yardim['uid']))),
      ));
    }
    if (durum == 'katildi' && cagriDurum == 'ilgileniliyor') {
      butonlar.add(OutlinedButton.icon(
          icon: const Icon(Icons.logout), label: const Text('Vazgeç'), onPressed: () => _vazgec(context)));
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: tema.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          durum == 'onaylandi'
              ? 'Yardımın onaylandı: +${yardim['puan'] ?? 0} puan ✓'
              : durum == 'onay_bekliyor'
                  ? 'Yardımın gönderildi, yönetici onayı bekleniyor.'
                  : cagriDurum == 'cozuldu'
                      ? 'Çağrı çözüldü! Yaptığın işi gönder, onaylanınca puan kazan.'
                      : 'Bu çağrıda yardım ediyorsun.',
          style: TextStyle(color: tema.onSecondaryContainer, fontWeight: FontWeight.w700),
        ),
        if (durum == 'reddedildi' && yardim['redNotu'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Yönetici düzeltme istedi: ${yardim['redNotu']}', style: TextStyle(color: tema.error)),
          ),
        if (durum != 'onaylandi')
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('yardimIletisim').doc(doc.id).snapshots(),
            builder: (context, s) {
              final i = s.data?.data();
              if (s.hasError || i == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Icon(Icons.phone_outlined, size: 16, color: tema.onSecondaryContainer),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('Gönüllü ${i['gonulluAd'] ?? ''}: ${i['gonulluTelefon'] ?? ''}',
                        style: TextStyle(color: tema.onSecondaryContainer)),
                  ),
                ]),
              );
            },
          ),
        if (butonlar.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(alignment: Alignment.centerRight, child: Wrap(spacing: 8, children: butonlar)),
          ),
      ]),
    );
  }
}

/// Çağrı çözüldükten sonra yardımcının katkısını fotoğraf ve açıklamayla gönderdiği ekran.
class YardimDogrulaEkrani extends StatefulWidget {
  final String cagriId, uid;
  const YardimDogrulaEkrani({super.key, required this.cagriId, required this.uid});

  @override
  State<YardimDogrulaEkrani> createState() => _YardimDogrulaEkraniState();
}

class _YardimDogrulaEkraniState extends State<YardimDogrulaEkrani> {
  final _aciklama = TextEditingController();
  Uint8List? _foto;
  bool _yukleniyor = false;

  @override
  void dispose() {
    _aciklama.dispose();
    super.dispose();
  }

  void _mesaj(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _fotoSec(ImageSource kaynak) async {
    try {
      final dosya = await ImagePicker().pickImage(source: kaynak, maxWidth: 720, maxHeight: 720, imageQuality: 55);
      if (dosya == null) return;
      final bytes = await dosya.readAsBytes();
      if (bytes.length > 300 * 1024) return _mesaj('Fotoğraf çok büyük, başka bir fotoğraf dene.');
      setState(() => _foto = bytes);
    } catch (e) {
      _mesaj('Fotoğraf alınamadı: $e');
    }
  }

  Future<void> _gonder() async {
    if (_foto == null) return _mesaj('Yardım ettiğini gösteren bir fotoğraf ekle.');
    if (_aciklama.text.trim().length < 10) return _mesaj('Ne yaptığını en az 10 karakterle anlat.');
    setState(() => _yukleniyor = true);
    try {
      await FirebaseFirestore.instance.collection('yardimlar').doc('${widget.cagriId}_${widget.uid}').update({
        'durum': 'onay_bekliyor',
        'foto': base64Encode(_foto!),
        'aciklama': _aciklama.text.trim(),
        'gonderimTarih': FieldValue.serverTimestamp(),
        'redNotu': FieldValue.delete(),
      }).timeout(const Duration(seconds: 25));
      if (!mounted) return;
      await basariGoster(context, 'Teşekkürler!', aciklama: 'Yardımınız yönetici onayına gönderildi.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Ses.hata();
      if (mounted) setState(() => _yukleniyor = false);
      _mesaj('Gönderilemedi: ${hataMetni(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Yardımımı doğrula')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Bu çağrıda ne yaptığını anlat ve bir fotoğraf ekle. Yönetici onaylarsa puan kazanırsın.',
              style: TextStyle(color: tema.onSurfaceVariant)),
          const SizedBox(height: 14),
          if (_foto != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(_foto!, height: 220, width: double.infinity, fit: BoxFit.cover),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Kamera'),
                onPressed: _yukleniyor ? null : () => _fotoSec(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galeri'),
                onPressed: _yukleniyor ? null : () => _fotoSec(ImageSource.gallery),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: _aciklama,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Ne yaptın?', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: _yukleniyor ? null : _gonder,
              child: _yukleniyor
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Onaya gönder'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Çağrı bırakılır ya da iptal edilirken yardım kayıtlarını [b] batch'ine silme olarak ekler.
/// Filtre: gönüllü bırakıyorsa `gonulluId`, çağrı sahibi iptal ediyorsa `sahibiId` (kurallar sorguyu buna göre izin verir).
/// Dönen liste: haber verilecek yardımcıların kimlikleri (batch başarılı olunca bildirim gönderilmeli).
Future<List<String>> yardimKayitlariniSil(WriteBatch b, String cagriId, String alan, String benimId) async {
  final db = FirebaseFirestore.instance;
  final s = await db
      .collection('yardimlar')
      .where('cagriId', isEqualTo: cagriId)
      .where(alan, isEqualTo: benimId)
      .get()
      .timeout(agSuresi);
  final kisiler = <String>[];
  for (final d in s.docs) {
    b.delete(d.reference);
    final h = d.data()['uid'];
    if (h is String) kisiler.add(h);
  }
  b.delete(db.collection('yardimIletisim').doc(cagriId));
  return kisiler;
}
