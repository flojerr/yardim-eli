import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

/// İnternet yokken uygulamanın üstüne tam ekran uyarı koyar.
/// Kameradan ya da başka uygulamadan dönünce yanlış alarm vermemek için
/// uyarı ancak üst üste iki kontrol başarısız olursa gösterilir.
class InternetKapisi extends StatefulWidget {
  final Widget child;
  const InternetKapisi({super.key, required this.child});

  @override
  State<InternetKapisi> createState() => _InternetKapisiState();
}

class _InternetKapisiState extends State<InternetKapisi> with WidgetsBindingObserver {
  bool _bagli = true;
  bool _ilkKontrol = true;
  int _basarisiz = 0;
  DateTime _sonDonus = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _zamanlayici;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _kontrol();
    _zamanlayici = Timer.periodic(const Duration(seconds: 5), (_) => _kontrol());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _zamanlayici?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _basarisiz = 0;
      _sonDonus = DateTime.now();
    }
  }

  Future<void> _kontrol({bool zorla = false}) async {
    if (!zorla && DateTime.now().difference(_sonDonus) < const Duration(seconds: 6)) return;
    var bagli = false;
    try {
      final r = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 4));
      bagli = r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {}
    if (!mounted) return;
    if (bagli) {
      _basarisiz = 0;
      if (!_bagli || _ilkKontrol) {
        setState(() {
          _bagli = true;
          _ilkKontrol = false;
        });
      }
    } else {
      _basarisiz++;
      if ((_basarisiz >= 2 || _ilkKontrol || zorla) && (_bagli || _ilkKontrol)) {
        setState(() {
          _bagli = false;
          _ilkKontrol = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_ilkKontrol && !_bagli)
          Positioned.fill(
            child: Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.wifi_off_rounded, size: 72, color: tema.error),
                        const SizedBox(height: 20),
                        Text('İnternet bağlantınızı kontrol edin',
                            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text('Yardım Eli’ni kullanmak için internet gerekli. Bağlantı gelince otomatik devam edersin.',
                            textAlign: TextAlign.center, style: TextStyle(color: tema.onSurfaceVariant)),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                            onPressed: () => _kontrol(zorla: true),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tekrar dene')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
