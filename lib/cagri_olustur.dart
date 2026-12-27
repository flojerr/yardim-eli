import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'animasyonlar.dart';
import 'ayarlar.dart';
import 'konum_sec.dart';
import 'yardimcilar.dart';

/// Aynı anda açık olabilecek en fazla çağrı sayısı (çözülmemiş çağrılar)
const acikCagriSiniri = 3;

/// İki çağrı arasında beklenmesi gereken süre. Firestore kuralları da bunu denetler.
const cagriAraligi = Duration(minutes: 10);

/// Kullanıcı yeni çağrı açabilir mi? Açamıyorsa sebebini, açabiliyorsa null döner.
Future<String?> cagriSiniriKontrol(String uid, Map<String, dynamic>? u) async {
  final son = u?['sonCagriTarih'];
  if (son is Timestamp) {
    final kalan = cagriAraligi - DateTime.now().difference(son.toDate());
    if (kalan > Duration.zero) {
      final dk = kalan.inMinutes + 1;
      return 'İki çağrı arasında en az ${cagriAraligi.inMinutes} dakika olmalı. Yaklaşık $dk dakika sonra tekrar dene.';
    }
  }
  try {
    final s = await FirebaseFirestore.instance
        .collection('cagrilar')
        .where('olusturanId', isEqualTo: uid)
        .get()
        .timeout(agSuresi);
    final acik = s.docs.where((d) => d.data()['durum'] != 'cozuldu').length;
    if (acik >= acikCagriSiniri) {
      return 'Aynı anda en fazla $acikCagriSiniri açık çağrın olabilir. '
          'Şu an $acik çağrın çözülmeyi bekliyor; biri çözülünce ya da birini iptal edince yenisini açabilirsin.';
    }
  } catch (_) {
    // Sayılamazsa engelleme; bekleme süresini sunucu yine denetler
  }
  return null;
}

class CagriOlustur extends StatefulWidget {
  final String kullaniciAdi;

  /// Verilirse form bu çağrıyı düzenler. Düzenleme sadece çağrı "bekliyor" iken (gönüllü üstlenmeden) yapılabilir.
  final DocumentSnapshot<Map<String, dynamic>>? cagri;
  const CagriOlustur({super.key, this.kullaniciAdi = '', this.cagri});

  @override
  State<CagriOlustur> createState() => _CagriOlusturState();
}

class _CagriOlusturState extends State<CagriOlustur> {
  final _baslik = TextEditingController();
  final _aciklama = TextEditingController();
  final _mahalle = TextEditingController();
  final _cadde = TextEditingController();
  final _binaNo = TextEditingController();
  final _kat = TextEditingController();
  final _daire = TextEditingController();
  final _tarif = TextEditingController();
  String _kategori = kategoriler.first;
  String _aciliyet = 'normal';
  String _tur = 'acik'; // acik | bina
  bool _yukleniyor = false;
  bool _konumAliniyor = false;
  double? _lat;
  double? _lng;
  Uint8List? _foto;

  bool get _duzenleme => widget.cagri != null;

  @override
  void initState() {
    super.initState();
    final c = widget.cagri?.data();
    if (c == null) return;
    final k = (c['kategori'] ?? '').toString();
    if (kategoriler.contains(k)) _kategori = k;
    _baslik.text = (c['baslik'] ?? '').toString();
    _aciklama.text = (c['aciklama'] ?? '').toString();
    _aciliyet = c['aciliyet'] == 'acil' ? 'acil' : 'normal';
    _tur = c['adresTuru'] == 'bina' ? 'bina' : 'acik';
    _lat = (c['lat'] as num?)?.toDouble();
    _lng = (c['lng'] as num?)?.toDouble();
    final adres = (c['adres'] ?? '').toString();
    final virgul = adres.indexOf(', ');
    _mahalle.text = virgul < 0 ? adres : adres.substring(0, virgul);
    _cadde.text = virgul < 0 ? '' : adres.substring(virgul + 2);
    final f = c['foto'];
    if (f is String && f.isNotEmpty) {
      try {
        _foto = base64Decode(f);
      } catch (_) {}
    }
    _iletisimYukle(widget.cagri!.id, adres);
  }

