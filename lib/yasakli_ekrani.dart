import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'ana_ekran.dart';
import 'destek_ekrani.dart';
import 'yardimcilar.dart';

/// Giriş yapan kullanıcı yasaklıysa yasak ekranını, değilse uygulamayı gösterir.
class HesapKapisi extends StatelessWidget {
  const HesapKapisi({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final db = FirebaseFirestore.instance;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('silinenler').doc(uid).snapshots(),
      builder: (context, sil) {
        if (sil.data?.exists == true) return const HesapSilindiEkrani();
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: db.collection('users').doc(uid).snapshots(),
          builder: (context, s) {
            if (!s.hasData && !s.hasError) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            final u = s.data?.data();
            if (u != null && u['yasakli'] == true) return YasakliEkrani(u: u);
            return const AnaEkran();
          },
        );
      },
    );
  }
}

class YasakliEkrani extends StatelessWidget {
  final Map<String, dynamic> u;
  const YasakliEkrani({super.key, required this.u});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    final sebep = (u['yasakSebep'] ?? '').toString();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: tema.errorContainer, shape: BoxShape.circle),
                  child: Icon(Icons.block, size: 48, color: tema.onErrorContainer),
                ),
                const SizedBox(height: 18),
                Text('Hesabın yasaklandı', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 14),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14), side: BorderSide(color: tema.outlineVariant)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Yasaklanma tarihi', style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
                      Text(tarihYaz(u['yasakTarih']).isEmpty ? '—' : tarihYaz(u['yasakTarih'])),
                      const SizedBox(height: 10),
                      Text('Sebep', style: TextStyle(color: tema.onSurfaceVariant, fontSize: 12)),
                      Text(sebep.isEmpty ? 'Belirtilmedi' : sebep),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Bunun bir hata olduğunu düşünüyorsan destek talebi açıp yasağın kaldırılmasını isteyebilirsin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: tema.onSurfaceVariant),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Destek talebi aç'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DestekEkrani())),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Çıkış yap')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HesapSilindiEkrani extends StatefulWidget {
  const HesapSilindiEkrani({super.key});

  @override
  State<HesapSilindiEkrani> createState() => _HesapSilindiEkraniState();
}

class _HesapSilindiEkraniState extends State<HesapSilindiEkrani> {
  bool _bekle = false;

  Future<void> _tamam() async {
    setState(() => _bekle = true);
    final auth = FirebaseAuth.instance;
    try {
      // Giriş hesabını da kaldırır; aynı e-postayla yeniden kayıt olunabilir
      await auth.currentUser?.delete().timeout(agSuresi);
    } catch (_) {}
    try {
      await auth.signOut();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: tema.errorContainer, shape: BoxShape.circle),
                child: Icon(Icons.person_off_outlined, size: 48, color: tema.onErrorContainer),
              ),
              const SizedBox(height: 18),
              Text('Hesabın silindi', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              Text('Hesabın ve tüm verilerin yönetici tarafından silindi.',
                  textAlign: TextAlign.center, style: TextStyle(color: tema.onSurfaceVariant)),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _bekle ? null : _tamam,
                child: _bekle
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Tamam'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
