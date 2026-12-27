import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'ayarlar.dart';
import 'destek_ekrani.dart';
import 'yardimcilar.dart';

/// Onaylı hesap: e-postasını doğrulamış ya da yönetici tarafından onaylanmış hesap.
/// Alanı hiç olmayan eski hesaplar onaylı sayılır; yeni hesaplar `hesapOnayli: false` ile açılır.
bool hesapOnayliMi(Map<String, dynamic>? u) => u?['rol'] == 'yonetici' || u?['hesapOnayli'] != false;

/// E-posta doğrulandıysa Firestore'daki hesap onayını açar.
/// Yönetici onayı elle kaldırdıysa kullanıcı kendini yeniden onaylayamaz.
/// Dönen değer: hesap şu an onaylı mı.
Future<bool> epostaOnayiniEsitle() async {
  final auth = FirebaseAuth.instance;
  final kullanici = auth.currentUser;
  if (kullanici == null) return false;
  final ref = FirebaseFirestore.instance.collection('users').doc(kullanici.uid);
  final u = (await ref.get().timeout(agSuresi)).data();
  if (hesapOnayliMi(u)) return true;
  if (u?['hesapOnayKaldirildi'] == true) return false;
  await kullanici.reload().timeout(agSuresi);
  if (auth.currentUser?.emailVerified != true) return false;
  // Kurallar e-posta onayını oturum anahtarından okur; anahtarı yenile
  await auth.currentUser!.getIdToken(true).timeout(agSuresi);
  await ref.update({'hesapOnayli': true, 'hesapOnayTarih': FieldValue.serverTimestamp()}).timeout(agSuresi);
  return true;
}

/// İşlemden önce çağrılır. Hesap onaylı değilse açıklama gösterip false döner.
Future<bool> hesapOnayIste(BuildContext context, Map<String, dynamic>? u, String islem) async {
  if (hesapOnayliMi(u)) return true;
  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.mark_email_unread_outlined, size: 36),
      title: const Text('Önce hesabını doğrula'),
      content: Text(u?['hesapOnayKaldirildi'] == true
          ? 'Hesap onayın yönetici tarafından kaldırıldı. $islem için destek talebi açabilirsin.'
          : '$islem için e-posta adresini doğrulaman gerekiyor. Bu, sahte hesapların önüne geçmek için.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const DogrulamaEkrani()));
          },
          child: const Text('Doğrula'),
        ),
      ],
    ),
  );
  return false;
}

/// Çağrılar sayfasının üstünde, onaysız hesaplara görünen şerit.
class DogrulamaSeridi extends StatelessWidget {
  final Map<String, dynamic>? u;
  const DogrulamaSeridi({super.key, required this.u});

  @override
  Widget build(BuildContext context) {
    if (u == null || hesapOnayliMi(u)) return const SizedBox.shrink();
    final tema = Theme.of(context).colorScheme;
    return Material(
      color: tema.tertiaryContainer,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DogrulamaEkrani())),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Icon(Icons.mark_email_unread_outlined, color: tema.onTertiaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                u?['hesapOnayKaldirildi'] == true
                    ? 'Hesap onayın kaldırıldı. Çağrı açamaz, yorum yapamazsın.'
                    : 'Hesabın henüz onaylı değil. Çağrı açmak ve yardım etmek için e-postanı doğrula.',
                style: TextStyle(color: tema.onTertiaryContainer, fontSize: 13),
              ),
            ),
            Icon(Icons.chevron_right, color: tema.onTertiaryContainer),
          ]),
        ),
      ),
    );
  }
}

class DogrulamaEkrani extends StatefulWidget {
  const DogrulamaEkrani({super.key});

  @override
  State<DogrulamaEkrani> createState() => _DogrulamaEkraniState();
}

class _DogrulamaEkraniState extends State<DogrulamaEkrani> {
  bool _bekle = false;
  String? _mesaj;
  bool _hata = false;

  void _yaz(String m, {bool hata = false}) {
    if (mounted) {
      setState(() {
        _mesaj = m;
        _hata = hata;
      });
    }
  }

  Future<void> _gonder() async {
    setState(() => _bekle = true);
    try {
      await FirebaseAuth.instance.setLanguageCode('tr');
      await FirebaseAuth.instance.currentUser!.sendEmailVerification().timeout(agSuresi);
      _yaz('Doğrulama bağlantısı gönderildi. Gelen kutunu ve spam klasörünü kontrol et.');
    } on FirebaseAuthException catch (e) {
      _yaz(e.code == 'too-many-requests'
          ? 'Çok sık istek gönderildi, birkaç dakika sonra tekrar dene.'
          : 'Gönderilemedi: ${hataMetni(e)}', hata: true);
    } catch (e) {
      _yaz('Gönderilemedi: ${hataMetni(e)}', hata: true);
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  Future<void> _kontrolEt() async {
    setState(() => _bekle = true);
    try {
      if (await epostaOnayiniEsitle()) {
        Ses.basari();
        if (!mounted) return;
        final m = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        m.showSnackBar(const SnackBar(content: Text('Hesabın onaylandı. Artık çağrı açabilirsin!')));
        return;
      }
      _yaz('E-postan henüz doğrulanmamış görünüyor. Bağlantıya tıkladıktan sonra tekrar dene.', hata: true);
    } catch (e) {
      _yaz('Kontrol edilemedi: ${hataMetni(e)}', hata: true);
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final eposta = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Hesap doğrulama')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (context, s) {
          final u = s.data?.data();
          final kaldirildi = u?['hesapOnayKaldirildi'] == true;
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: tema.primaryContainer, shape: BoxShape.circle),
                  child: Icon(hesapOnayliMi(u) ? Icons.verified : Icons.mark_email_unread_outlined,
                      size: 48, color: tema.onPrimaryContainer),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                hesapOnayliMi(u) ? 'Hesabın onaylı' : (kaldirildi ? 'Hesap onayın kaldırıldı' : 'E-postanı doğrula'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                hesapOnayliMi(u)
                    ? 'Çağrı açabilir, yorum yapabilir ve çağrılara yardım edebilirsin.'
                    : kaldirildi
                        ? 'Yönetici hesabının onayını kaldırdı. Bunun bir hata olduğunu düşünüyorsan destek talebi aç.'
                        : 'Sahte hesapların önüne geçmek için çağrı açmadan önce e-posta adresini doğrulamalısın.\n\n'
                            '$eposta adresine gelen bağlantıya tıkla, sonra aşağıdaki “Doğruladım” düğmesine bas.',
                textAlign: TextAlign.center,
                style: TextStyle(color: tema.onSurfaceVariant),
              ),
              const SizedBox(height: 22),
              if (!hesapOnayliMi(u) && !kaldirildi) ...[
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Doğruladım'),
                    onPressed: _bekle ? null : _kontrolEt,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.send_outlined),
                    label: const Text('Doğrulama bağlantısını tekrar gönder'),
                    onPressed: _bekle ? null : _gonder,
                  ),
                ),
              ],
              if (kaldirildi)
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.support_agent),
                    label: const Text('Destek talebi aç'),
                    onPressed: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const DestekEkrani())),
                  ),
                ),
              if (_bekle) const Padding(padding: EdgeInsets.only(top: 16), child: Center(child: CircularProgressIndicator())),
              if (_mesaj != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(_mesaj!,
                      textAlign: TextAlign.center, style: TextStyle(color: _hata ? tema.error : tema.primary)),
                ),
            ],
          );
        },
      ),
    );
  }
}