  /// Bina no, kat, daire ve tarif sadece iletisim belgesinde durur
  Future<void> _iletisimYukle(String id, String acikAdres) async {
    try {
      final d = (await FirebaseFirestore.instance.collection('iletisim').doc(id).get().timeout(agSuresi)).data();
      if (d == null || !mounted) return;
      if (d.containsKey('binaNo') || d.containsKey('tarif')) {
        setState(() {
          _binaNo.text = (d['binaNo'] ?? '').toString();
          _kat.text = (d['kat'] ?? '').toString();
          _daire.text = (d['daire'] ?? '').toString();
          _tarif.text = (d['tarif'] ?? '').toString();
        });
        return;
      }
      // Eski çağrılar: ayrıntılar tam adres metninden çıkarılır
      var kalan = (d['tamAdres'] ?? '').toString();
      if (kalan.startsWith(acikAdres)) kalan = kalan.substring(acikAdres.length);
      final tarifM = RegExp(r' \((.*)\)$').firstMatch(kalan);
      if (tarifM != null) kalan = kalan.substring(0, tarifM.start);
      final binaM = RegExp(r'Bina (.*), Kat (.*), Daire (.*)$').firstMatch(kalan);
      setState(() {
        _tarif.text = tarifM?.group(1) ?? '';
        if (binaM != null) {
          _binaNo.text = binaM.group(1)!;
          _kat.text = binaM.group(2)!;
          _daire.text = binaM.group(3)!;
        }
      });
    } catch (_) {}
  }

