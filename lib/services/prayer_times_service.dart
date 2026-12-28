import 'dart:convert';
import 'package:http/http.dart' as http;

class PrayerTimesService {
  PrayerTimesService._();
  static final instance = PrayerTimesService._();

  Map<String, String>? _cache;
  String? _cacheKey;
  Future<Map<String, String>> getTimes({required double latitude, required double longitude, DateTime? date}) async {
    final day = date ?? DateTime.now();
    final key = '${day.year}-${day.month}-${day.day}-$latitude-$longitude';
    if (_cacheKey == key && _cache != null) return _cache!;
    final formatted = '${day.day.toString().padLeft(2, '0')}-${day.month.toString().padLeft(2, '0')}-${day.year}';
    final uri = Uri.parse('https://api.aladhan.com/v1/timings/$formatted?latitude=$latitude&longitude=$longitude&method=1&school=1');
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw Exception('Prayer API ${response.statusCode}');
    final raw = jsonDecode(response.body)['data']['timings'] as Map<String, dynamic>;
    final result = <String, String>{};
    for (final name in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Sunset', 'Maghrib', 'Isha']) {
      final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw[name]?.toString() ?? '');
      if (match == null) continue;
      final hour = int.parse(match.group(1)!);
      result[name] = '${(hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0')}:${match.group(2)} ${hour >= 12 ? 'PM' : 'AM'}';
    }
    if (result['Maghrib'] != null) result['Sunset'] = result['Maghrib']!;
    for (final name in ['Asr', 'Maghrib', 'Isha']) {
      if (result[name] != null) result[name] = _plusOneMinute(result[name]!);
    }
    if (result['Maghrib'] != null) result['Sunset'] = result['Maghrib']!;
    _cacheKey = key; _cache = result;
    return result;
  }

  String _plusOneMinute(String value) {
    final m = RegExp(r'^(\d{2}):(\d{2})\s(AM|PM)$').firstMatch(value);
    if (m == null) return value;
    var hour = int.parse(m.group(1)!); var minute = int.parse(m.group(2)!) + 1;
    if (minute == 60) { minute = 0; hour = hour == 12 ? 1 : hour + 1; }
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} ${m.group(3)}';
  }
}
