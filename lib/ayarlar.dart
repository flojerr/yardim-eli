import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Ayarlar {
  static final ValueNotifier<ThemeMode> tema = ValueNotifier(ThemeMode.system);
  static final ValueNotifier<bool> ses = ValueNotifier(true);
  static final ValueNotifier<bool> bildirim = ValueNotifier(true);

  static Future<void> yukle() async {
    try {
      final p = await SharedPreferences.getInstance();
      tema.value = ThemeMode.values[(p.getInt('tema') ?? 0).clamp(0, 2)];
      ses.value = p.getBool('ses') ?? true;
      bildirim.value = p.getBool('bildirim') ?? true;
    } catch (_) {}
  }

  static Future<void> temaKaydet(ThemeMode m) async {
    tema.value = m;
    try {
      (await SharedPreferences.getInstance()).setInt('tema', m.index);
    } catch (_) {}
  }

  static Future<void> sesKaydet(bool v) async {
    ses.value = v;
    try {
      (await SharedPreferences.getInstance()).setBool('ses', v);
    } catch (_) {}
  }

  static Future<void> bildirimKaydet(bool v) async {
    bildirim.value = v;
    try {
      (await SharedPreferences.getInstance()).setBool('bildirim', v);
    } catch (_) {}
  }
}

/// Kısa, abartısız sesler ve hafif titreşim
class Ses {
  static void tik() {
    if (!Ayarlar.ses.value) return;
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.selectionClick();
  }

  static void basari() {
    if (!Ayarlar.ses.value) return;
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();
  }

  static void hata() {
    if (!Ayarlar.ses.value) return;
    HapticFeedback.heavyImpact();
  }
}
