import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'profil_ekrani.dart';
import 'yardimcilar.dart';

class SiralamaEkrani extends StatelessWidget {
  const SiralamaEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final tema = Theme.of(context).colorScheme;
    final madalya = [const Color(0xFFD4AF37), const Color(0xFFA8B0B8), const Color(0xFFCD7F32)]; // altın, gümüş, bronz
    return Scaffold(
      appBar: AppBar(title: const Text('Yardım Sever Sıralaması')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: db.collection('degerlendirmeler').snapshots(),
        builder: (context, degSnap) {
          final toplam = <String, double>{};
          final adet = <String, int>{};
          for (final d in degSnap.data?.docs ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
            final id = d.data()['gonulluId'];
            final p = d.data()['puan'];
            if (id is String && p is num) {
              toplam[id] = (toplam[id] ?? 0) + p.toDouble();
              adet[id] = (adet[id] ?? 0) + 1;
            }
          }
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db.collection('gonulluler').orderBy('puan', descending: true).snapshots(),
            builder: (context, snap) {
              if (snap.hasError) {
                return const BosEkran(ikon: Icons.error_outline, baslik: 'Sıralama yüklenemedi');
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snap.data!.docs.where((d) => d.data()['aktif'] != false).toList();
              if (docs.isEmpty) {
                return const BosEkran(
                    ikon: Icons.emoji_events_outlined,
                    baslik: 'Henüz yardım sever yok',
                    aciklama: 'Çağrı tamamlayan gönüllüler burada sıralanır.');
              }
              final kursu = docs.length >= 3;
              final bas = kursu ? 3 : 0;
              return SekmeyeGelince(
                  child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: docs.length - bas + (kursu ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, j) {
                  if (kursu && j == 0) return _Kursu(ilkUc: docs.take(3).toList(), madalya: madalya);
                  final i = j - (kursu ? 1 : 0) + bas;
                  final d = docs[i];
                  final g = d.data();
                  final n = adet[d.id] ?? 0;
                  final ort = n == 0 ? 0.0 : toplam[d.id]! / n;
                  return Belir(
                    key: ValueKey(d.id),
                    sira: j,
                    child: Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16), side: BorderSide(color: tema.outlineVariant)),
                    child: ListTile(
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => ProfilEkrani(uid: d.id))),
                      leading: Stack(clipBehavior: Clip.none, children: [
                        AvatarYuvarlak(foto: g['avatar'], ad: (g['ad'] ?? '').toString(), yaricap: 24),
                        Positioned(
                          right: -6,
                          bottom: -6,
                          child: i < 3
                              ? const SizedBox.shrink()
                              : CircleAvatar(
                                  radius: 10,
                                  backgroundColor: tema.surfaceContainerHighest,
                                  child: Text('${i + 1}', style: TextStyle(fontSize: 11, color: tema.onSurface))),
                        ),
                      ]),
                      title: Row(children: [
                        Flexible(
                            child: Text(g['ad'] ?? '',
                                overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                        if (i < 3) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.workspace_premium, color: madalya[i], size: 24),
                        ],
                      ]),
                      subtitle: Row(children: [
                        Text('${g['cozulen'] ?? 0} çağrı  '),
                        if (n > 0) ...[Yildizlar(deger: ort, boyut: 15), Text(' ($n)')],
                      ]),
                      trailing: SayacMetni(((g['puan'] as num?) ?? 0).toInt(),
                          son: ' puan', stil: TextStyle(color: tema.primary, fontWeight: FontWeight.w700)),
                    ),
                  ));
                },
              ));
            },
          );
        },
      ),
    );
  }
}

/// İlk üç yardım sever için kürsü: sütunlar yükselir, avatarlar yukarıdan iner, puanlar sayarak artar.
class _Kursu extends StatelessWidget {
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> ilkUc;
  final List<Color> madalya;
  const _Kursu({required this.ilkUc, required this.madalya});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    const yukseklik = [118.0, 86.0, 64.0];
    // Ekranda sıra: 2. - 1. - 3.
    Widget sutun(int sira) {
      final d = ilkUc[sira];
      final g = d.data();
      return Expanded(
        child: GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilEkrani(uid: d.id))),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Belir(
              gecikme: Duration(milliseconds: 500 + (2 - sira) * 180),
              kayma: const Offset(0, -0.6),
              sure: const Duration(milliseconds: 650),
              child: Column(children: [
                if (sira == 0) Icon(Icons.emoji_events, color: madalya[0], size: 30),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: madalya[sira]),
                  child: AvatarYuvarlak(foto: g['avatar'], ad: (g['ad'] ?? '').toString(), yaricap: sira == 0 ? 32 : 26),
                ),
                const SizedBox(height: 6),
                Text((g['ad'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                SayacMetni(((g['puan'] as num?) ?? 0).toInt(),
                    son: ' puan',
                    sure: const Duration(milliseconds: 1500),
                    stil: TextStyle(color: tema.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(height: 6),
              ]),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: yukseklik[sira]),
              duration: Duration(milliseconds: 700 + sira * 120),
              curve: Curves.easeOutBack,
              builder: (_, h, _) => Container(
                height: h.clamp(0, 200),
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [madalya[sira].withValues(alpha: 0.85), madalya[sira].withValues(alpha: 0.35)],
                  ),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                alignment: Alignment.topCenter,
                padding: const EdgeInsets.only(top: 8),
                child: h > 34
                    ? Text('${sira + 1}',
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900))
                    : null,
              ),
            ),
          ]),
        ),
      );
    }

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 4),
      color: tema.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
        child: SizedBox(
          height: 270,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [sutun(1), sutun(0), sutun(2)]),
        ),
      ),
    );
  }
}
