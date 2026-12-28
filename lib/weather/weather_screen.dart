import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../main.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});
  @override State<WeatherScreen> createState() => _WeatherState();
}

class _WeatherState extends State<WeatherScreen> {
  Map<String, dynamic>? data;
  bool loading = true;
  DateTime now = DateTime.now();
  Timer? clock;
  bool get en => appLanguage == Language.english;
  String tr(String bn, String english) => en ? english : bn;

  @override void initState() { super.initState(); _load(); clock = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() => now = DateTime.now()); }); }
  @override void dispose() { clock?.cancel(); super.dispose(); }

  Future<void> _load() async {
    try {
      final p = await Geolocator.getCurrentPosition();
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${p.latitude}', 'longitude': '${p.longitude}',
        'current': 'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m',
        'hourly': 'temperature_2m,weather_code',
        'daily': 'sunrise,sunset,temperature_2m_max,temperature_2m_min,weather_code',
        'timezone': 'auto', 'forecast_days': '7',
      });
      data = jsonDecode((await http.get(uri)).body);
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  String value(dynamic x, String suffix) => x == null ? '--' : '${(x as num).round()}$suffix';
  String time(dynamic x) => x == null ? '--' : x.toString().substring(11, 16);
  String clockText() => '${now.hour % 12 == 0 ? 12 : now.hour % 12}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} ${now.hour >= 12 ? 'PM' : 'AM'}';
  String todayText() => en
      ? '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}'
      : '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!) ]);
  IconData weatherIcon(int? code) => code == null ? Icons.cloud_outlined : code >= 95 ? Icons.thunderstorm_outlined : code >= 51 ? Icons.grain : code >= 1 ? Icons.cloud_outlined : Icons.wb_sunny_outlined;
  String condition(int? code) => switch (code) { 0 => tr('পরিষ্কার আকাশ', 'Clear sky'), 1 || 2 || 3 => tr('মেঘলা', 'Cloudy'), 45 || 48 => tr('কুয়াশা', 'Fog'), 51 || 53 || 55 => tr('গুঁড়ি গুঁড়ি বৃষ্টি', 'Drizzle'), 61 || 63 || 65 => tr('বৃষ্টি', 'Rain'), 80 || 81 || 82 => tr('বৃষ্টির ঝাপটা', 'Rain showers'), 95 || 96 || 99 => tr('বজ্রঝড়', 'Thunderstorm'), _ => tr('অজানা', 'Unknown') };

  @override Widget build(BuildContext context) {
    final current = data?['current'] as Map<String, dynamic>?;
    final hourly = data?['hourly'] as Map<String, dynamic>?;
    final daily = data?['daily'] as Map<String, dynamic>?;
    final cards = [
      [tr('আর্দ্রতা', 'Humidity'), value(current?['relative_humidity_2m'], '%'), Icons.water_drop_outlined],
      [tr('বাতাস', 'Wind'), value(current?['wind_speed_10m'], ' km/h'), Icons.air],
      [tr('সূর্যোদয়', 'Sunrise'), time((daily?['sunrise'] as List?)?.first), Icons.wb_sunny_outlined],
      [tr('সূর্যাস্ত', 'Sunset'), time((daily?['sunset'] as List?)?.first), Icons.nights_stay_outlined],
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr('আবহাওয়া', 'Weather')), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
        Card(color: emerald, child: ListTile(
          leading: Icon(weatherIcon(current?['weather_code'] as int?), color: gold, size: 46),
          title: Text(value(current?['temperature_2m'], '°C'), style: const TextStyle(color: Colors.white, fontSize: 30)),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(condition(current?['weather_code'] as int?), style: const TextStyle(color: Colors.white)),
            Text('${tr('আজ', 'Today')} • ${todayText()} • ${clockText()}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        )),
        GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 2.35, children: [for (final card in cards) Card(child: ListTile(leading: Icon(card[2] as IconData, color: gold), title: Text(card[0] as String), subtitle: Text(card[1] as String)))]),
        _hourly(hourly),
        _daily(daily),
      ]),
    );
  }

  Widget _hourly(Map<String, dynamic>? h) {
    if (h == null) return const SizedBox();
    final times = h['time'] as List;
    final temperatures = h['temperature_2m'] as List;
    final codes = h['weather_code'] as List;
    final count = times.length > 24 ? 24 : times.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 18),
      Text(tr('প্রতি ঘণ্টার পূর্বাভাস', 'Hourly forecast'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      SizedBox(height: 120, child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: count,
        itemBuilder: (_, i) => SizedBox(width: 82, child: Card(child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(time(times[i])),
            Icon(weatherIcon(codes[i] as int), color: gold),
            Text(value(temperatures[i], '°C')),
          ],
        ))),
      )),
    ]);
  }

  Widget _daily(Map<String, dynamic>? d) {
    if (d == null) return const SizedBox();
    final dates = d['time'] as List, maximum = d['temperature_2m_max'] as List, minimum = d['temperature_2m_min'] as List, codes = d['weather_code'] as List;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 18), Text(tr('৭ দিনের পূর্বাভাস', '7-day forecast'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      for (var i = 0; i < dates.length; i++) Card(child: ListTile(leading: Icon(weatherIcon(codes[i] as int), color: gold), title: Text(dates[i].toString()), subtitle: Text(condition(codes[i] as int)), trailing: Text('${value(maximum[i], '°C')} / ${value(minimum[i], '°C')}'))),
    ]);
  }
}
