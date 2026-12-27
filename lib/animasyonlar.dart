import 'dart:math';
import 'package:flutter/material.dart';
import 'ayarlar.dart';


/// Alttan kayarak ve solarak beliren öğe. [sira] verilirse listelerde sırayla (kademeli) belirir.
class Belir extends StatefulWidget {
  final Widget child;
  final int sira;
  final Duration gecikme;
  final Offset kayma; // başlangıç kayması (öğe boyuna oranla)
  final Duration sure;
  const Belir(
      {super.key,
      required this.child,
      this.sira = 0,
      this.gecikme = Duration.zero,
      this.kayma = const Offset(0, 0.12),
      this.sure = const Duration(milliseconds: 420)});

  @override
  State<Belir> createState() => _BelirState();
}

class _BelirState extends State<Belir> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.sure);
  late final _egri = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    // Listelerde ilk 8 öğe sırayla gelir; sonrakiler (kaydırınca görünenler) beklemeden belirir
    final bekle = widget.gecikme + Duration(milliseconds: 55 * min(widget.sira, 8));
    if (bekle == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(bekle, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _egri,
      child: SlideTransition(
        position: Tween(begin: widget.kayma, end: Offset.zero).animate(_egri),
        child: widget.child,
      ),
    );
  }
}

/// Basılınca hafifçe içeri çöken öğe (dokunmayı engellemez).
class Basinca extends StatefulWidget {
  final Widget child;
  final double olcek;
  const Basinca({super.key, required this.child, this.olcek = 0.96});

  @override
  State<Basinca> createState() => _BasincaState();
}

class _BasincaState extends State<Basinca> {
  bool _basili = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _basili = true),
      onPointerUp: (_) => setState(() => _basili = false),
      onPointerCancel: (_) => setState(() => _basili = false),
      child: AnimatedScale(
        scale: _basili ? widget.olcek : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Sıfırdan hedef sayıya sayarak yükselen sayı.
class SayacMetni extends StatelessWidget {
  final int deger;
  final TextStyle? stil;
  final String son; // sayıdan sonra eklenecek metin (ör. " puan")
  final Duration sure;
  const SayacMetni(this.deger, {super.key, this.stil, this.son = '', this.sure = const Duration(milliseconds: 1100)});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: deger.toDouble()),
      duration: sure,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}$son', style: stil),
    );
  }
}

/// Yavaşça yukarı aşağı süzülen öğe (boş ekran ikonları için).
class Suzulen extends StatefulWidget {
  final Widget child;
  const Suzulen({super.key, required this.child});

  @override
  State<Suzulen> createState() => _SuzulenState();
}

class _SuzulenState extends State<Suzulen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -6 * Curves.easeInOut.transform(_c.value)),
        child: Transform.rotate(angle: 0.04 * (Curves.easeInOut.transform(_c.value) - 0.5), child: child),
      ),
      child: widget.child,
    );
  }
}

/// [tetik] değeri arttığında öğeyi sallar (ör. yeni bildirim gelince zil).
class Salla extends StatefulWidget {
  final Widget child;
  final int tetik;
  const Salla({super.key, required this.child, required this.tetik});

  @override
  State<Salla> createState() => _SallaState();
}

class _SallaState extends State<Salla> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didUpdateWidget(covariant Salla eski) {
    super.didUpdateWidget(eski);
    if (widget.tetik > eski.tetik) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = _c.value;
        // sönümlenen sinüs: zil sallanması
        final aci = sin(t * pi * 6) * 0.35 * (1 - t);
        return Transform.rotate(angle: aci, alignment: Alignment.topCenter, child: child);
      },
      child: widget.child,
    );
  }
}

/// Değer değişince öğeyi zıplatır (ör. takip yıldızı).
class Ziplat extends StatelessWidget {
  final Widget child;
  final Object deger;
  const Ziplat({super.key, required this.child, required this.deger});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(deger),
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.elasticOut,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: child,
    );
  }
}

/// Asistanın "yazıyor" göstergesi: sırayla zıplayan üç nokta.
class YaziyorNoktalari extends StatefulWidget {
  final Color renk;
  const YaziyorNoktalari({super.key, required this.renk});

  @override
  State<YaziyorNoktalari> createState() => _YaziyorNoktalariState();
}

class _YaziyorNoktalariState extends State<YaziyorNoktalari> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 3; i++)
          Builder(builder: (_) {
            final t = (_c.value - i * 0.15) % 1;
            final y = t < 0.4 ? -sin(t / 0.4 * pi) * 5 : 0.0;
            return Transform.translate(
              offset: Offset(0, y),
              child: Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                decoration: BoxDecoration(
                    color: widget.renk.withValues(alpha: t < 0.4 ? 1 : 0.45), shape: BoxShape.circle),
              ),
            );
          }),
      ]),
    );
  }
}

/// Alt sekme her değiştiğinde artar; [SekmeyeGelince] içindeki animasyonlar yeniden oynar.
final sekmeSecimi = ValueNotifier<int>(0);

/// Sekmeye her gelindiğinde içindeki animasyonları baştan oynatır (sekmeler arka planda hazırlandığı için).
class SekmeyeGelince extends StatelessWidget {
  final Widget child;
  const SekmeyeGelince({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: sekmeSecimi,
      builder: (_, n, _) => KeyedSubtree(key: ValueKey(n), child: child),
    );
  }
}

/// Sekmeler arası geçiş: seçili sekme yana kayarak ve solarak gelir; sekmelerin durumu korunur.
class SekmeGecisi extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const SekmeGecisi({super.key, required this.index, required this.children});

  @override
  State<SekmeGecisi> createState() => _SekmeGecisiState();
}

