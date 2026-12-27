import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'ayarlar.dart';
import 'yardimcilar.dart';
import 'yasal_metinler.dart';

class GonulluBasvuru extends StatelessWidget {
  const GonulluBasvuru({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Gönüllü ol')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: db.collection('users').doc(uid).snapshots(),
        builder: (context, us) {
          final u = us.data?.data();
          if (u != null && u['rol'] == 'gonullu' && u['onayli'] == true) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const BosEkran(ikon: Icons.check_circle_outline, baslik: 'Gönüllüsün', aciklama: 'Çağrıları üstlenebilirsin.'),
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam')),
              ]),
            );
          }
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: db.collection('basvurular').doc(uid).snapshots(),
            builder: (context, s) {
              if (s.connectionState == ConnectionState.waiting && !s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final b = s.data?.data();
              if (b?['durum'] == 'yasaklandi') {
                return const BosEkran(
                    ikon: Icons.block,
                    baslik: 'Başvuru yapman engellendi',
                    aciklama: 'Gönüllü başvurundan yasaklandın. Sorun olduğunu düşünüyorsan Ayarlar > Destek’ten yaz.');
              }
              if (b?['durum'] == 'bekliyor') {
                return const BosEkran(
                    ikon: Icons.hourglass_top,
                    baslik: 'Başvurun inceleniyor',
                    aciklama: 'Yönetici onayladığında çağrıları üstlenebilirsin.');
              }
              return _Form(redNotu: b?['redNotu'] as String?);
            },
          );
        },
      ),
    );
  }
}

class _Form extends StatefulWidget {
  final String? redNotu;
  const _Form({this.redNotu});

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  static const _cinsiyetler = ['Kadın', 'Erkek', 'Belirtmek istemiyorum'];
  static const _egitimler = ['İlköğretim', 'Lise', 'Ön lisans', 'Lisans', 'Yüksek lisans ve üzeri'];
  static const _musaitlikler = ['Hafta içi gündüz', 'Hafta içi akşam', 'Hafta sonu'];

