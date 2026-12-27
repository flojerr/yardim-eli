import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'animasyonlar.dart';
import 'package:flutter/services.dart';
import 'ayarlar.dart';
import 'yardimcilar.dart';
import 'yasal_metinler.dart';

class GirisEkrani extends StatefulWidget {
  const GirisEkrani({super.key});

  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  final _ad = TextEditingController();
  final _soyad = TextEditingController();
  final _telefon = TextEditingController();
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  final _sifre2 = TextEditingController();
  bool _kayitModu = false;
  bool _yukleniyor = false;
  bool _soyadGizli = false;
  bool _sartlar = false;
  bool _bildirimIzni = true;
  String? _hata;
  String? _bilgi;

  Future<void> _gonder() async {
    final tel = _telefon.text.replaceAll(RegExp(r'\D'), '');
    if (_kayitModu) {
      if (_ad.text.trim().isEmpty || _soyad.text.trim().isEmpty) {
        setState(() => _hata = 'Ad ve soyad boş olamaz.');
        return;
      }
      if (!RegExp(r'^0?5\d{9}$').hasMatch(tel)) {
        setState(() => _hata = 'Telefon numarasını 05XX XXX XX XX biçiminde yaz.');
        return;
      }
      if (_sifre.text != _sifre2.text) {
        setState(() => _hata = 'Şifreler aynı değil.');
        return;
      }
      if (!_sartlar) {
        setState(() => _hata = 'Devam etmek için şartları ve aydınlatma metnini kabul etmelisin.');
        return;
      }
    }
    setState(() {
      _yukleniyor = true;
      _hata = null;
      _bilgi = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_kayitModu) {
        final k = await auth
            .createUserWithEmailAndPassword(email: _eposta.text.trim(), password: _sifre.text.trim())
            .timeout(const Duration(seconds: 20));
        final kimlik = await kimlikAl(k.user!.uid);
        await FirebaseFirestore.instance.collection('users').doc(k.user!.uid).set({
          'kimlik': ?kimlik,
          'ad': _ad.text.trim(),
          'soyad': _soyad.text.trim(),
          'telefon': tel,
          'eposta': _eposta.text.trim(),
          'soyadGizli': _soyadGizli,
          'gorunenAd': adSoyad(_ad.text, _soyad.text, _soyadGizli),
          'rol': 'ihbarci',
          'puan': 0,
          'onayli': true, // gönüllü onayı (rol gonullu olunca anlamlı)
          'hesapOnayli': false, // e-posta doğrulanınca ya da yönetici onaylayınca true olur
          'sartlarOnayi': FieldValue.serverTimestamp(),
          'bildirimIzni': _bildirimIzni,
          'olusturma': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 20));
        // Doğrulama bağlantısını hemen gönder; gitmezse kullanıcı doğrulama ekranından tekrar isteyebilir
        try {
          await auth.setLanguageCode('tr');
          await k.user!.sendEmailVerification().timeout(agSuresi);
        } catch (_) {}
        await Ayarlar.bildirimKaydet(_bildirimIzni);
      } else {
        await auth
            .signInWithEmailAndPassword(email: _eposta.text.trim(), password: _sifre.text.trim())
            .timeout(const Duration(seconds: 20));
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _hata = _hataMesaji(e.code));
    } on TimeoutException {
      setState(() => _hata = 'Bağlantı zaman aşımına uğradı, internetini kontrol edip tekrar dene.');
    } catch (e) {
      setState(() => _hata = 'Bir hata oluştu, tekrar dene.');
    } finally {
      if (mounted) setState(() => _yukleniyor = false);
    }
  }