  void _mesaj(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _uygula(KonumSonuc s) {
    setState(() {
      _lat = s.lat;
      _lng = s.lng;
      if (s.mahalle.isNotEmpty) _mahalle.text = s.mahalle;
      if (s.cadde.isNotEmpty) _cadde.text = s.cadde;
    });
  }

  Future<void> _mevcutKonum() async {
    setState(() => _konumAliniyor = true);
    try {
      final k = await mevcutKonumAl();
      _uygula(await konumdanAdres(k.latitude, k.longitude));
    } catch (e) {
      if (mounted) _mesaj(e.toString());
    } finally {
      if (mounted) setState(() => _konumAliniyor = false);
    }
  }

  Future<void> _haritadanSec() async {
    final s = await Navigator.push<KonumSonuc>(
        context, MaterialPageRoute(builder: (_) => KonumSec(baslangic: _lat == null ? null : LatLng(_lat!, _lng!))));
    if (s != null) _uygula(s);
  }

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

  Future<void> _kaydet() async {
    if (_baslik.text.trim().isEmpty) return _mesaj('Başlık boş olamaz.');
    if (_mahalle.text.trim().isEmpty || _cadde.text.trim().isEmpty) return _mesaj('Mahalle ve cadde / sokak bilgisini doldur.');
    if (_tur == 'bina' && (_binaNo.text.trim().isEmpty || _kat.text.trim().isEmpty || _daire.text.trim().isEmpty)) {
      return _mesaj('Bina no, kat ve daire bilgisini doldur.');
    }
    final acikAdres = '${_mahalle.text.trim()}, ${_cadde.text.trim()}';
    final tamAdres = _tur == 'bina'
        ? '$acikAdres, Bina ${_binaNo.text.trim()}, Kat ${_kat.text.trim()}, Daire ${_daire.text.trim()}'
            '${_tarif.text.trim().isEmpty ? '' : ' (${_tarif.text.trim()})'}'
        : '$acikAdres${_tarif.text.trim().isEmpty ? '' : ' (${_tarif.text.trim()})'}';
    if (_duzenleme) return _guncelle(acikAdres, tamAdres);
    setState(() => _yukleniyor = true);
    try {
      final db = FirebaseFirestore.instance;
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final u = (await db.collection('users').doc(uid).get().timeout(const Duration(seconds: 15))).data() ?? {};
      // Form doldurulurken başka çağrı açılmış olabilir: kaydetmeden önce sınırı yeniden kontrol et
      final engel = await cagriSiniriKontrol(uid, u);
      if (engel != null) {
        Ses.hata();
        if (mounted) {
          setState(() => _yukleniyor = false);
          _mesaj(engel);
        }
        return;
      }
      final ad =(u['gorunenAd'] ?? adSoyad(u['ad'], u['soyad'], u['soyadGizli'] == true)).toString();
      final ref = db.collection('cagrilar').doc();
      final batch = db.batch();
      batch.set(ref, {
        'kategori': _kategori,
        'baslik': _baslik.text.trim(),
        'aciklama': _aciklama.text.trim(),
        'adres': acikAdres,
        'adresTuru': _tur,
        'aciliyet': _aciliyet,
        // Yönetici onayından (yayın onayı) sonra 'bekliyor' olur ve ana sayfada görünür
        'durum': 'inceleme',
        'olusturanId': uid,
        'olusturanAd': ad.isEmpty ? widget.kullaniciAdi : ad,
        'foto': _foto == null ? null : base64Encode(_foto!),
        'lat': _lat,
        'lng': _lng,
        'tarih': FieldValue.serverTimestamp(),
      });
      // Ayrıntılı adres ve telefon sadece çağrı sahibi, üstlenen gönüllü ve yönetici tarafından görülür
      batch.set(db.collection('iletisim').doc(ref.id), {
        'sahibiId': uid,
        'sahibiTelefon': u['telefon'] ?? '',
        'tamAdres': tamAdres,
        ..._adresAyrinti(),
        'ustlenenId': null,
        'ustlenenTelefon': null,
      });
      // Bekleme süresi için son çağrı zamanı (kurallar bunun sunucu saati olmasını şart koşar)
      batch.update(db.collection('users').doc(uid), {'sonCagriTarih': FieldValue.serverTimestamp()});
      await batch.commit().timeout(const Duration(seconds: 25));
      if (!mounted) return;
      await basariGoster(context, 'Çağrınız yönetici onayına gönderildi',
          aciklama: 'Onaylanınca ana sayfada yayınlanacak; bildirim alacaksınız.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Ses.hata();
      if (mounted) {
        setState(() => _yukleniyor = false);
        _mesaj('Çağrı kaydedilemedi: ${hataMetni(e)}');
      }
    }
  }

  Map<String, dynamic> _adresAyrinti() => {
        'binaNo': _tur == 'bina' ? _binaNo.text.trim() : '',
        'kat': _tur == 'bina' ? _kat.text.trim() : '',
        'daire': _tur == 'bina' ? _daire.text.trim() : '',
        'tarif': _tarif.text.trim(),
      };

  /// Çağrıyı düzenler. Bir gönüllü üstlendiyse (durum artık "bekliyor" değilse) değişiklik kabul edilmez;
  /// Firestore kuralları da aynı şeyi denetler.
  Future<void> _guncelle(String acikAdres, String tamAdres) async {
    setState(() => _yukleniyor = true);
    try {
      final db = FirebaseFirestore.instance;
      final ref = db.collection('cagrilar').doc(widget.cagri!.id);
      final guncel = await ref.get().timeout(agSuresi);
      if (!guncel.exists) throw 'Bu çağrı artık yok.';
      if (!const ['bekliyor', 'inceleme', 'yayin_red'].contains(guncel.data()?['durum']) ||
          guncel.data()?['ustlenenId'] != null) {
        Ses.hata();
        if (mounted) {
          setState(() => _yukleniyor = false);
          _mesaj('Bu çağrı bir gönüllü tarafından üstlendiği için artık düzenlenemez.');
        }
        return;
      }
      final yeni = <String, dynamic>{
        'kategori': _kategori,
        'baslik': _baslik.text.trim(),
        'aciklama': _aciklama.text.trim(),
        'adres': acikAdres,
        'adresTuru': _tur,
        'aciliyet': _aciliyet,
        'foto': _foto == null ? null : base64Encode(_foto!),
        'lat': _lat,
        'lng': _lng,
      };
      // Değişiklik kaydı: sadece değişen alanların eski ve yeni hâli
      final eski = guncel.data()!;
      final degisen = yeni.keys.where((k) => eski[k] != yeni[k]).toList();
      final batch = db.batch();
      if (degisen.isNotEmpty) {
        kayitEkle(batch,
            islem: 'duzenleme',
            tur: 'cagri',
            hedefId: ref.id,
            baslik: (eski['baslik'] ?? '').toString(),
            eski: {for (final k in degisen) k: eski[k]},
            yeni: {for (final k in degisen) k: yeni[k]});
      }
      batch.update(ref, {
        ...yeni,
        'duzenlemeTarih': FieldValue.serverTimestamp(),
        // Düzenlenen çağrı yeniden yönetici onayına düşer (yayından kalkar)
        'durum': 'inceleme',
        'redNotu': FieldValue.delete(),
      });
      batch.update(db.collection('iletisim').doc(ref.id), {'tamAdres': tamAdres, ..._adresAyrinti()});
      await batch.commit().timeout(const Duration(seconds: 25));
      if (!mounted) return;
      await basariGoster(context, 'Çağrı güncellendi',
          aciklama: 'Değişiklik yönetici onayından sonra yayınlanacak.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      Ses.hata();
      if (mounted) {
        setState(() => _yukleniyor = false);
        _mesaj(e is FirebaseException && e.code == 'permission-denied'
            ? 'Bu çağrı bir gönüllü tarafından üstlendiği için artık düzenlenemez.'
            : 'Çağrı güncellenemedi: ${hataMetni(e)}');
      }
    }
  }

  Widget _alan(TextEditingController c, String etiket, {TextInputType? tip, int satir = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
            controller: c,
            keyboardType: tip,
            maxLines: satir,
            decoration: InputDecoration(labelText: etiket, border: const OutlineInputBorder())),
      );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_duzenleme ? 'Çağrıyı Düzenle' : 'Yardım Çağrısı Oluştur')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Kategori', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: kategoriler
                .map((k) => ChoiceChip(
                      avatar: Icon(kategoriIkonu(k), size: 18),
                      label: Text(k),
                      selected: _kategori == k,
                      onSelected: (_) => setState(() => _kategori = k),
                    ))
                .toList(),
          ),
          const SizedBox(height: 16),
          _alan(_baslik, 'Başlık (ör. Bahçe temizliği)'),
          _alan(_aciklama, 'Açıklama', satir: 3),
          const Text('Adres', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _konumAliniyor ? null : _mevcutKonum,
                    icon: Icon(_lat == null ? Icons.my_location : Icons.check_circle, color: _lat == null ? null : Colors.green),
                    label: const Text('Mevcut konumum'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: _haritadanSec, icon: const Icon(Icons.map_outlined), label: const Text('Haritadan seç'))),
          ]),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'acik', label: Text('Açık alan'), icon: Icon(Icons.park_outlined)),
              ButtonSegment(value: 'bina', label: Text('Bina'), icon: Icon(Icons.apartment)),
            ],
            selected: {_tur},
            onSelectionChanged: (s) => setState(() => _tur = s.first),
          ),
          const SizedBox(height: 12),
          _alan(_mahalle, 'Mahalle'),
          _alan(_cadde, 'Cadde / sokak'),
          if (_tur == 'bina') ...[
            Row(children: [
              Expanded(child: _alan(_binaNo, 'Bina no')),
              const SizedBox(width: 8),
              Expanded(child: _alan(_kat, 'Kat', tip: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: _alan(_daire, 'Daire')),
            ]),
          ],
          _alan(_tarif, _tur == 'bina' ? 'Adres tarifi (zil, kapı rengi vb.)' : 'Yer tarifi (ör. parkın girişi, çeşme yanı)'),
          Text('Mahalle ve cadde herkese görünür. Bina no, kat, daire ve tarif sadece çağrıyı üstlenen gönüllüye gösterilir.',
              style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('Kamera'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('Galeri'))),
          ]),
          if (_foto != null) ...[
            const SizedBox(height: 8),
            Stack(alignment: Alignment.topRight, children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(_foto!, height: 180, width: double.infinity, fit: BoxFit.cover)),
              IconButton.filled(icon: const Icon(Icons.close), onPressed: () => setState(() => _foto = null)),
            ]),
          ],
          const SizedBox(height: 16),
          const Text('Aciliyet', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'normal', label: Text('Normal')),
              ButtonSegment(value: 'acil', label: Text('Acil')),
            ],
            selected: {_aciliyet},
            onSelectionChanged: (s) => setState(() => _aciliyet = s.first),
          ),
          const SizedBox(height: 8),
          Text('Telefon numaran sadece yönetici ve çağrını üstlenen gönüllü tarafından görülür.',
              style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _yukleniyor ? null : _kaydet,
              icon: _yukleniyor
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_duzenleme ? Icons.save : Icons.send),
              label: Text(_duzenleme ? 'Değişiklikleri Kaydet' : 'Çağrıyı Gönder'),
            ),
          ),
        ],
      ),
    );
  }
}
