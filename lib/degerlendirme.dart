import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'yardimcilar.dart';

class DegerlendirmeDialog extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>> cagri;
  final String yazanAd;
  const DegerlendirmeDialog({super.key, required this.cagri, required this.yazanAd});

  @override
  State<DegerlendirmeDialog> createState() => _DegerlendirmeDialogState();
}

class _DegerlendirmeDialogState extends State<DegerlendirmeDialog> {
  int _yildiz = 0;
  final _yorum = TextEditingController();
  bool _bekle = false;
  String? _hata;

  Future<void> _gonder() async {
    if (_yildiz == 0) {
      setState(() => _hata = 'Önce yıldız ver.');
      return;
    }
    setState(() {
      _bekle = true;
      _hata = null;
    });
    try {
      final db = FirebaseFirestore.instance;
      final c = widget.cagri.data()!;
      final batch = db.batch();
      batch.set(db.collection('degerlendirmeler').doc(widget.cagri.id), {
        'cagriId': widget.cagri.id,
        'cagriBaslik': c['baslik'] ?? '',
        'gonulluId': c['ustlenenId'],
        'yazanId': FirebaseAuth.instance.currentUser!.uid,
        'yazanAd': widget.yazanAd,
        'puan': _yildiz,
        'yorum': _yorum.text.trim(),
        'tarih': FieldValue.serverTimestamp(),
      });
      batch.update(widget.cagri.reference, {'degerlendirildi': true});
      await batch.commit().timeout(agSuresi);
      if (!mounted) return;
      final m = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      m.showSnackBar(const SnackBar(content: Text('Değerlendirmen kaydedildi.')));
    } catch (e) {
      if (mounted) {
        setState(() {
          _bekle = false;
          _hata = 'Kaydedilemedi: ${hataMetni(e)}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.cagri.data()?['ustlenenAd'] ?? 'Yardım sever';
    return AlertDialog(
      title: const Text('Yardım severi değerlendir'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$ad ile ilgili deneyimin nasıldı?'),
            const SizedBox(height: 8),
            YildizSecici(deger: _yildiz, onChanged: (v) => setState(() => _yildiz = v)),
            const SizedBox(height: 8),
            TextField(
              controller: _yorum,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'Yorumun', border: OutlineInputBorder()),
            ),
            if (_hata != null)
              Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _bekle ? null : () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(onPressed: _bekle ? null : _gonder, child: const Text('Gönder')),
      ],
    );
  }
}
