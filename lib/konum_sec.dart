import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class KonumSonuc {
  final double lat, lng;
  final String mahalle, cadde, ilce;
  const KonumSonuc(this.lat, this.lng, this.mahalle, this.cadde, this.ilce);
}

/// Koordinattan mahalle ve cadde adını bulur (bulamazsa boş döner).
Future<KonumSonuc> konumdanAdres(double lat, double lng) async {
  var mahalle = '', cadde = '', ilce = '';
  try {
    final liste = await Geocoding()
        .placemarkFromCoordinates(lat, lng, locale: const Locale('tr', 'TR'))
        .timeout(const Duration(seconds: 8));
    if (liste.isNotEmpty) {
      final p = liste.first;
      mahalle = (p.subLocality ?? '').trim();
      cadde = ((p.thoroughfare ?? '').isNotEmpty ? p.thoroughfare! : (p.street ?? '')).trim();
      ilce = ((p.subAdministrativeArea ?? '').isNotEmpty ? p.subAdministrativeArea! : (p.locality ?? '')).trim();
    }
  } catch (_) {}
  return KonumSonuc(lat, lng, mahalle, cadde, ilce);
}

Future<LatLng> mevcutKonumAl() async {
  if (!await Geolocator.isLocationServiceEnabled()) throw 'Konum servisi kapalı.';
  var izin = await Geolocator.checkPermission();
  if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
  if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) {
    throw 'Konum izni verilmedi.';
  }
  // Süre sadece konum bulmaya uygulanır; izin penceresinde bekleyen kullanıcı aceleye getirilmez.
  final p = await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 15),
      onTimeout: () => throw 'Konum bulunamadı, açık bir alanda tekrar dene.');
  return LatLng(p.latitude, p.longitude);
}

// Türkiye'yi içine alan dikdörtgen (harita bunun dışına kaydırılamaz)
final turkiyeSinir = LatLngBounds(const LatLng(35.7, 25.6), const LatLng(42.3, 44.9));

/// OpenStreetMap lisans yazısı (OSM kullanım şartı gereği her haritada görünmeli).
Widget osmLisansi() => SimpleAttributionLayer.singleLink(text: '© OpenStreetMap katkıda bulunanları');

class ZoomTuslari extends StatelessWidget {
  final MapController kontrol;
  const ZoomTuslari({super.key, required this.kontrol});

  void _yakinlastir(double fark) {
    final k = kontrol.camera;
    kontrol.move(k.center, (k.zoom + fark).clamp(5.0, 19.0));
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FloatingActionButton.small(
        heroTag: null,
        tooltip: 'Yakınlaştır',
        onPressed: () => _yakinlastir(1),
        child: const Icon(Icons.add),
      ),
      const SizedBox(height: 8),
      FloatingActionButton.small(
        heroTag: null,
        tooltip: 'Uzaklaştır',
        onPressed: () => _yakinlastir(-1),
        child: const Icon(Icons.remove),
      ),
    ]);
  }
}

/// Haritanın üstünde duran adres arama kutusu. Türkiye içinde bulunan ilk sonucu [bulundu]'ya verir.
class AdresAramaKutusu extends StatefulWidget {
  final void Function(LatLng konum) bulundu;
  const AdresAramaKutusu({super.key, required this.bulundu});

  @override
  State<AdresAramaKutusu> createState() => _AdresAramaKutusuState();
}

class _AdresAramaKutusuState extends State<AdresAramaKutusu> {
  final _arama = TextEditingController();
  bool _araniyor = false;

  @override
  void dispose() {
    _arama.dispose();
    super.dispose();
  }

  void _mesaj(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _ara() async {
    final q = _arama.text.trim();
    if (q.isEmpty || _araniyor) return;
    FocusScope.of(context).unfocus();
    setState(() => _araniyor = true);
    try {
      final liste = await Geocoding().locationFromAddress('$q, Türkiye').timeout(const Duration(seconds: 10));
      final bulunan = liste
          .map((l) => LatLng(l.latitude, l.longitude))
          .where((k) => turkiyeSinir.contains(k))
          .toList();
      if (bulunan.isEmpty) {
        _mesaj('Türkiye içinde böyle bir adres bulunamadı.');
      } else {
        widget.bulundu(bulunan.first);
      }
    } catch (_) {
      _mesaj('Adres bulunamadı, farklı yazmayı dene.');
    } finally {
      if (mounted) setState(() => _araniyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: TextField(
        controller: _arama,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _ara(),
        decoration: InputDecoration(
          hintText: 'Adres ara (örn. Uşak Üniversitesi)',
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          suffixIcon: _araniyor
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(icon: const Icon(Icons.search), onPressed: _ara),
        ),
      ),
    );
  }
}

class KonumSec extends StatefulWidget {
  final LatLng? baslangic;
  const KonumSec({super.key, this.baslangic});

  @override
  State<KonumSec> createState() => _KonumSecState();
}

class _KonumSecState extends State<KonumSec> {
  final _kontrol = MapController();
  late LatLng _merkez = widget.baslangic ?? const LatLng(38.6823, 29.4082);
  String _metin = 'Haritayı kaydırarak konumu seç';
  Timer? _zamanlayici;
  bool _bekle = false;

  @override
  void dispose() {
    _zamanlayici?.cancel();
    super.dispose();
  }

  Future<void> _adresBul() async {
    final s = await konumdanAdres(_merkez.latitude, _merkez.longitude);
    if (!mounted) return;
    final parca = [s.mahalle, s.cadde, s.ilce].where((x) => x.isNotEmpty).join(', ');
    setState(() => _metin = parca.isEmpty ? 'Bu noktanın adresi bulunamadı' : parca);
  }

  Future<void> _mevcutaGit() async {
    try {
      final k = await mevcutKonumAl();
      _kontrol.move(k, 17);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _sec() async {
    setState(() => _bekle = true);
    final s = await konumdanAdres(_merkez.latitude, _merkez.longitude);
    if (mounted) Navigator.pop(context, s);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Konum seç')),
      body: Column(
        children: [
          // Harita ve lisans yazısı üstte; buton haritanın dışında, altta
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _kontrol,
                  options: MapOptions(
                    initialCenter: _merkez,
                    initialZoom: 16,
                    minZoom: 5,
                    cameraConstraint: CameraConstraint.contain(bounds: turkiyeSinir),
                    onPositionChanged: (kamera, hareket) {
                      _merkez = kamera.center;
                      _zamanlayici?.cancel();
                      _zamanlayici = Timer(const Duration(milliseconds: 700), _adresBul);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.yardim_eli',
                    ),
                    osmLisansi(),
                  ],
                ),
                const Center(
                  child: Padding(
                      padding: EdgeInsets.only(bottom: 40), child: Icon(Icons.location_on, size: 48, color: Colors.red)),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Column(children: [
                    AdresAramaKutusu(bulundu: (k) => _kontrol.move(k, 17)),
                    const SizedBox(height: 6),
                    Card(
                      margin: EdgeInsets.zero,
                      child: SizedBox(width: double.infinity, child: Padding(padding: const EdgeInsets.all(12), child: Text(_metin))),
                    ),
                  ]),
                ),
                Positioned(right: 12, bottom: 92, child: ZoomTuslari(kontrol: _kontrol)),
                Positioned(
                  right: 12,
                  bottom: 36,
                  child: FloatingActionButton.small(
                      heroTag: 'mevcutKonum', onPressed: _mevcutaGit, child: const Icon(Icons.my_location)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(onPressed: _bekle ? null : _sec, child: const Text('Bu konumu seç')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
