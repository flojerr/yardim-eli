import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'konum_sec.dart' show AdresAramaKutusu, ZoomTuslari, osmLisansi, turkiyeSinir;
import 'navigasyon.dart';

class HaritaEkrani extends StatefulWidget {
  final double? odakLat;
  final double? odakLng;
  final String? odakBaslik;
  const HaritaEkrani({super.key, this.odakLat, this.odakLng, this.odakBaslik});

  @override
  State<HaritaEkrani> createState() => _HaritaEkraniState();
}

class _HaritaEkraniState extends State<HaritaEkrani> {
  late double _zoom = widget.odakLat != null ? 16 : 14;
  final _kontrol = MapController();

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Color _renk(String durum) {
    switch (durum) {
      case 'ilgileniliyor':
        return Colors.blue;
      case 'onay_bekliyor':
        return Colors.purple;
      case 'cozuldu':
        return Colors.green;
      default:
        return Colors.red;
    }
  }

  Future<void> _git(double lat, double lng) async {
    try {
      final ok = await yolTarifiAc(lat, lng);
      if (!ok && mounted) _uyari();
    } catch (e) {
      if (mounted) _uyari();
    }
  }

  void _uyari() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Harita uygulaması açılamadı.')),
    );
  }

  void _detayAc(Map<String, dynamic> c, double lat, double lng) {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c['baslik'] ?? '',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(c['kategori'] ?? '',
                style: const TextStyle(color: Colors.teal)),
            const SizedBox(height: 8),
            Text(c['aciklama'] ?? ''),
            const SizedBox(height: 8),
            Text('📍 ${c['adres'] ?? ''}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _git(lat, lng),
                icon: const Icon(Icons.navigation),
                label: const Text('Git (Google Maps)'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.odakBaslik ?? 'Harita')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // Sadece yönetici onayından geçmiş (yayındaki) çağrılar
        stream: FirebaseFirestore.instance.collection('cagrilar').where('durum', whereIn: const ['bekliyor', 'ilgileniliyor', 'onay_bekliyor', 'cozuldu']).snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final markerlar = <Marker>[];
          LatLng? ilkNokta;

          for (final doc in snap.data!.docs) {
            final c = doc.data();
            if (c['lat'] == null || c['lng'] == null) continue;
            final lat = (c['lat'] as num).toDouble();
            final lng = (c['lng'] as num).toDouble();
            ilkNokta ??= LatLng(lat, lng);
            final durum = c['durum'] ?? 'bekliyor';

            markerlar.add(Marker(
              point: LatLng(lat, lng),
              width: 44,
              height: 44,
              alignment: Alignment.topCenter,
              child: GestureDetector(
                onTap: () => _detayAc(c, lat, lng),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Icon(Icons.location_on, size: 44, color: _renk(durum)),
                    if (_zoom >= 15)
                      Positioned(
                        top: 44,
                        left: -50,
                        right: -50,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              boxShadow: const [
                                BoxShadow(blurRadius: 3, color: Colors.black26)
                              ],
                            ),
                            child: Text(
                              c['baslik'] ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ));
          }

          final merkez = widget.odakLat != null
              ? LatLng(widget.odakLat!, widget.odakLng!)
              : (ilkNokta ?? const LatLng(38.6823, 29.4082));

          final harita = FlutterMap(
            mapController: _kontrol,
            options: MapOptions(
              initialCenter: merkez,
              initialZoom: _zoom,
              minZoom: 5,
              // Harita Türkiye dışına kaydırılamaz
              cameraConstraint: CameraConstraint.contain(bounds: turkiyeSinir),
              onPositionChanged: (camera, hasGesture) {
                final yakin = camera.zoom >= 15;
                if (yakin != (_zoom >= 15)) {
                  setState(() => _zoom = camera.zoom);
                } else {
                  _zoom = camera.zoom;
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.yardim_eli',
              ),
              MarkerLayer(markers: markerlar),
              osmLisansi(),
            ],
          );

          return Stack(
            children: [
              harita,
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: AdresAramaKutusu(bulundu: (k) => _kontrol.move(k, 16)),
              ),
              Positioned(
                right: 12,
                // odak kartı varsa onun üstünde dursun
                bottom: widget.odakLat != null ? 120 : 36,
                child: ZoomTuslari(kontrol: _kontrol),
              ),
              if (widget.odakLat != null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 36, // lisans yazısının üstünde kalsın, kart onu örtmesin
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(widget.odakBaslik ?? '',
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                _git(widget.odakLat!, widget.odakLng!),
                            icon: const Icon(Icons.navigation),
                            label: const Text('Git'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}