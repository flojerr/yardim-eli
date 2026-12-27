import 'package:flutter/material.dart';
import 'ayarlar.dart';
import 'destek_ekrani.dart';
import 'asistan.dart';
import 'gorev_kurallari.dart';
import 'yasal_metinler.dart';

class AyarlarEkrani extends StatelessWidget {
  const AyarlarEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        children: [
          const ListTile(title: Text('Tema', style: TextStyle(fontWeight: FontWeight.w700))),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: Ayarlar.tema,
            builder: (context, m, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Otomatik'), icon: Icon(Icons.brightness_auto)),
                  ButtonSegment(value: ThemeMode.light, label: Text('Açık'), icon: Icon(Icons.light_mode)),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Koyu'), icon: Icon(Icons.dark_mode)),
                ],
                selected: {m},
                onSelectionChanged: (s) {
                  Ayarlar.temaKaydet(s.first);
                  Ses.tik();
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<bool>(
            valueListenable: Ayarlar.ses,
            builder: (context, v, _) => SwitchListTile(
              title: const Text('Uygulama sesleri'),
              subtitle: const Text('Kısa tık sesleri ve hafif titreşim'),
              value: v,
              onChanged: (x) {
                Ayarlar.sesKaydet(x);
                if (x) Ses.tik();
              },
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: Ayarlar.bildirim,
            builder: (context, v, _) => SwitchListTile(
              title: const Text('Uygulama içi bildirimler'),
              subtitle: const Text('Uygulama açıkken yeni bildirimde üstte uyarı gösterilir'),
              value: v,
              onChanged: (x) => Ayarlar.bildirimKaydet(x),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.smart_toy_outlined),
            title: const Text('Yardım asistanı'),
            subtitle: const Text('Sık sorulan sorular, anında yanıt'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AsistanEkrani())),
          ),
          ListTile(
            leading: const Icon(Icons.support_agent),
            title: const Text('Destek talepleri'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DestekEkrani())),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Kullanım şartları'),
            onTap: () => metinGoster(context, 'Kullanım şartları', kullanimSartlari),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Aydınlatma metni'),
            onTap: () => metinGoster(context, 'Aydınlatma metni', aydinlatmaMetni),
          ),
          ListTile(
            leading: const Icon(Icons.rule_outlined),
            title: const Text('Gönüllü görev kuralları'),
            onTap: () => gorevKurallariniGoster(context),
          ),
          ListTile(
            leading: const Icon(Icons.code),
            title: const Text('Açık kaynak lisansları'),
            onTap: () => showLicensePage(context: context, applicationName: 'Yardım Eli'),
          ),
        ],
      ),
    );
  }
}