  final _telefon = TextEditingController();
  final _tc = TextEditingController();
  final _yas = TextEditingController();
  final _meslek = TextEditingController();
  final _deneyim = TextEditingController();
  final _anlat = TextEditingController();
  String _ad = '';
  String? _cinsiyet;
  String? _egitim;
  final Set<String> _musaitlik = {};
  final Set<String> _ilgi = {};
  bool _arac = false;
  Uint8List? _foto;
  Uint8List? _kimlik;
  bool _onay = false;
  bool _yukleniyor = false;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    FirebaseFirestore.instance.collection('users').doc(uid).get().then((d) {
      final u = d.data();
      if (u != null && mounted) {
        setState(() {
          _ad = (u['gorunenAd'] ?? u['ad'] ?? '').toString();
          final t = (u['telefon'] ?? '').toString();
          _telefon.text = TelefonFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: t)).text;
        });
      }
    }).catchError((_) {});
  }

  void _mesaj(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // Sadece kamera: canlı ve güncel fotoğraf olsun diye galeri yok
  Future<void> _fotoCek() async {
    try {
      final dosya = await ImagePicker().pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.front,
          maxWidth: 480,
          maxHeight: 480,
          imageQuality: 50);
      if (dosya == null) return;
      final bytes = await dosya.readAsBytes();
      if (bytes.length > 150 * 1024) return _mesaj('Fotoğraf çok büyük, tekrar çek.');
      setState(() => _foto = bytes);
    } catch (e) {
      _mesaj('Kamera açılamadı: $e');
    }
  }

  // Kimlik kartının ön yüzü: arka kamerayla, yazılar okunacak kadar net
  Future<void> _kimlikCek() async {
    try {
      final dosya = await ImagePicker().pickImage(
          source: ImageSource.camera,
          preferredCameraDevice: CameraDevice.rear,
          maxWidth: 1000,
          maxHeight: 1000,
          imageQuality: 60);
      if (dosya == null) return;
      final bytes = await dosya.readAsBytes();
      if (bytes.length > 250 * 1024) return _mesaj('Kimlik fotoğrafı çok büyük, biraz uzaktan tekrar çek.');
      setState(() => _kimlik = bytes);
    } catch (e) {
      _mesaj('Kamera açılamadı: $e');
    }
  }

  Future<void> _aydinlatmaAc() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aydınlatma metni ve açık rıza'),
        content: SizedBox(width: double.maxFinite, child: SingleChildScrollView(child: Text(gonulluAydinlatma))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Okudum, açık rıza veriyorum')),
        ],
      ),
    );
    if (onay == true) setState(() => _onay = true);
  }

  Future<void> _gonder() async {
    final tel = _telefon.text.replaceAll(RegExp(r'\D'), '');
    final yas = int.tryParse(_yas.text.trim()) ?? 0;
    if (_foto == null) return _mesaj('Kamerayla yüzünün net göründüğü bir fotoğraf çek.');
    if (_kimlik == null) return _mesaj('Kimlik kartının ön yüzünün fotoğrafını çek.');
    if (!RegExp(r'^0?5\d{9}$').hasMatch(tel)) return _mesaj('Telefonu 05XX XXX XX XX biçiminde yaz.');
    if (!tcGecerli(_tc.text.trim())) return _mesaj('TC kimlik numarası geçersiz. Lütfen kontrol et.');
    if (yas < 18 || yas > 99) return _mesaj('Gönüllü olmak için 18 yaşından büyük olmalısın.');
    if (_cinsiyet == null || _egitim == null) return _mesaj('Cinsiyet ve eğitim durumunu seç.');
    if (_meslek.text.trim().isEmpty) return _mesaj('Mesleğini ya da okuduğun bölümü yaz.');
    if (_musaitlik.isEmpty) return _mesaj('En az bir müsaitlik zamanı seç.');
    if (_ilgi.isEmpty) return _mesaj('En az bir ilgi alanı seç.');
    if (_anlat.text.trim().length < 40) return _mesaj('Kendinden en az 40 karakterle bahset.');
    if (!_onay) return _mesaj('Aydınlatma metnini okuyup onaylamalısın.');
    setState(() => _yukleniyor = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await FirebaseFirestore.instance.collection('basvurular').doc(uid).set({
        'durum': 'bekliyor',
        'ad': _ad,
        'telefon': tel,
        'tc': _tc.text.trim(),
        'foto': base64Encode(_foto!),
        'kimlikFoto': base64Encode(_kimlik!),
        'yas': yas,
        'cinsiyet': _cinsiyet,
        'egitim': _egitim,
        'meslek': _meslek.text.trim(),
        'musaitlik': _musaitlik.toList(),
        'ilgi': _ilgi.toList(),
        'aracVar': _arac,
        'deneyim': _deneyim.text.trim(),
        'kendiniAnlat': _anlat.text.trim(),
        'aydinlatmaOnayi': true,
        'tarih': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 25));
      Ses.basari();
    } catch (e) {
      Ses.hata();
      if (mounted) setState(() => _yukleniyor = false);
      _mesaj('Başvuru gönderilemedi: ${hataMetni(e)}');
    }
  }

  Widget _baslik(String t) =>
      Padding(padding: const EdgeInsets.only(top: 16, bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Gönüllü başvurusu', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text('Güvenlik için gönüllüler yönetici tarafından onaylanır. Bilgilerin sadece yönetici tarafından görülür.',
            style: TextStyle(color: tema.onSurfaceVariant)),
        if (widget.redNotu != null)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: tema.errorContainer, borderRadius: BorderRadius.circular(10)),
            child: Text('Önceki başvurun reddedildi: ${widget.redNotu}', style: TextStyle(color: tema.onErrorContainer)),
          ),
        _baslik('Yüz fotoğrafı (sadece kamera)'),
        if (_foto != null)
          Center(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_foto!, height: 200, width: 200, fit: BoxFit.cover)))
        else
          Container(
            height: 110,
            decoration: BoxDecoration(color: tema.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
            child: Center(child: Icon(Icons.face, size: 44, color: tema.onSurfaceVariant)),
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
              onPressed: _fotoCek, icon: const Icon(Icons.photo_camera), label: Text(_foto == null ? 'Fotoğraf çek' : 'Yeniden çek')),
        ),
        Text('Galeriden fotoğraf kabul edilmez. Yüzün net görünmeli.', style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
        _baslik('Kimlik kartı (ön yüz)'),
        if (_kimlik != null)
          Center(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_kimlik!, height: 180, fit: BoxFit.contain)))
        else
          Container(
            height: 110,
            decoration: BoxDecoration(color: tema.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
            child: Center(child: Icon(Icons.badge_outlined, size: 44, color: tema.onSurfaceVariant)),
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
              onPressed: _kimlikCek,
              icon: const Icon(Icons.credit_card),
              label: Text(_kimlik == null ? 'Kimlik kartını çek' : 'Yeniden çek')),
        ),
        Text('Ad, soyad, TC kimlik numarası ve fotoğraf okunaklı olmalı. Yönetici kontrol ettikten sonra fotoğraf silinir.',
            style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
        _baslik('İletişim ve kimlik'),
        TextField(
          controller: _telefon,
          keyboardType: TextInputType.phone,
          inputFormatters: [TelefonFormatter()],
          decoration: const InputDecoration(
              labelText: 'Telefon', hintText: '05XX XXX XX XX', prefixIcon: Icon(Icons.phone_outlined), border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tc,
          keyboardType: TextInputType.number,
          maxLength: 11,
          decoration: const InputDecoration(
              labelText: 'TC kimlik numarası',
              helperText: 'Yalnızca yönetici görür; kimlik doğrulaması için kullanılır.',
              prefixIcon: Icon(Icons.badge_outlined),
              border: OutlineInputBorder()),
        ),
        _baslik('Kişisel bilgiler'),
        TextField(
          controller: _yas,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 2,
          decoration: const InputDecoration(labelText: 'Yaş', border: OutlineInputBorder()),
        ),
        Wrap(spacing: 8, children: [
          for (final c in _cinsiyetler) ChoiceChip(label: Text(c), selected: _cinsiyet == c, onSelected: (_) => setState(() => _cinsiyet = c)),
        ]),
        _baslik('Eğitim durumu'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final e in _egitimler) ChoiceChip(label: Text(e), selected: _egitim == e, onSelected: (_) => setState(() => _egitim = e)),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _meslek,
          decoration: const InputDecoration(labelText: 'Meslek / okuduğun bölüm', border: OutlineInputBorder()),
        ),
        _baslik('Ne zaman müsaitsin?'),
        Wrap(spacing: 8, children: [
          for (final m in _musaitlikler)
            FilterChip(
                label: Text(m),
                selected: _musaitlik.contains(m),
                onSelected: (s) => setState(() => s ? _musaitlik.add(m) : _musaitlik.remove(m))),
        ]),
        _baslik('Hangi alanlarda yardım etmek istersin?'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final k in kategoriler)
            FilterChip(
                label: Text(k),
                selected: _ilgi.contains(k),
                onSelected: (s) => setState(() => s ? _ilgi.add(k) : _ilgi.remove(k))),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Aracım var'),
          subtitle: const Text('Taşıma ya da yolculuk gerektiren işlerde yardımcı olabilirim'),
          value: _arac,
          onChanged: (v) => setState(() => _arac = v),
        ),
        TextField(
          controller: _deneyim,
          maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'Daha önce gönüllülük deneyimin (isteğe bağlı)', alignLabelWithHint: true, border: OutlineInputBorder()),
        ),
        _baslik('Kendinden bahset'),
        TextField(
          controller: _anlat,
          maxLines: 5,
          maxLength: 600,
          decoration: const InputDecoration(
              hintText: 'Kimsin, neden gönüllü olmak istiyorsun?', alignLabelWithHint: true, border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: Icon(_onay ? Icons.check_circle : Icons.privacy_tip_outlined, color: _onay ? Colors.green : null),
            title: Text(_onay ? 'Aydınlatma metni onaylandı' : 'Aydınlatma metnini oku ve onayla'),
            subtitle: const Text('Hangi bilgilerin ne için kullanıldığını gösterir'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _aydinlatmaAc,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _yukleniyor ? null : _gonder,
            icon: _yukleniyor
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.how_to_reg),
            label: const Text('Başvuruyu gönder'),
          ),
        ),
      ],
    );
  }
}