  Future<void> _sifreSifirla() async {
    final e = _eposta.text.trim();
    if (e.isEmpty) {
      setState(() {
        _bilgi = null;
        _hata = 'Önce e-posta adresini yaz.';
      });
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: e).timeout(const Duration(seconds: 20));
      setState(() {
        _hata = null;
        _bilgi = 'Şifre sıfırlama bağlantısı e-postana gönderildi. Gelen kutunu ve spam klasörünü kontrol et.';
      });
    } on FirebaseAuthException catch (err) {
      setState(() {
        _bilgi = null;
        _hata = _hataMesaji(err.code);
      });
    } catch (_) {
      setState(() {
        _bilgi = null;
        _hata = 'Gönderilemedi, internetini kontrol edip tekrar dene.';
      });
    }
  }

  String _hataMesaji(String kod) {
    switch (kod) {
      case 'invalid-email':
        return 'E-posta adresi geçersiz.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-posta veya şifre hatalı.';
      case 'email-already-in-use':
        return 'Bu e-posta zaten kayıtlı.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalı.';
      case 'network-request-failed':
        return 'İnternet bağlantını kontrol et.';
      default:
        return 'İşlem yapılamadı ($kod).';
    }
  }

  Widget _alan(TextEditingController c, String etiket, IconData ikon,
      {bool gizli = false, TextInputType? tip, String? ipucu, List<TextInputFormatter>? bicim}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: gizli,
        keyboardType: tip,
        inputFormatters: bicim,
        decoration: InputDecoration(
            labelText: etiket, hintText: ipucu, prefixIcon: Icon(ikon), border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) => Transform.scale(scale: 0.4 + 0.6 * v, child: child),
                    child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/logo.png',
                      width: 104,
                      height: 104,
                      // dosya yoksa eski simgeyi göster
                      errorBuilder: (_, _, _) => Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: tema.primaryContainer, shape: BoxShape.circle),
                        child: Icon(Icons.volunteer_activism, size: 48, color: tema.onPrimaryContainer),
                      ),
                    ),
                  )),
                  const SizedBox(height: 12),
                  Belir(
                    gecikme: const Duration(milliseconds: 250),
                    child: Text('Yardım Eli',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(_kayitModu ? 'Hesap oluştur' : 'Giriş yap',
                        key: ValueKey(_kayitModu), style: TextStyle(color: tema.onSurfaceVariant)),
                  ),
                  const SizedBox(height: 24),
                  if (_kayitModu) ...[
                    Row(children: [
                      Expanded(child: _alan(_ad, 'Ad', Icons.person_outline)),
                      const SizedBox(width: 10),
                      Expanded(child: _alan(_soyad, 'Soyad', Icons.person_outline)),
                    ]),
                    _alan(_telefon, 'Telefon', Icons.phone_outlined,
                        tip: TextInputType.phone, ipucu: '05XX XXX XX XX', bicim: [TelefonFormatter()]),
                  ],
                  _alan(_eposta, 'E-posta', Icons.mail_outline, tip: TextInputType.emailAddress),
                  _alan(_sifre, 'Şifre', Icons.lock_outline, gizli: true),
                  if (_kayitModu) _alan(_sifre2, 'Şifreyi doğrula', Icons.lock_reset, gizli: true),
                  if (_kayitModu) ...[
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _soyadGizli,
                      onChanged: (v) => setState(() => _soyadGizli = v ?? false),
                      title: const Text('Soyadımın sadece ilk harfi görünsün'),
                      subtitle: const Text('Diğer kullanıcılar “Ayşe K.” gibi görür. Sonradan değiştirebilirsin.'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _bildirimIzni,
                      onChanged: (v) => setState(() => _bildirimIzni = v ?? false),
                      title: const Text('Uygulama içi bildirimleri almak istiyorum'),
                      subtitle: const Text('Çağrın üstlenildiğinde, tamamlandığında ve değerlendirme zamanı geldiğinde haber verilir.'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _sartlar,
                      onChanged: (v) => setState(() => _sartlar = v ?? false),
                      title: const Text('Kullanım Şartları’nı okudum ve kabul ediyorum; Aydınlatma Metni’ni okudum.'),
                    ),
                    Wrap(spacing: 4, children: [
                      TextButton(
                          onPressed: () => metinGoster(context, 'Kullanım şartları', kullanimSartlari),
                          child: const Text('Kullanım şartları')),
                      TextButton(
                          onPressed: () => metinGoster(context, 'Aydınlatma metni', aydinlatmaMetni),
                          child: const Text('Aydınlatma metni')),
                    ]),
                  ],
                  if (_hata != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_hata!, textAlign: TextAlign.center, style: TextStyle(color: tema.error)),
                    ),
                  if (_bilgi != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_bilgi!, textAlign: TextAlign.center, style: TextStyle(color: tema.primary)),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: _yukleniyor ? null : _gonder,
                      child: _yukleniyor
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_kayitModu ? 'Kayıt ol' : 'Giriş yap'),
                    ),
                  ),
                  if (!_kayitModu) TextButton(onPressed: _sifreSifirla, child: const Text('Şifremi unuttum')),
                  TextButton(
                    onPressed: () => setState(() {
                      _kayitModu = !_kayitModu;
                      _hata = null;
                      _bilgi = null;
                    }),
                    child: Text(_kayitModu ? 'Zaten hesabım var, giriş yap' : 'Hesabın yok mu? Kayıt ol'),
                  ),
                  TextButton(
                    onPressed: () => showLicensePage(context: context, applicationName: 'Yardım Eli'),
                    child: const Text('Açık kaynak lisansları'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
