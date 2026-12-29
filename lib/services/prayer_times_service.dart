import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PrayerLocation {
  const PrayerLocation(this.name, this.latitude, this.longitude);
  final String name;
  final double latitude;
  final double longitude;
}

class PrayerTimesService {
  PrayerTimesService._();
  static final instance = PrayerTimesService._();
  Map<String, String>? _cache;
  String? _cacheKey;

  // Shared fallback used only when the user has no usable GPS location.
  static const fallbackLatitude = 22.08;
  static const fallbackLongitude = 88.24;
  static const fallbackLocationName = 'কুলপি (ডিফল্ট)';
  // Offset order: Imsak, Fajr, Sunrise, Dhuhr, Asr, Maghrib, Sunset, Isha, Midnight.
  // Maghrib and Sunset use the same astronomical boundary, so Maghrib has no
  // extra offset here. Order: Imsak,Fajr,Sunrise,Dhuhr,Asr,Maghrib,Sunset,Isha,Midnight.
  static const tune = <int>[0, -1, 0, 0, -1, 0, 0, -1, 0];
  static const _names = ['Imsak', 'Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Sunset', 'Isha', 'Midnight'];
  static const _locationNameKey = 'prayer_location_name';
  static const _locationLatKey = 'prayer_location_latitude';
  static const _locationLonKey = 'prayer_location_longitude';
  static const _locationSourceKey = 'prayer_location_source';

  Future<PrayerLocation> loadLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_locationLatKey);
    final lon = prefs.getDouble(_locationLonKey);
    final name = prefs.getString(_locationNameKey);
    final source = prefs.getString(_locationSourceKey);
    // Older builds saved browser GPS as the generic name "Current location".
    // Do not reuse that stale value; the safe default is Kulpi.
    if (lat == null || lon == null || name == null || name.isEmpty || source != 'user-selected') {
      return const PrayerLocation(fallbackLocationName, fallbackLatitude, fallbackLongitude);
    }
    return PrayerLocation(name, lat, lon);
  }

  Future<void> saveLocation(PrayerLocation location) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_locationNameKey, location.name);
    await prefs.setDouble(_locationLatKey, location.latitude);
    await prefs.setDouble(_locationLonKey, location.longitude);
    await prefs.setString(_locationSourceKey, 'user-selected');
  }

  Future<List<PrayerLocation>> searchLocations(String query) async {
    final name = query.trim();
    if (name.length < 2) return const [];
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': name, 'count': '8', 'language': 'en', 'format': 'json',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw Exception('Geocoding ${response.statusCode}');
    final results = (jsonDecode(response.body) as Map<String, dynamic>)['results'];
    if (results is! List) return const [];
    return results.whereType<Map>().map((item) {
      final lat = (item['latitude'] as num?)?.toDouble();
      final lon = (item['longitude'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      final place = [item['name'], item['admin1'], item['country']]
          .whereType<String>().where((part) => part.isNotEmpty).join(', ');
      return PrayerLocation(place, lat, lon);
    }).whereType<PrayerLocation>().toList();
  }

  Future<Map<String, String>> getTimes({required double latitude, required double longitude, int school = 1, DateTime? date}) async {
    final day = date ?? DateTime.now();
    final key = '${day.year}-${day.month}-${day.day}-$latitude-$longitude-school:$school';
    if (_cacheKey == key && _cache != null) return _cache!;
    final formatted = '${day.day.toString().padLeft(2, '0')}-${day.month.toString().padLeft(2, '0')}-${day.year}';
    final uri = Uri.https('api.aladhan.com', '/v1/timings/$formatted', {
      'latitude': latitude.toString(), 'longitude': longitude.toString(), 'method': '1', 'school': school.toString(),
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw Exception('Prayer API ${response.statusCode}');
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final raw = (body['data'] as Map<String, dynamic>?)?['timings'] as Map<String, dynamic>?;
    if (raw == null) throw const FormatException('Prayer timings are missing');
    final result = <String, String>{};
    for (var i = 0; i < _names.length; i++) {
      final name = _names[i];
      final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw[name]?.toString() ?? '');
      if (match == null) throw FormatException('Invalid or missing prayer timing: $name');
      final hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      if (hour > 23 || minute > 59) throw FormatException('Invalid prayer timing: $name');
      result[name] = _formatTime(hour * 60 + minute + tune[i]);
    }
    // Maghrib begins at sunset. Keep both labels on the same astronomical
    // boundary instead of showing two different minute values.
    result['Maghrib'] = result['Sunset']!;
    _cacheKey = key;
    _cache = result;
    return result;
  }

  String _formatTime(int totalMinutes) {
    final minutes = totalMinutes % (24 * 60);
    final hour24 = minutes ~/ 60;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '${hour12.toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')} ${hour24 >= 12 ? 'PM' : 'AM'}';
  }
}
