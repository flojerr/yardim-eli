import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'animasyonlar.dart';
import 'bildirimler.dart';
import 'yardimcilar.dart';

class CagriBitir extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> cagri;
  const CagriBitir({super.key, required this.cagri});

  @override
  State<CagriBitir> createState() => _CagriBitirState();
}

class _CagriBitirState extends State<CagriBitir> {
  final _aciklama = TextEditingController();
  Uint8List? _foto;
  bool _yukleniyor = false;

  void _mesaj(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _fotoSec(ImageSource kaynak) async {
    try {
      final dosya = await ImagePicker()
          .pickImage(source: kaynak, maxWidth: 720, maxHeight: 720, imageQuality: 55);
      if (dosya == null) return;
      final bytes = await dosya.readAsBytes();
      if (bytes.length > 300 * 1024) {
        _mesaj('Fotoğraf çok büyük, başka bir fotoğraf dene.');
        return;
      }
      setState(() => _foto = bytes);
    } catch (e) {
      _mesaj('Fotoğraf alınamadı: $e');
    }
  }

  Future<void> _gonder() async {
    if (_foto == null) return _mesaj('Yaptığın işin fotoğrafını ekle.');
    if (_aciklama.text.trim().length < 10) return _mesaj('Ne yaptığını en az 10 karakterle anlat.');
    setState(() => _yukleniyor = true);
    try {
      await widget.cagri.reference.update({
        'durum': 'onay_bekliyor',
        'tamamlamaFoto': base64Encode(_foto!),
        'tamamlamaAciklama': _aciklama.text.trim(),
        'tamamlamaTarih': FieldValue.serverTimestamp(),
        'redNotu': FieldValue.delete(),
      }).timeout(const Duration(seconds: 25)); // fotoğraf olduğu için biraz daha uzun
      Bildirim.gonder(widget.cagri.data()?['olusturanId'], 'Çağrın tamamlandı',
          'Yardım sever işi bitirdi, yönetici onayı bekleniyor.', tur: 'tamamlandi', cagriId: widget.cagri.id);
      if (!mounted) return;
      await basariGoster(context, 'Harika iş çıkardınız!',
          aciklama: 'Görev yönetici onayına gönderildi. Onaylanınca puanınız eklenecek.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _yukleniyor = false);
      _mesaj('Gönderilemedi: ${hataMetni(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Çağrıyı bitir')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.cagri.data()?['baslik'] ?? '', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('Yaptığın işi fotoğrafla ve kısaca anlat. Yönetici kontrol edip onaylarsa çağrı kapanır ve puanın eklenir.',
              style: TextStyle(color: tema.onSurfaceVariant)),
          const SizedBox(height: 16),
          if (_foto != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(_foto!, height: 220, width: double.infinity, fit: BoxFit.cover),
            )
          else
            Container(
              height: 140,
              decoration: BoxDecoration(
                  color: tema.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(Icons.add_a_photo_outlined, size: 40, color: tema.onSurfaceVariant)),
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Kamera'))),
            const SizedBox(width: 8),
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () => _fotoSec(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galeri'))),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _aciklama,
            maxLines: 5,
            maxLength: 500,
            decoration: const InputDecoration(
                labelText: 'Ne yaptın?', alignLabelWithHint: true, border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _yukleniyor ? null : _gonder,
              icon: _yukleniyor
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send),
              label: const Text('Çağrıyı bitir ve onaya gönder'),
            ),
          ),
        ],
      ),
    );
  }
}
