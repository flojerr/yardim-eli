import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'ayarlar.dart';
import 'yardimcilar.dart';

class ProfilDuzenle extends StatefulWidget {
  final Map<String, dynamic> u;
  final String rol;
  const ProfilDuzenle({super.key, required this.u, required this.rol});

  @override
  State<ProfilDuzenle> createState() => _ProfilDuzenleState();
}

class _ProfilDuzenleState extends State<ProfilDuzenle> {
  late final _telefon = TextEditingController(text: _bicimle((widget.u['telefon'] ?? '').toString()));
  late bool _gizli = widget.u['soyadGizli'] == true;
  String? _avatar;
  bool _bekle = false;

  @override
  void initState() {
    super.initState();
    _avatar = widget.u['avatar'] as String?;
  }

  String _bicimle(String t) {
    final r = t.replaceAll(RegExp(r'\D'), '');
    final b = StringBuffer();
    for (var i = 0; i < r.length; i++) {
      if (i == 4 || i == 7 || i == 9) b.write(' ');
      b.write(r[i]);
    }
    return b.toString();
  }

  void _mesaj(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _fotoSec(ImageSource kaynak) async {
    try {
      final d = await ImagePicker().pickImage(source: kaynak, maxWidth: 256, maxHeight: 256, imageQuality: 60);
      if (d == null) return;
      final Uint8List b = await d.readAsBytes();
      if (b.length > 60 * 1024) return _mesaj('Fotoğraf çok büyük, başka bir fotoğraf dene.');
      setState(() => _avatar = base64Encode(b));
    } catch (e) {
      _mesaj('Fotoğraf alınamadı: $e');
    }
  }

  Future<void> _kaydet() async {
    final tel = _telefon.text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^0?5\d{9}$').hasMatch(tel)) return _mesaj('Telefonu 05XX XXX XX XX biçiminde yaz.');
    setState(() => _bekle = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final db = FirebaseFirestore.instance;
      final yeni = adSoyad(widget.u['ad'], widget.u['soyad'], _gizli);
      await db.collection('users').doc(uid).update({
        'avatar': _avatar,
        'soyadGizli': _gizli,
        'gorunenAd': yeni,
        'telefon': tel,
      }).timeout(const Duration(seconds: 20));
      if (widget.rol == 'gonullu') {
        try {
          await db.collection('gonulluler').doc(uid).update({'ad': yeni, 'avatar': _avatar}).timeout(agSuresi);
        } catch (_) {}
      }
      await profilKaydiSenkronla();
      Ses.basari();
      if (!mounted) return;
      final m = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      m.showSnackBar(const SnackBar(content: Text('Profilin güncellendi.')));
    } catch (e) {
      if (mounted) setState(() => _bekle = false);
      _mesaj('Kaydedilemedi: ${hataMetni(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = (widget.u['ad'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(title: const Text('Profili düzenle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: AvatarYuvarlak(foto: _avatar, ad: ad, yaricap: 52)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('Kamera'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('Galeri'))),
          ]),
          if (_avatar != null)
            TextButton(onPressed: () => setState(() => _avatar = null), child: const Text('Profil resmini kaldır')),
          const SizedBox(height: 12),
          TextField(
            controller: _telefon,
            keyboardType: TextInputType.phone,
            inputFormatters: [TelefonFormatter()],
            decoration: const InputDecoration(
                labelText: 'Telefon', hintText: '05XX XXX XX XX', prefixIcon: Icon(Icons.phone_outlined), border: OutlineInputBorder()),
          ),
          if ((widget.u['soyad'] ?? '').toString().isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Soyadım gizli olsun'),
              subtitle: Text('Diğer kullanıcılar seni “${adSoyad(widget.u['ad'], widget.u['soyad'], true)}” olarak görür.'),
              value: _gizli,
              onChanged: (v) => setState(() => _gizli = v),
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _bekle ? null : _kaydet,
              icon: _bekle
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              label: const Text('Kaydet'),
            ),
          ),
        ],
      ),
    );
  }
}