class _SekmeGecisiState extends State<SekmeGecisi> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  double _yon = 1;

  @override
  void didUpdateWidget(covariant SekmeGecisi eski) {
    super.didUpdateWidget(eski);
    if (widget.index != eski.index) {
      _yon = widget.index > eski.index ? 1 : -1;
      _c.forward(from: 0);
      sekmeSecimi.value++;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final egri = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: Tween<double>(begin: 0.2, end: 1).animate(egri),
      child: SlideTransition(
        position: Tween(begin: Offset(0.06 * _yon, 0), end: Offset.zero).animate(egri),
        child: IndexedStack(index: widget.index, children: widget.children),
      ),
    );
  }
}

/// Başarılı bir işlemden sonra kısa süreli kutlama: kendini çizen tik ve konfeti.
/// Ekranda yaklaşık 1,6 saniye kalır, dokununca hemen kapanır.
Future<void> basariGoster(BuildContext context, String baslik, {String? aciklama}) {
  Ses.basari();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Kapat',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (ctx, _, _) => _BasariKutusu(baslik: baslik, aciklama: aciklama),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
    ),
  );
}

class _BasariKutusu extends StatefulWidget {
  final String baslik;
  final String? aciklama;
  const _BasariKutusu({required this.baslik, this.aciklama});

  @override
  State<_BasariKutusu> createState() => _BasariKutusuState();
}

class _BasariKutusuState extends State<_BasariKutusu> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  late final _parcalar = List.generate(36, (i) => _Konfeti(Random(i * 7919 + DateTime.now().millisecond)));

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) Navigator.of(context).maybePop();
        });
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      child: Center(
        child: SizedBox(
          width: 300,
          height: 320,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(
              painter: _KonfetiBoyaci(_parcalar, _c.value),
              child: Center(
                child: Material(
                  color: tema.surface,
                  elevation: 8,
                  borderRadius: BorderRadius.circular(28),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 26, 28, 22),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: CustomPaint(painter: _TikBoyaci(_c.value, tema.primary, tema.primaryContainer)),
                      ),
                      const SizedBox(height: 14),
                      Text(widget.baslik,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      if (widget.aciklama != null) ...[
                        const SizedBox(height: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 210),
                          child: Text(widget.aciklama!,
                              textAlign: TextAlign.center, style: TextStyle(color: tema.onSurfaceVariant, fontSize: 13)),
                        ),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TikBoyaci extends CustomPainter {
  final double t;
  final Color renk, zemin;
  _TikBoyaci(this.t, this.renk, this.zemin);

  @override
  void paint(Canvas canvas, Size s) {
    final merkez = s.center(Offset.zero);
    final r = s.width / 2;
    final dolgu = Curves.easeOutBack.transform((t / 0.35).clamp(0, 1));
    canvas.drawCircle(merkez, r * dolgu, Paint()..color = zemin);
    final cember = Curves.easeInOut.transform(((t - 0.1) / 0.4).clamp(0, 1));
    final kalem = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: merkez, radius: r - 3), -pi / 2, 2 * pi * cember, false, kalem);
    final tik = Curves.easeOut.transform(((t - 0.4) / 0.3).clamp(0, 1));
    if (tik > 0) {
      final yol = Path()
        ..moveTo(s.width * 0.28, s.height * 0.52)
        ..lineTo(s.width * 0.44, s.height * 0.67)
        ..lineTo(s.width * 0.73, s.height * 0.36);
      for (final m in yol.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * tik), kalem..strokeWidth = 7);
      }
    }
  }

  @override
  bool shouldRepaint(_TikBoyaci o) => o.t != t;
}

class _Konfeti {
  final double aci, hiz, donus, boy;
  final Color renk;
  final bool yuvarlak;
  _Konfeti(Random r)
      : aci = -pi / 2 + (r.nextDouble() - 0.5) * pi * 1.3,
        hiz = 150 + r.nextDouble() * 160,
        donus = (r.nextDouble() - 0.5) * 14,
        boy = 5 + r.nextDouble() * 6,
        renk = const [
          Color(0xFF43A047),
          Color(0xFFFFC107),
          Color(0xFF29B6F6),
          Color(0xFFEF5350),
          Color(0xFFAB47BC),
          Color(0xFF66BB6A),
        ][r.nextInt(6)],
        yuvarlak = r.nextBool();
}

class _KonfetiBoyaci extends CustomPainter {
  final List<_Konfeti> parcalar;
  final double t;
  _KonfetiBoyaci(this.parcalar, this.t);

  @override
  void paint(Canvas canvas, Size s) {
    // Konfeti tik çizildikten sonra patlar
    final k = ((t - 0.42) / 0.58).clamp(0.0, 1.0);
    if (k <= 0) return;
    final merkez = Offset(s.width / 2, s.height / 2 - 30);
    for (final p in parcalar) {
      final zaman = k * 1.3;
      final x = merkez.dx + cos(p.aci) * p.hiz * zaman;
      final y = merkez.dy + sin(p.aci) * p.hiz * zaman + 260 * zaman * zaman; // yerçekimi
      final boya = Paint()..color = p.renk.withValues(alpha: (1 - k).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.donus * zaman);
      if (p.yuvarlak) {
        canvas.drawCircle(Offset.zero, p.boy / 2, boya);
      } else {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.boy, height: p.boy * 0.5), boya);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_KonfetiBoyaci o) => o.t != t;
}
