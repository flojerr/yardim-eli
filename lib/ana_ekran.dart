import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'ayarlar.dart';
import 'bildirimler.dart';
import 'cagri_listesi.dart';
import 'gorev_kurallari.dart';
import 'hesap_dogrulama.dart';
import 'profil_ekrani.dart';
import 'siralama_ekrani.dart';
import 'yardimcilar.dart';

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  int _sekme = 1; // ortadaki sekme: Çağrılar
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _abone;
  bool _ilkVeri = true;

  @override
  void initState() {
    super.initState();
    _gonulluKaydi();
    _kimlikKontrol();
    profilKaydiSenkronla();
    epostaOnayiniEsitle().catchError((_) => false); // bağlantıya tıklayıp geri dönen kullanıcı otomatik onaylansın
    _bildirimleriDinle();
    // 24 saati dolan görev varsa gönüllülük feshedilir (ilk kare çizildikten sonra, diyalog gösterebilmek için)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) gorevSuresiKontrol(context);
    });
  }

  @override
  void dispose() {
    _abone?.cancel();
    super.dispose();
  }

  // Numarası olmayan eski hesaplara numara verir
  Future<void> _kimlikKontrol() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final ref = FirebaseFirestore.instance.collection('users').doc(uid);
      final u = await ref.get().timeout(agSuresi);
      // Numarası yoksa ya da eski 6 haneli biçimdeyse yenisini al
      if (!u.exists || (u.data()?['kimlik'] ?? '').toString().length == 8) return;
      final no = await kimlikAl(uid);
      if (no != null) await ref.update({'kimlik': no}).timeout(agSuresi);
    } catch (_) {}
  }

  // Gönüllünün herkese açık sıralama kaydı yoksa oluşturur
  Future<void> _gonulluKaydi() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final db = FirebaseFirestore.instance;
      final u = await db.collection('users').doc(uid).get().timeout(agSuresi);
      if (u.data()?['rol'] != 'gonullu') return;
      final g = await db.collection('gonulluler').doc(uid).get().timeout(agSuresi);
      if (!g.exists) {
        await db.collection('gonulluler').doc(uid).set({
          'ad': u.data()?['ad'] ?? '',
          'puan': 0,
          'cozulen': 0,
          'aktif': true,
          'olusturma': FieldValue.serverTimestamp(),
        }).timeout(agSuresi);
      }
    } catch (_) {}
  }

  // Uygulama açıkken yeni bildirim gelirse üstte kısa uyarı gösterir
  void _bildirimleriDinle() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _abone = FirebaseFirestore.instance
        .collection('bildirimler')
        .where('hedefId', isEqualTo: uid)
        .snapshots()
        .listen((s) {
      if (_ilkVeri) {
        _ilkVeri = false;
        return;
      }
      for (final d in s.docChanges) {
        final b = d.doc.data();
        if (d.type == DocumentChangeType.added && b != null && b['okundu'] == false) {
          if (!Ayarlar.bildirim.value || !mounted) return;
          Ses.basari();
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              behavior: SnackBarBehavior.floating,
              persist: false,
              duration: const Duration(seconds: 5),
              content: Text('${b['baslik'] ?? ''}\n${b['mesaj'] ?? ''}'),
              action: SnackBarAction(
                label: 'Aç',
                onPressed: () {
                  if (bildirimYonlendirilebilir(b)) {
                    bildirimeGit(context, b);
                  } else {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const BildirimlerEkrani()));
                  }
                },
              ),
            ));
        }
      }
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SekmeGecisi(
        index: _sekme,
        children: const [SiralamaEkrani(), CagriListesi(), ProfilEkrani()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sekme,
        onDestinationSelected: (i) {
          Ses.tik();
          setState(() => _sekme = i);
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'Sıralama'),
          NavigationDestination(
              icon: Icon(Icons.volunteer_activism_outlined),
              selectedIcon: Icon(Icons.volunteer_activism),
              label: 'Çağrılar'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
