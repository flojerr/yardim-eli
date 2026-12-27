import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'ayarlar.dart';
import 'giris_ekrani.dart';
import 'yasakli_ekrani.dart';
import 'internet_kapisi.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await Ayarlar.yukle();
  runApp(const YardimEliApp());
}

// Koyu tema: saf siyah yerine yumuşak gri-yeşil tonlar
const _koyuZemin = Color(0xFF2B302D);

// Sayfa geçişleri: yeni ekran sağdan kayarak ve solarak gelir
const _gecisler = PageTransitionsTheme(builders: {
  TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
});

final ThemeData acikTema = ThemeData(
    colorSchemeSeed: Colors.green, brightness: Brightness.light, useMaterial3: true, pageTransitionsTheme: _gecisler);

final ThemeData koyuTema = ThemeData(
  useMaterial3: true,
  pageTransitionsTheme: _gecisler,
  scaffoldBackgroundColor: _koyuZemin,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.green,
    brightness: Brightness.dark,
    surface: _koyuZemin,
  ).copyWith(
    surfaceContainerLowest: const Color(0xFF252A27),
    surfaceContainerLow: const Color(0xFF2F3532),
    surfaceContainer: const Color(0xFF353B38),
    surfaceContainerHigh: const Color(0xFF3B413E),
    surfaceContainerHighest: const Color(0xFF424845),
  ),
);

class YardimEliApp extends StatelessWidget {
  const YardimEliApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: Ayarlar.tema,
      builder: (context, mod, _) => MaterialApp(
        title: 'Yardım Eli',
        debugShowCheckedModeBanner: false,
        // Kopyala/Yapıştır menüsü, tarih seçici gibi hazır metinler Türkçe
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        themeMode: mod,
        theme: acikTema,
        darkTheme: koyuTema,
        builder: (context, child) => InternetKapisi(child: child ?? const SizedBox.shrink()),
        home: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            return snapshot.hasData ? const HesapKapisi() : const GirisEkrani();
          },
        ),
      ),
    );
  }
}
