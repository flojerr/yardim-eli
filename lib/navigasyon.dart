import 'package:url_launcher/url_launcher.dart';

/// Önce Google Maps navigasyonunu doğrudan başlatmayı dener,
/// olmazsa yol tarifi sayfasını açar.
Future<bool> yolTarifiAc(double lat, double lng) async {
  final nav = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
  if (await canLaunchUrl(nav)) {
    return launchUrl(nav);
  }
  final web = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
  return launchUrl(web, mode: LaunchMode.externalApplication);
}