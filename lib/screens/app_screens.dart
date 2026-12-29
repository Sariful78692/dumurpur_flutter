// ignore_for_file: deprecated_member_use, dead_code, unnecessary_non_null_assertion

import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_compass/flutter_compass.dart';

import '../main.dart';
import '../quran/quran.dart';
import '../weather/weather_screen.dart';
import '../links/dynamic_links_page.dart';
import '../services/prayer_times_service.dart';

String cleanDisplayName(Object? value) {
  if (value == null) return '';
  return value.toString().replaceAll(':', '').replaceAll(',', '').replaceAll(RegExp(r'\s+'), ' ').trim();
}

final FlutterTts _contentTts = FlutterTts();
Future<void> stopContentSpeech() => _contentTts.stop();
Future<void> speakContent(String text) async {
  final speechText = text
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s।ঃ؛،]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (speechText.isEmpty) return;
  final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(speechText);
  final hasBengali = RegExp(r'[\u0980-\u09FF]').hasMatch(speechText);
  // Prefer the dominant script. A short Arabic name inside Bengali prose
  // should not switch the entire sentence to an Arabic voice.
  if (hasArabic && !hasBengali) {
    try { await _contentTts.setLanguage('ar-SA'); } catch (_) { try { await _contentTts.setLanguage('ar'); } catch (_) {} }
  } else {
    try { await _contentTts.setLanguage('bn-BD'); } catch (_) { try { await _contentTts.setLanguage('bn-IN'); } catch (_) {} }
  }
  try {
    await _contentTts.setVolume(1.0);
    await _contentTts.setSpeechRate(hasArabic && !hasBengali ? 0.35 : 0.45);
    await _contentTts.speak(speechText);
  } catch (_) {
    // Some web/browser TTS engines reject volume or rate settings. Retry
    // with only the text so the voice button still works.
    try { await _contentTts.speak(speechText); } catch (_) {}
  }
}

class SpeechNavigatorObserver extends NavigatorObserver {
  void _stop() { stopContentSpeech(); }
  @override void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) { _stop(); super.didPush(route, previousRoute); }
  @override void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) { _stop(); super.didPop(route, previousRoute); }
  @override void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) { _stop(); super.didRemove(route, previousRoute); }
}

class VoiceButton extends StatefulWidget {
  const VoiceButton({required this.text, super.key});
  final String text;
  @override State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton> {
  bool playing = false;
  @override
  void initState() {
    super.initState();
    _contentTts.setCompletionHandler(() { if (mounted) setState(() => playing = false); });
    _contentTts.setErrorHandler((_) { if (mounted) setState(() => playing = false); });
  }

  Future<void> _toggle() async {
    if (playing) {
      await _contentTts.stop();
      if (mounted) setState(() => playing = false);
      return;
    }
    setState(() => playing = true);
    await speakContent(widget.text);
  }
  @override Widget build(BuildContext context) => IconButton(
    tooltip: playing ? 'বন্ধ করুন' : 'শুনুন',
    icon: Icon(playing ? Icons.stop_circle_outlined : Icons.volume_up_outlined, color: playing ? Colors.redAccent : gold),
    onPressed: _toggle,
  );
}

class AppRoutes {
  static const prayer = '/prayer-times';
  static const bengaliCalendar = '/bengali-calendar';
  static const islamicCalendar = '/islamic-calendar';
  static const bani = '/buzurgoder-bani';
  static const lives = '/buzurgoder-jiboni';
  static const lifeDetails = '/buzurgoder-jiboni/details';
  static const gazal = '/gazal-book';
  static const namaz = '/namaz-shiksha';
  static const notices = '/notices';
  static const notifications = '/notifications';
  static const pdfLibrary = '/pdf-library';
  static const pdfReader = '/pdf-reader';
  static const about = '/about';
  static const contact = '/contact';
  static const donation = '/donation';
  static const settings = '/settings';
  static const admin = '/admin';
  static const links = '/contact-links';
  static const quran = '/quran';
  static const qibla = '/qibla-finder';
  static const arabicAlphabet = '/arabic-alphabet';
  static const weather = '/weather';
}

class QiblaFinderScreen extends StatefulWidget {
  const QiblaFinderScreen({super.key});
  @override State<QiblaFinderScreen> createState() => _QiblaFinderScreenState();
}

class _QiblaFinderScreenState extends State<QiblaFinderScreen> {
  // Fixed Qibla bearing requested for this installation.
  static const _qiblaBearing = 270.0;
  Future<double>? _bearingFuture;

  @override
  void initState() {
    super.initState();
    _bearingFuture = _findBearing();
  }

  Future<double> _findBearing() async {
    return _qiblaBearing;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(appLanguage == Language.english ? 'Qibla Finder' : 'কিবলা ফাইন্ডার'),
      leading: const BackButton(),
    ),
    body: FutureBuilder<double>(
      future: _bearingFuture,
      builder: (context, location) {
        if (location.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: gold));
        if (location.hasError) return Center(child: Text('Location permission is needed to find Qibla.'));
        final target = location.data!;
        return StreamBuilder<CompassEvent>(
          stream: FlutterCompass.events,
          builder: (context, compass) {
            final heading = compass.data?.heading;
            // Qibla is West (270°) for this India installation. Rotate the
            // Keep the compass dial fixed; rotate the needle and Kaaba with heading.
            final angle = heading == null ? 0.0 : (360 - heading) % 360;
            return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 330,
                height: 330,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(330),
                      painter: _CompassPainter(angle: angle),
                    ),
                    IgnorePointer(
                      child: Transform.rotate(
                        angle: angle * math.pi / 180,
                        child: SizedBox.expand(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 22),
                              child: Container(
                                width: 54,
                                height: 54,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  shape: BoxShape.circle,
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x33000000),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child: Transform.rotate(
                                  angle: -math.pi / 2,
                                  child: Image.asset(
                                    'assets/images/kaaba_qibla.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('${target.toStringAsFixed(0)}° West', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text('Turn your phone until the arrow points forward.'),
              const SizedBox(height: 30),
              FilledButton(
                onPressed: () => setState(() => _bearingFuture = _findBearing()),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00A85A), minimumSize: const Size(230, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                child: Text(appLanguage == Language.english ? 'Reinit' : 'পুনরায় চালু করুন'),
              ),
            ]));
          },
        );
      },
    ),
  );
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter({required this.angle});
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 14;
    final paint = Paint()..style = PaintingStyle.stroke..color = const Color(0xFF172A45)..strokeWidth = 2;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle * math.pi / 180);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(center, radius - 18, paint..strokeWidth = 1);
    canvas.drawCircle(center, radius - 62, paint..strokeWidth = 2);
    for (var i = 0; i < 72; i++) {
      final a = i * math.pi * 2 / 72 - math.pi / 2;
      final outer = Offset(center.dx + math.cos(a) * radius, center.dy + math.sin(a) * radius);
      final innerRadius = i % 9 == 0 ? radius - 18 : radius - 9;
      final inner = Offset(center.dx + math.cos(a) * innerRadius, center.dy + math.sin(a) * innerRadius);
      canvas.drawLine(inner, outer, paint..strokeWidth = i % 9 == 0 ? 2 : 1);
    }
    const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    for (var i = 0; i < labels.length; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final position = Offset(center.dx + math.cos(a) * (radius + 4), center.dy + math.sin(a) * (radius + 4));
      final text = TextPainter(text: TextSpan(text: labels[i], style: const TextStyle(color: Color(0xFF172A45), fontSize: 13, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
      text.paint(canvas, position - Offset(text.width / 2, text.height / 2));
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    // The needle points West on the compass and rotates with the dial.
    canvas.rotate(-math.pi / 2);
    final north = Path()..moveTo(0, -radius + 32)..lineTo(-14, 28)..lineTo(0, 18)..lineTo(14, 28)..close();
    final south = Path()..moveTo(0, radius - 32)..lineTo(-14, -28)..lineTo(0, -18)..lineTo(14, -28)..close();
    canvas.drawPath(north, Paint()..color = const Color(0xFF18375A));
    canvas.drawPath(south, Paint()..color = const Color(0xFFB73338));
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CompassPainter oldDelegate) => oldDelegate.angle != angle;
}

class FeatureScreen extends StatelessWidget {
  const FeatureScreen({required this.title, required this.icon, this.description, super.key});
  final String title;
  final IconData icon;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          leading: const BackButton(),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: emerald,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icon, color: gold, size: 52),
            ),
            const SizedBox(height: 24),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            Text(description ?? 'এই অংশের কনটেন্ট Firebase সংযোগের পর এখানে প্রদর্শিত হবে।'),
            const SizedBox(height: 24),
            const EmptyContentState(),
          ],
        ),
      );
  }
}

class EmptyContentState extends StatelessWidget {
  const EmptyContentState({super.key});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Icon(Icons.auto_stories_outlined, color: emerald.withAlpha(150), size: 42),
              const SizedBox(height: 12),
              const Text('কোনো কনটেন্ট এখনো পাওয়া যায়নি'),
            ],
          ),
        ),
      );
}

class ExternalLinksScreen extends StatelessWidget {
  const ExternalLinksScreen({super.key});
  static const links = [
    ('Location', 'দরবার শরীফের অবস্থান দেখুন', Icons.location_on_outlined, 'https://maps.app.goo.gl/m7EBbzA2Rwksh6oA7?g_st=ac'),
    ('YouTube', 'অফিসিয়াল YouTube চ্যানেল', Icons.play_circle_outline, 'https://www.youtube.com/@DUMURPURCHISTIYADARBARSHARIF'),
    ('Facebook', 'অফিসিয়াল Facebook group', Icons.facebook, 'https://www.facebook.com/groups/1304852206304267'),
    ('WhatsApp', 'দরবারের WhatsApp group', Icons.chat, 'https://chat.whatsapp.com/IDy4rB5lj7RCnZDEMQqUDa'),
  ];
  @override
  Widget build(BuildContext context) {
    return Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Contact & Links' : 'যোগাযোগ ও লিংক'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text('দরবারের সঙ্গে যুক্ত থাকুন', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 14),
      for (final link in links) Card(child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: CircleAvatar(backgroundColor: const Color(0x1A075B43), child: Icon(link.$3, color: emerald)),
        title: Text(link.$1, style: const TextStyle(fontWeight: FontWeight.w800, color: deepGreen)),
        subtitle: Text(link.$2), trailing: const Icon(Icons.open_in_new, color: emerald),
        onTap: () => _open(context, link.$4),
      )),
    ]),
    );
  }
  static Future<void> _open(BuildContext context, String value) async {
    final opened = await launchUrl(Uri.parse(value), mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('লিংকটি খোলা যায়নি')));
    }
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => FeatureScreen(
        title: 'সেটিংস',
        icon: Icons.settings_outlined,
        description: 'ভাষা, ফন্ট সাইজ এবং অ্যাপের পছন্দ পরিবর্তন করুন।',
      );
}

class DonationScreen extends StatelessWidget {
  const DonationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = dark ? const Color(0xFFF1F7F4) : deepGreen;
    return Scaffold(
      appBar: AppBar(title: Text(appLanguage == Language.english ? 'Donation' : 'দান'), leading: const BackButton()),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: emerald, borderRadius: BorderRadius.circular(22)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.volunteer_activism, color: gold, size: 42),
              SizedBox(height: 14),
              Text('দরবার শরীফের জন্য দান', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              SizedBox(height: 8),
              Text('আপনার সহযোগিতা দরবার শরীফের সেবা ও দ্বীনি কার্যক্রমে সহায়তা করে।', style: TextStyle(color: Colors.white70, height: 1.5)),
            ]),
          ),
          const SizedBox(height: 18),
          if (const bool.fromEnvironment('SHOW_DONATION_RULES', defaultValue: false)) Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('দান করার নিয়ম', style: TextStyle(color: titleColor, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text('দান সংক্রান্ত সঠিক মাধ্যম ও তথ্যের জন্য দরবার শরীফের সঙ্গে যোগাযোগ করুন।', style: TextStyle(color: dark ? Colors.white70 : null, height: 1.5)),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: () => Navigator.pushNamed(context, AppRoutes.contact), icon: const Icon(Icons.contact_phone_outlined), label: const Text('যোগাযোগ করুন')),
          ]))),
          const SizedBox(height: 16),
          Card(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFF5F259F), width: 2)), child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
            const Text('Donate via', style: TextStyle(color: Color(0xFF4B1D7A), fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [CircleAvatar(backgroundColor: Color(0xFF5F259F), child: Icon(Icons.currency_rupee, color: Colors.white)), SizedBox(width: 10), Text('PhonePe', style: TextStyle(color: Color(0xFF5F259F), fontSize: 29, fontWeight: FontWeight.w900))]),
            Image.asset('assets/images/donation_qr.png', width: 190, height: 190, fit: BoxFit.contain),
            const Text('PhonePe Number', style: TextStyle(color: Color(0xFF5F259F), fontWeight: FontWeight.w700)),
            GestureDetector(onTap: () => launchUrl(Uri(scheme: 'tel', path: '6296429997')), child: const Text('6296429997', style: TextStyle(color: Color(0xFF2E0F4F), fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.5))),
            const Text('SEKH BASIR HOSSAIN SARKAR', style: TextStyle(color: deepGreen, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Use this number in your PhonePe app to make a donation.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 12)),
          ]))),
        ],
      ),
    );
  }
}

class ThemeSettingsScreen extends StatelessWidget {
  const ThemeSettingsScreen({required this.themeMode, required this.onThemeModeChanged, required this.language, required this.onLanguageChanged, super.key});
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Language language;
  final ValueChanged<Language> onLanguageChanged;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Settings' : 'সেটিংস'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(appLanguage == Language.english ? 'App Preferences' : 'অ্যাপের পছন্দ', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      Card(child: Column(children: [
        RadioListTile<ThemeMode>(value: ThemeMode.system, groupValue: themeMode, onChanged: (value) => onThemeModeChanged(value!), secondary: const Icon(Icons.brightness_auto_outlined, color: emerald), title: Text(appLanguage == Language.english ? 'System Settings' : 'সিস্টেম সেটিংস'), subtitle: Text(appLanguage == Language.english ? 'Follow device theme' : 'ডিভাইসের থিম অনুসরণ করবে')),
        RadioListTile<ThemeMode>(value: ThemeMode.light, groupValue: themeMode, onChanged: (value) => onThemeModeChanged(value!), secondary: const Icon(Icons.light_mode_outlined, color: gold), title: Text(appLanguage == Language.english ? 'Light Mode' : 'লাইট মোড')),
        RadioListTile<ThemeMode>(value: ThemeMode.dark, groupValue: themeMode, onChanged: (value) => onThemeModeChanged(value!), secondary: const Icon(Icons.dark_mode_outlined, color: emerald), title: Text(appLanguage == Language.english ? 'Dark Mode' : 'ডার্ক মোড')),
      ])),
      const SizedBox(height: 24),
      Text('ভাষা / Language', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      Card(child: Column(children: [
        RadioListTile<Language>(
          value: Language.bengali, groupValue: language, onChanged: (value) => onLanguageChanged(value!),
          secondary: const Icon(Icons.translate, color: emerald), title: const Text('বাংলা'),
        ),
        RadioListTile<Language>(
          value: Language.english, groupValue: language, onChanged: (value) => onLanguageChanged(value!),
          secondary: const Icon(Icons.language, color: gold), title: const Text('English'),
        ),
      ])),
      const SizedBox(height: 24),
      Card(child: ListTile(leading: const Icon(Icons.mosque, color: gold), title: Text(appLanguage == Language.english ? 'Dumurpur Chistiya Nizamiya Darbar Sharif' : 'ডুমুরপুর চিশতীয়া নিজামিয়া দরবার শরীফ'))),
      const SizedBox(height: 24),
      Text('App Developer', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: deepGreen)),
      const SizedBox(height: 10),
      Card(child: InkWell(
        onTap: () => launchUrl(Uri(scheme: 'tel', path: '8967985786')),
        borderRadius: BorderRadius.circular(20),
        child: const Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Row(children: [
        Icon(Icons.person_outline, color: gold, size: 20), SizedBox(width: 8),
        Expanded(child: Text('Sariful Basiri Chisti', style: TextStyle(fontWeight: FontWeight.w800))),
        SizedBox(width: 12), Icon(Icons.phone_outlined, color: gold, size: 20), SizedBox(width: 6),
        Text('8967985786', style: TextStyle(fontWeight: FontWeight.w800)),
      ])),
      )),
    ]),
  );
}

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});
  @override State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen>
    with WidgetsBindingObserver {
  // Explicit selected location. GPS replaces this only after permission is granted.
  static const prayers = [
    ('ফজর', 'Fajr'), ('যোহর', 'Dhuhr'), ('আসর', 'Asr'),
    ('মাগরিব', 'Maghrib'), ('এশা', 'Isha'),
  ];
  static const _englishPrayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const fallback = <String, String>{};
  Map<String, String> timings = fallback;
  bool loading = true;
  String? error;
  Timer? _refreshTimer;
  Timer? _clockTimer;
  // Kulpi fallback coordinates (used only when GPS is unavailable).
  double _latitude = PrayerTimesService.fallbackLatitude;
  double _longitude = PrayerTimesService.fallbackLongitude;
  String _locationName = PrayerTimesService.fallbackLocationName;
  int _school = 1;
  final _locationSearch = TextEditingController();
  List<PrayerLocation> _locationResults = const [];
  bool _searchingLocation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTimings();
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) => _loadTimings());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _clockTimer?.cancel();
    _locationSearch.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadTimings();
  }

  Future<void> _loadTimings() async {
    if (mounted) setState(() => loading = true);
    try {
      final saved = await PrayerTimesService.instance.loadLocation();
      _latitude = saved.latitude;
      _longitude = saved.longitude;
      _locationName = saved.name == PrayerTimesService.fallbackLocationName ? '' : saved.name;
    } catch (_) {
      // Keep Kulpi as the safe fallback when location is unavailable.
    }
    debugPrint('Prayer timings coordinates: $_latitude, $_longitude ($_locationName), school=$_school');
    try {
      final serviceTimes = await PrayerTimesService.instance.getTimes(latitude: _latitude, longitude: _longitude, school: _school);
      if (mounted) setState(() { timings = serviceTimes; error = null; loading = false; });
      return;
    } catch (_) {
      if (mounted) setState(() { timings = <String, String>{}; error = 'Prayer times could not be loaded'; loading = false; });
      return;
    }
    final date = DateTime.now();
    final dateText = '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
    try {
      final uri = Uri.https('api.aladhan.com', '/v1/timings/$dateText', {
        'latitude': '$_latitude',
        'longitude': '$_longitude',
        'method': '1',
        'school': '$_school',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) throw Exception('Prayer API returned ${response.statusCode}');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final apiTimings = Map<String, dynamic>.from(json['data']['timings'] as Map);
      final parsed = <String, String>{};
      for (final key in [...prayers.map((p) => p.$2), 'Sunrise', 'Sunset']) {
        parsed[key] = _formatApiTime(apiTimings[key]?.toString());
      }
      // Use Open-Meteo's astronomical sunrise/sunset for the exact selected
      // location, while leaving the prayer calculation method unchanged.
      final solarResponse = await http.get(Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '$_latitude', 'longitude': '$_longitude',
        'daily': 'sunrise,sunset', 'timezone': 'auto', 'forecast_days': '1',
      })).timeout(const Duration(seconds: 10));
      if (solarResponse.statusCode == 200) {
        final solar = jsonDecode(solarResponse.body) as Map<String, dynamic>;
        final daily = solar['daily'] as Map<String, dynamic>;
        parsed['Sunrise'] = _formatApiTime((daily['sunrise'] as List).first.toString());
        parsed['Sunset'] = _formatApiTime((daily['sunset'] as List).first.toString());
      }
      if (mounted) {
        setState(() {
          timings = {...fallback, ...parsed};
          error = null;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { error = 'অনলাইন সময় পাওয়া যায়নি'; loading = false; });
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Location is disabled');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
        throw Exception('Location permission denied');
      }
      final position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
      await _chooseLocation(PrayerLocation('GPS: ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}', position.latitude, position.longitude));
    } catch (e) {
      if (mounted) setState(() => error = 'Current location পাওয়া যায়নি');
    }
  }

  Future<void> _chooseLocation(PrayerLocation location) async {
    await PrayerTimesService.instance.saveLocation(location);
    if (!mounted) return;
    setState(() {
      _locationName = location.name == PrayerTimesService.fallbackLocationName ? '' : location.name;
      _latitude = location.latitude;
      _longitude = location.longitude;
      _locationResults = const [];
      _locationSearch.clear();
    });
    await _loadTimings();
  }

  Future<void> _searchPlace() async {
    if (mounted) setState(() => _searchingLocation = true);
    try {
      final results = await PrayerTimesService.instance.searchLocations(_locationSearch.text);
      if (mounted) setState(() => _locationResults = results);
    } catch (_) {
      if (mounted) setState(() => error = 'স্থান খোঁজা যায়নি');
    } finally {
      if (mounted) setState(() => _searchingLocation = false);
    }
  }

  Widget _locationPicker(bool dark) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (_locationName.isNotEmpty)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF123D31) : const Color(0xFFFFFCF5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gold.withAlpha(150)),
          boxShadow: [BoxShadow(color: dark ? Colors.black54 : const Color(0x240D3B2E), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(children: [
          const Icon(Icons.location_on_rounded, color: gold, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(_locationName, style: TextStyle(color: dark ? Colors.white : deepGreen, fontWeight: FontWeight.w700))),
        ]),
      ),
    const SizedBox(height: 6),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: _useCurrentLocation, icon: const Icon(Icons.my_location_rounded, color: gold), label: const Text('Use my current location'))),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(color: dark ? const Color(0xFF123D31) : const Color(0xFFFFFCF5), borderRadius: BorderRadius.circular(14), border: Border.all(color: gold.withAlpha(150)), boxShadow: [BoxShadow(color: dark ? Colors.black45 : const Color(0x220D3B2E), blurRadius: 8, offset: const Offset(0, 3))]),
        child: const Icon(Icons.gps_fixed_rounded, color: gold, size: 22),
      ),
    ]),
    Row(children: [Expanded(child: TextField(controller: _locationSearch, decoration: const InputDecoration(hintText: 'Search place name'))), IconButton(onPressed: _searchingLocation ? null : _searchPlace, icon: const Icon(Icons.search, color: gold))]),
    if (_locationResults.isNotEmpty)
      Column(
        children: [
          for (var i = 0; i < _locationResults.length; i++)
            ListTile(
              dense: true,
              title: Text(_locationResults[i].name),
              onTap: () => _chooseLocation(_locationResults[i]),
            ),
        ],
      ),
  ]);

  String _formatApiTime(String? value) {
    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(value ?? '');
    if (match == null) return '--:--';
    final hour24 = int.parse(match.group(1)!);
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '${hour12.toString().padLeft(2, '0')}:${match.group(2)} ${hour24 >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Prayer Times' : 'নামাজের সময়'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: emerald, borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Date  ${_date()}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)), Text('Time  ${_time()}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)), VoiceButton(text: 'আজকের নামাজের সময়। ফজর ${prayers[0].$2}, যোহর ${prayers[1].$2}, আসর ${prayers[2].$2}, মাগরিব ${prayers[3].$2}, এশা ${prayers[4].$2}')])),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700))),
      const SizedBox(height: 22), Text(appLanguage == Language.english ? 'Sunrise & Sunset' : 'সূর্যোদয় ও সূর্যাস্তের সময়', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const SizedBox(height: 8), Row(children: [
        Expanded(child: _SunCard(title: appLanguage == Language.english ? 'Sunrise' : 'সূর্যোদয়', time: timings['Sunrise'] ?? '--:--', icon: Icons.wb_sunny_outlined)),
        const SizedBox(width: 8),
        Expanded(child: _SunCard(title: appLanguage == Language.english ? 'Sunset' : 'সূর্যাস্ত', time: timings['Sunset'] ?? '--:--', icon: Icons.nights_stay_outlined)),
      ]),
      _locationPicker(dark),
      const SizedBox(height: 8),
      _madhhabSelector(),
      const SizedBox(height: 12), _nextPrayerCard(),
      const SizedBox(height: 22), Text(appLanguage == Language.english ? "Today's Prayer Times" : 'আজকের নামাজের সময়', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      for (final prayer in prayers)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: dark ? const Color(0xFF8DE0C2) : const Color(0x1AD4AF37)),
          ),
          child: Container(
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: gold, width: 3)),
            ),
            child: ListTile(
              leading: Icon(
                prayer.$1 == 'à¦®à¦¾à¦—à¦°à¦¿à¦¬' || prayer.$1 == 'à¦à¦¶à¦¾'
                    ? Icons.nights_stay_outlined
                    : Icons.wb_sunny_outlined,
                color: emerald,
              ),
              title: Text(
                appLanguage == Language.english
                    ? _englishPrayerNames[prayers.indexOf(prayer)]
                    : prayer.$1,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFFF1F7F4)
                      : deepGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
              trailing: Text(
                timings[prayer.$2] ?? '--:--',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
    ]),
    );
  }
  /* Widget _nextPrayerCard() {
    final now = DateTime.now(); String key = 'Fajr'; DateTime? nextAt;
    for (final prayer in prayers) {
      final m = RegExp(r'^(\d{2}):(\d{2})\s(AM|PM)').firstMatch(timings[prayer.$2] ?? '');
      if (m == null) continue;
      var hour = int.parse(m.group(1)!); if (m.group(3) == 'PM' && hour != 12) hour += 12; if (m.group(3) == 'AM' && hour == 12) hour = 0;
      final candidate = DateTime(now.year, now.month, now.day, hour, int.parse(m.group(2)!));
      if (candidate.isAfter(now) && (nextAt == null || candidate.isBefore(nextAt!))) { key = prayer.$2; nextAt = candidate; }
    }
    final i = prayers.indexWhere((p) => p.$2 == key); final name = appLanguage == Language.english ? _englishPrayerNames[i] : prayers[i].$1;
    final gap = nextAt == null ? '' : ' • ${nextAt!.difference(now).inHours.toString().padLeft(2, '0')} ঘণ্টা ${nextAt!.difference(now).inMinutes.remainder(60).toString().padLeft(2, '0')} মিনিট বাকি';
    return Card(margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 16, 14), child: Row(children: [Container(width: 46, height: 46, decoration: const BoxDecoration(color: Color(0xFFFFF8E5), shape: BoxShape.circle), child: const Icon(Icons.schedule, color: gold, size: 28)), const SizedBox(width: 16), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(appLanguage == Language.english ? 'Next prayer: $key' : 'পরবর্তী নামাজ: $name', style: const TextStyle(color: emerald, fontWeight: FontWeight.w800, fontSize: 15)), const SizedBox(height: 5), Text('${timings[key] ?? '--:--'}$gap', style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600, fontSize: 12))])]));
  } */
  Widget _madhhabSelector() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: dark ? const Color(0xFF103D30) : const Color(0xFFFFFCF5), borderRadius: BorderRadius.circular(14), border: Border.all(color: gold.withAlpha(150))),
      child: Row(children: [Expanded(child: _madhhabButton('Hanafi', 'হানাফি', 1, dark)), Expanded(child: _madhhabButton('Shafi', 'শাফেয়ী', 0, dark))]),
    );
  }

  Widget _madhhabButton(String en, String bn, int value, bool dark) {
    final selected = _school == value;
    return GestureDetector(
      onTap: selected ? null : () {
        setState(() {
          _school = value;
          timings = <String, String>{};
          loading = true;
          error = null;
        });
        _loadTimings();
      },
      child: AnimatedContainer(duration: const Duration(milliseconds: 220), padding: const EdgeInsets.symmetric(vertical: 11), decoration: BoxDecoration(color: selected ? gold.withAlpha(dark ? 55 : 45) : Colors.transparent, borderRadius: BorderRadius.circular(10), border: selected ? Border.all(color: gold) : null), child: Text(appLanguage == Language.english ? en : bn, textAlign: TextAlign.center, style: TextStyle(color: selected ? (dark ? Colors.white : deepGreen) : (dark ? Colors.white60 : Colors.black54), fontWeight: selected ? FontWeight.w800 : FontWeight.w600))),
    );
  }

  Widget _nextPrayerCard() {
    final now = DateTime.now();
    DateTime? target;
    String nextKey = 'Fajr';
    for (final prayer in prayers) {
      final match = RegExp(r'^(\d{1,2}):(\d{2})\s(AM|PM)$').firstMatch(timings[prayer.$2] ?? '');
      if (match == null) continue;
      var hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final pm = match.group(3) == 'PM';
      if (pm && hour != 12) hour += 12;
      if (!pm && hour == 12) hour = 0;
      var candidate = DateTime(now.year, now.month, now.day, hour, minute);
      if (!candidate.isAfter(now)) candidate = candidate.add(const Duration(days: 1));
      if (target == null || candidate.isBefore(target!)) {
        target = candidate;
        nextKey = prayer.$2;
      }
    }
    target ??= DateTime(now.year, now.month, now.day + 1, 5);
    final remaining = target.difference(now);
    final nextIndex = prayers.indexWhere((prayer) => prayer.$2 == nextKey);
    final nextName = appLanguage == Language.english ? _englishPrayerNames[nextIndex] : prayers[nextIndex].$1;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.schedule, color: gold),
            const SizedBox(width: 12),
            Text(
              '${appLanguage == Language.english ? 'Next prayer' : 'পরবর্তী নামাজ'}: $nextName  ${timings[nextKey] ?? '--:--'}\n${remaining.inHours} ${appLanguage == Language.english ? 'hours' : 'ঘণ্টা'} ${remaining.inMinutes.remainder(60)} ${appLanguage == Language.english ? 'minutes remaining' : 'মিনিট বাকি'}',
              style: TextStyle(color: dark ? Colors.white : emerald, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
  /* Widget _oldNextPrayerCard() {
    final now = DateTime.now();
    final fajr = DateTime(now.year, now.month, now.day + 1, 4, 55);
    final left = fajr.difference(now);
    final hours = left.inHours;
    final minutes = left.inMinutes.remainder(60);
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: const [Icon(Icons.schedule, color: gold), SizedBox(width: 12), Text('পরবর্তী নামাজ: ফজর\n04:55 AM', style: TextStyle(color: emerald, fontWeight: FontWeight.w800)),])),
      );
  } */
  String _date() { final d = DateTime.now(); return '${d.day}/${d.month}/${d.year}'; }
  String _time() { final d = DateTime.now(); final suffix = d.hour >= 12 ? 'PM' : 'AM'; final hour = d.hour % 12 == 0 ? 12 : d.hour % 12; return '${hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')} $suffix'; }
}

class _SunCard extends StatelessWidget {
  const _SunCard({required this.title, required this.time, required this.icon});
  final String title, time;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
    elevation: 1,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: dark ? const Color(0xFF8DE0C2) : gold, width: 1)),
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8), child: Column(children: [
      Icon(icon, color: gold, size: 21), const SizedBox(height: 4),
      Text(title, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontWeight: FontWeight.w700)),
      const SizedBox(height: 3), Text(time, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.grey, fontSize: 12)),
    ])),
    );
  }
}

class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});
  @override State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  bool expanded = false;
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Notices' : 'নোটিশ'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const TextField(decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'নোটিশ খুঁজুন')),
      const SizedBox(height: 18),
      Card(child: InkWell(onTap: () => setState(() => expanded = !expanded), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(appLanguage == Language.english ? 'Welcome to our official Darbar app' : 'আমাদের অফিসিয়াল দরবার অ্যাপে স্বাগতম', style: const TextStyle(color: deepGreen, fontSize: 17, fontWeight: FontWeight.w800))), Icon(expanded ? Icons.remove : Icons.add, color: emerald)]),
        if (expanded) Padding(padding: const EdgeInsets.only(top: 12), child: Text(appLanguage == Language.english ? 'The latest notices and important information from Darbar Sharif will be published here.' : 'দরবার শরীফের সর্বশেষ বিজ্ঞপ্তি ও গুরুত্বপূর্ণ তথ্য এখানে প্রকাশ করা হবে।')),
      ])))),
    ]),
  );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> notifications = [];
  bool loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('notifications').limit(50).get();
      notifications = snap.docs.map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()}).toList();
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }
  Future<void> _delete(String id) async {
    await FirebaseFirestore.instance.collection('notifications').doc(id).delete();
    if (mounted) setState(() => notifications.removeWhere((item) => item['id'] == id));
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications'), leading: const BackButton()),
    body: loading ? const Center(child: CircularProgressIndicator(color: gold)) : notifications.isEmpty
      ? const Center(child: Text('কোনো notification নেই'))
      : ListView.builder(padding: const EdgeInsets.all(16), itemCount: notifications.length, itemBuilder: (_, index) {
        final item = notifications[index];
        final title = (item['title'] ?? item['name'] ?? 'নতুন notification').toString();
        final body = (item['body'] ?? item['message'] ?? item['description'] ?? '').toString();
        return Dismissible(key: ValueKey(item['id']), direction: DismissDirection.endToStart, onDismissed: (_) => _delete(item['id'].toString()), background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 20), color: Colors.red, child: const Icon(Icons.delete, color: Colors.white)), child: Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(leading: const Icon(Icons.notifications, color: gold), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: body.isEmpty ? null : Text(body), trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(item['id'].toString())))));
      }),
  );
}

class BaniScreen extends StatefulWidget {
  const BaniScreen({super.key});
  @override State<BaniScreen> createState() => _BaniScreenState();
}
class _BaniScreenState extends State<BaniScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String query = '';
  double fontSize = 16;
  String? expandedAuthor;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('quotes_cache');
      if (cached != null) items = (jsonDecode(cached) as List).map((e) => Map<String, dynamic>.from(e)).toList();
      final snap = await FirebaseFirestore.instance.collection('quotes').get();
      final fresh = snap.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).toList();
      fresh.sort((a, b) => (int.tryParse(a['order'].toString()) ?? 999).compareTo(int.tryParse(b['order'].toString()) ?? 999));
      if (mounted) setState(() => items = fresh);
      await prefs.setString('quotes_cache', jsonEncode(fresh));
    } catch (_) {} finally { if (mounted) setState(() => loading = false); }
  }
  @override Widget build(BuildContext context) {
    final visible = items.where((item) => query.isEmpty || (item.values.join(' ').toLowerCase().contains(query))).toList();
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in visible) {
      final author = cleanDisplayName(item['authorName']).isNotEmpty ? cleanDisplayName(item['authorName']) : 'অজানা লেখক';
      grouped.putIfAbsent(author, () => []).add(item);
    }
    return Scaffold(appBar: AppBar(title: Text(appLanguage == Language.english ? 'Words of the Pious' : 'বুজুর্গদের বাণী'), leading: const BackButton()),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(onChanged: (value) => setState(() => query = value.toLowerCase()), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'বাণী খুঁজুন')),
        const SizedBox(height: 16),
        if (loading) const Center(child: CircularProgressIndicator(color: gold)),
        if (!loading && visible.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('কোনো বাণী পাওয়া যায়নি'))),
        for (final group in grouped.entries) _AuthorGroup(
          author: group.key,
          items: group.value,
          fontSize: fontSize,
          expanded: expandedAuthor == group.key,
          onToggle: () => setState(() => expandedAuthor = expandedAuthor == group.key ? null : group.key),
        ),
        for (final item in const <Map<String, dynamic>>[]) Card(margin: const EdgeInsets.only(bottom: 14), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item['title']?.toString() ?? 'বাণী', style: const TextStyle(color: deepGreen, fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 10), Text(item['bani']?.toString() ?? item['description']?.toString() ?? '', style: TextStyle(fontSize: fontSize, height: 1.6)),
          if (item['authorName'] != null) ...[const SizedBox(height: 10), Text(item['authorName'].toString(), style: const TextStyle(color: emerald, fontWeight: FontWeight.w700))],
        ]))),
      ])),
      floatingActionButton: Row(mainAxisSize: MainAxisSize.min, children: [
        FloatingActionButton.small(heroTag: 'bani-minus', onPressed: () => setState(() => fontSize = fontSize <= 12 ? 12 : fontSize - 1), child: const Icon(Icons.remove)),
        const SizedBox(width: 8),
        FloatingActionButton.small(heroTag: 'bani-plus', onPressed: () => setState(() => fontSize = fontSize >= 24 ? 24 : fontSize + 1), child: const Icon(Icons.add)),
      ]));
  }
}

class _AuthorGroup extends StatelessWidget {
  const _AuthorGroup({required this.author, required this.items, required this.fontSize, required this.expanded, required this.onToggle});
  final String author;
  final List<Map<String, dynamic>> items;
  final double fontSize;
  final bool expanded;
  final VoidCallback onToggle;
  @override Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onToggle,
      child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (items.isNotEmpty && _hasImage(items.first)) ...[
            _baniImage(items.first, width: 58, height: 58),
            const SizedBox(width: 10),
          ] else ...[
            const Icon(Icons.person_outline, color: gold),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(cleanDisplayName(author), style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontWeight: FontWeight.w800, fontSize: 17))),
          VoiceButton(text: '$author ${items.map((item) => item['title'] ?? item['bani'] ?? item['description'] ?? '').join('. ')}'),
          Icon(expanded ? Icons.expand_less : Icons.expand_more, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8DE0C2) : emerald),
        ]),
        if (expanded) ...items.map((item) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item['title']?.toString() ?? 'বাণী', style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFFD54F) : emerald, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            VoiceButton(text: '${item['title'] ?? ''}. ${item['bani'] ?? item['description'] ?? ''}'),
            const SizedBox(height: 6),
            Text(item['bani']?.toString() ?? item['description']?.toString() ?? '', textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.6)),
          ]),
        )),
      ])),
    ),
  );
  Widget _baniImage(Map<String, dynamic> item, {double width = double.infinity, double height = 180}) {
    final value = item['image'] ?? item['imageUrl'] ?? item['photoUrl'] ?? item['photo'];
    final image = value?.toString().trim() ?? '';
    if (image.isEmpty) return const SizedBox.shrink();
    final ImageProvider provider = image.startsWith('http') ? NetworkImage(image) : AssetImage(image);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image(image: provider, width: width, height: height, fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink()),
    );
  }

  bool _hasImage(Map<String, dynamic> item) {
    final value = item['image'] ?? item['imageUrl'] ?? item['photoUrl'] ?? item['photo'];
    return value?.toString().trim().isNotEmpty == true;
  }
}

class FirestoreContentScreen extends StatefulWidget {
  const FirestoreContentScreen({required this.collectionName, required this.title, required this.icon, super.key});
  final String collectionName;
  final String title;
  final IconData icon;
  @override State<FirestoreContentScreen> createState() => _FirestoreContentScreenState();
}

class _FirestoreContentScreenState extends State<FirestoreContentScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;
  String query = '';
  double fontSize = 15;
  String? selectedJiboniName;
  Map<String, dynamic>? selectedJiboniItem;
  String? selectedNamazTitle;
  String? selectedNamazDisplayTitle;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'cache_${widget.collectionName}';
      final cached = prefs.getString(key);
      if (cached != null && mounted) setState(() => items = _decode(cached));
      final noticeQuery = FirebaseFirestore.instance.collection(widget.collectionName);
      final snap = await noticeQuery.get();
      final fresh = snap.docs.map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()}).toList();
      fresh.sort(_compareContent);
      if (mounted) setState(() => items = fresh);
      await prefs.setString(key, jsonEncode(fresh));
    } catch (exception) {
      if (mounted && items.isEmpty) setState(() => error = exception.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> _decode(String value) => (jsonDecode(value) as List).map((item) => Map<String, dynamic>.from(item)).toList();

  int _compareContent(Map<String, dynamic> a, Map<String, dynamic> b) {
    if (widget.collectionName == 'jiboni') {
      final aText = a.values.join(' ').toLowerCase();
      final bText = b.values.join(' ').toLowerCase();
      final aFirst = aText.contains('moinuddin') || aText.contains('moin ud din') || aText.contains('chishti') || aText.contains('chisti') || aText.contains('খাজা');
      final bFirst = bText.contains('moinuddin') || bText.contains('moin ud din') || bText.contains('chishti') || bText.contains('chisti') || bText.contains('খাজা');
      if (aFirst != bFirst) return aFirst ? -1 : 1;
    }
    if (widget.collectionName == 'notices') {
      return compareNoticesNewestFirst(a, b);
    }
    return (int.tryParse(a['order'].toString()) ?? 999).compareTo(int.tryParse(b['order'].toString()) ?? 999);
  }

  String _content(Map<String, dynamic> item) {
    final fields = widget.collectionName == 'gazals'
        ? ['lyrics', 'description', 'content']
        : widget.collectionName == 'contacts'
            ? ['value', 'phone', 'address', 'description']
            : widget.collectionName == 'about'
                ? ['description', 'content', 'about', 'text', 'bio']
                : ['description', 'content', 'bani', 'bio'];
    for (final field in fields) {
      if (item[field] != null && item[field].toString().trim().isNotEmpty) return item[field].toString();
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = items.where((item) => query.isEmpty || item.values.join(' ').toLowerCase().contains(query)).toList();
    final visible = filtered;
    return PopScope(
      canPop: (widget.collectionName != 'jiboni' && widget.collectionName != 'namaz_shiksha' && widget.collectionName != 'namazShiksha') ||
          (selectedJiboniName == null && selectedJiboniItem == null && selectedNamazTitle == null),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (widget.collectionName == 'namaz_shiksha' || widget.collectionName == 'namazShiksha') {
          if (selectedNamazTitle != null) setState(() { selectedNamazTitle = null; selectedNamazDisplayTitle = null; });
          return;
        }
        if (widget.collectionName != 'jiboni') return;
        if (selectedJiboniItem != null) {
          setState(() => selectedJiboniItem = null);
        } else if (selectedJiboniName != null) {
          setState(() => selectedJiboniName = null);
        }
      },
      child: Scaffold(
      appBar: AppBar(title: Text(widget.title), leading: const BackButton()),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.collectionName != 'jiboni' || (selectedJiboniName == null && selectedJiboniItem == null)) ...[
              TextField(onChanged: (value) => setState(() => query = value.toLowerCase()), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'খুঁজুন')),
              const SizedBox(height: 16),
            ],
            if (loading) const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator(color: gold))),
            if (!loading && visible.isEmpty) _state(error == null ? 'কোনো তথ্য পাওয়া যায়নি' : 'তথ্য লোড করা যায়নি'),
             if (widget.collectionName == 'jiboni') _jiboniView(context, visible),
             if (widget.collectionName == 'namaz_shiksha' || widget.collectionName == 'namazShiksha') _namazView(context, visible),
             if (widget.collectionName != 'jiboni' && widget.collectionName != 'namaz_shiksha' && widget.collectionName != 'namazShiksha') for (final item in visible) _contentCard(context, item),
          ],
        ),
      ),
      floatingActionButton: widget.collectionName == 'contacts' ? null : Row(mainAxisSize: MainAxisSize.min, children: [
        FloatingActionButton.small(heroTag: 'content-minus', onPressed: () => setState(() => fontSize = fontSize <= 12 ? 12 : fontSize - 1), child: const Icon(Icons.remove)),
        const SizedBox(width: 8),
        FloatingActionButton.small(heroTag: 'content-plus', onPressed: () => setState(() => fontSize = fontSize >= 24 ? 24 : fontSize + 1), child: const Icon(Icons.add)),
      ]),
      ),
    );
  }

  Widget _contentCard(BuildContext context, Map<String, dynamic> item) {
    if (widget.collectionName == 'jiboni') return _jiboniCard(context, item);
    if (widget.collectionName == 'notices') {
      return _ExpandableNoticeCard(item: item, fontSize: fontSize, onTap: () => _openDetail(context, item));
    }
    final title = cleanDisplayName(item['title'] ?? item['name'] ?? item['label'] ?? 'তথ্য');
    final author = cleanDisplayName(item['authorName'] ?? item['author'] ?? item['writer'] ?? '');
    final displayTitle = widget.collectionName == 'jiboni' && author.isNotEmpty ? author : title;
    final content = _content(item);
    final showContent = widget.collectionName != 'jiboni';
    final isContact = widget.collectionName == 'contacts';
    final phone = (item['phone'] ?? item['mobile'] ?? item['number'] ?? item['value'] ?? '').toString().trim();
    final link = item['url'] ?? item['link'];
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
          onTap: isContact && phone.isNotEmpty
            ? () => launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')))
            : (!isContact ? () => _openDetail(context, item) : null),
        child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [_contentImage(item), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(displayTitle, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontWeight: FontWeight.w800, fontSize: 17)), if (isContact && phone.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(phone, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.grey, fontSize: 13))), if (!isContact && widget.collectionName != 'jiboni' && author.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(author, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.grey, fontSize: 13)))])), if (widget.collectionName == 'jiboni' || widget.collectionName == 'namaz_shiksha' || widget.collectionName == 'namazShiksha' || widget.collectionName == 'about') VoiceButton(text: '$displayTitle. $content')]),
          if (showContent && !isContact && content.isNotEmpty) ...[const SizedBox(height: 10), Text(content, textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.55))],
          if (link != null && link.toString().startsWith('http')) TextButton.icon(onPressed: () => launchUrl(Uri.parse(link.toString()), mode: LaunchMode.externalApplication), icon: const Icon(Icons.open_in_new), label: const Text('Open link')),
        ]),
        ),
      ),
    );
  }

  Widget _jiboniCard(BuildContext context, Map<String, dynamic> item) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = cleanDisplayName(item['authorName'] ?? item['author'] ?? item['writer'] ?? item['name'] ?? 'নাম নেই');
    final title = cleanDisplayName(item['title'] ?? item['label'] ?? 'শিরোনাম নেই');
    final nameCard = selectedJiboniName == null;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: dark ? const Color(0xFF8DE0C2) : const Color(0xFF9AD9B8), width: 1.2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => nameCard
            ? setState(() => selectedJiboniName = name)
            : setState(() => selectedJiboniItem = item),
        child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
          _contentImage(item), const SizedBox(width: 12),
          Expanded(child: Text(nameCard ? name : title, style: TextStyle(
             color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen,
            fontWeight: FontWeight.w800, fontSize: 17))),
          const Icon(Icons.chevron_right, color: gold),
        ])),
      ),
    );
  }

  Widget _jiboniView(BuildContext context, List<Map<String, dynamic>> filtered) {
    if (selectedJiboniItem != null) {
      final item = selectedJiboniItem!;
      final title = cleanDisplayName(item['title'] ?? item['label'] ?? 'জীবনী');
      final content = _content(item);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8DE0C2) : const Color(0xFF9AD9B8), width: 1.2)), child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(title, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen, fontSize: 20, fontWeight: FontWeight.w800))),
            VoiceButton(text: '$title. $content'),
          ]),
          const Divider(height: 28),
          Text(content, textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.65)),
        ]))),
      ]);
    }
    if (selectedJiboniName != null) {
      final entries = filtered.where((item) => cleanDisplayName(item['authorName'] ?? item['author'] ?? item['writer'] ?? item['name']) == selectedJiboniName).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(selectedJiboniName!, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10), for (final item in entries) _jiboniCard(context, item),
      ]);
    }
    final names = <String>{};
    final unique = <Map<String, dynamic>>[];
    for (final item in filtered) {
      final name = cleanDisplayName(item['authorName'] ?? item['author'] ?? item['writer'] ?? item['name'] ?? 'নাম নেই');
      if (names.add(name)) unique.add(item);
    }
    return Column(children: [for (final item in unique) _jiboniCard(context, item)]);
  }

  Widget _namazView(BuildContext context, List<Map<String, dynamic>> items) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (selectedNamazTitle != null) {
      final entries = items.where((item) => cleanDisplayName(item['title'] ?? item['name'] ?? item['label'] ?? 'নামাজ শিক্ষা') == selectedNamazTitle).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextButton.icon(onPressed: () => setState(() { selectedNamazTitle = null; selectedNamazDisplayTitle = null; }), icon: const Icon(Icons.arrow_back), label: Text(appLanguage == Language.english ? 'All headings' : 'সব শিরোনাম')),
        Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: dark ? const Color(0xFF8DE0C2) : const Color(0xFF9AD9B8), width: 1.2)), child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(selectedNamazDisplayTitle ?? selectedNamazTitle!, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen, fontSize: 20, fontWeight: FontWeight.w800))),
            VoiceButton(text: '${selectedNamazDisplayTitle ?? selectedNamazTitle}. ${entries.map(_content).where((content) => content.isNotEmpty).join('. ')}'),
          ]),
          const Divider(height: 28),
          for (var index = 0; index < entries.length; index++) ...[
            if (index > 0) const Divider(height: 28),
            Text(_content(entries[index]), textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.65)),
          ],
        ]))),
      ]);
    }
    final grouped = <String, Map<String, dynamic>>{};
    for (final item in items) {
      final title = cleanDisplayName(item['title'] ?? item['name'] ?? item['label'] ?? 'নামাজ শিক্ষা');
      grouped.putIfAbsent(title, () => {'title': title, 'displayTitle': title});
    }
    return Column(children: [for (final item in grouped.values) Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: dark ? const Color(0xFF8DE0C2) : const Color(0xFF9AD9B8), width: 1.2)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const Icon(Icons.self_improvement, color: gold),
        title: Text(item['displayTitle'] as String, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen, fontWeight: FontWeight.w800)),
        trailing: const Icon(Icons.chevron_right, color: gold),
        onTap: () => setState(() { selectedNamazTitle = item['title'] as String; selectedNamazDisplayTitle = item['displayTitle'] as String; }),
      ),
    )]);
  }

  void _openDetail(BuildContext context, Map<String, dynamic> item) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => FirestoreDetailScreen(
      collectionName: widget.collectionName,
      title: widget.title,
      icon: widget.icon,
      item: item,
      fontSize: fontSize,
    )));
  }

  Widget _contentImage(Map<String, dynamic> item) {
    final value = item['image'] ?? item['imageUrl'] ?? item['photoUrl'] ?? item['photo'];
    final url = value?.toString().trim() ?? '';
    final imageSize = widget.collectionName == 'jiboni' ? 58.0 : 44.0;
    if (url.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(url, width: imageSize, height: imageSize, fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Icon(widget.icon, color: gold, size: 28)),
      );
    }
    return Icon(widget.icon, color: gold, size: 28);
  }

  Widget _state(String text) => Padding(padding: const EdgeInsets.all(30), child: Column(children: [Icon(widget.icon, color: emerald, size: 44), const SizedBox(height: 10), Text(text)]));
}

class FirestoreDetailScreen extends StatelessWidget {
  const FirestoreDetailScreen({required this.collectionName, required this.title, required this.icon, required this.item, required this.fontSize, super.key});
  final String collectionName, title;
  final IconData icon;
  final Map<String, dynamic> item;
  final double fontSize;

  String _content() {
    final fields = collectionName == 'notices'
        ? ['description', 'content', 'text', 'notice']
        : collectionName == 'jiboni'
            ? ['description', 'content', 'bio', 'text']
            : ['description', 'content', 'bani', 'bio'];
    for (final field in fields) {
      final value = item[field]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final heading = cleanDisplayName(item['title'] ?? item['name'] ?? item['label'] ?? item['authorName'] ?? title);
    final content = _content();
    return Scaffold(
      appBar: AppBar(title: Text(heading), leading: const BackButton()),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(heading, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? gold : deepGreen, fontSize: 20, fontWeight: FontWeight.w800))),
            VoiceButton(text: '$heading. $content'),
          ]),
          const Divider(height: 28),
          Text(content, textAlign: TextAlign.justify, style: TextStyle(fontSize: fontSize, height: 1.65)),
        ]))),
      ]),
    );
  }
}

class _ExpandableNoticeCard extends StatefulWidget {
  const _ExpandableNoticeCard({required this.item, required this.fontSize, required this.onTap});

  final Map<String, dynamic> item;
  final double fontSize;
  final VoidCallback onTap;

  @override
  State<_ExpandableNoticeCard> createState() => _ExpandableNoticeCardState();
}

class _ExpandableNoticeCardState extends State<_ExpandableNoticeCard> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final title = cleanDisplayName(widget.item['title'] ?? widget.item['name'] ?? 'নোটিশ');
    final description = (widget.item['description'] ?? widget.item['content'] ?? widget.item['text'] ?? '').toString().trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications_none, color: gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                  VoiceButton(text: '$title. $description'),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8DE0C2) : emerald),
                ],
              ),
              if (expanded && description.isNotEmpty) ...[
                const Divider(height: 24),
                Text(description, textAlign: TextAlign.justify, style: TextStyle(fontSize: widget.fontSize, height: 1.6)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class NamazShikshaScreen extends StatelessWidget {
  const NamazShikshaScreen({super.key});
  @override Widget build(BuildContext context) => const _NamazDataScreen();
}

class _NamazDataScreen extends StatefulWidget {
  const _NamazDataScreen();
  @override State<_NamazDataScreen> createState() => _NamazDataScreenState();
}

class _NamazDataScreenState extends State<_NamazDataScreen> {
  String? collection;
  @override void initState() { super.initState(); _findCollection(); }
  Future<void> _findCollection() async {
    for (final name in const ['namaz_shiksha', 'namazShiksha']) {
      try {
        final snap = await FirebaseFirestore.instance.collection(name).limit(1).get();
        if (snap.docs.isNotEmpty && mounted) { setState(() => collection = name); return; }
      } catch (_) {}
    }
    if (mounted) setState(() => collection = 'namaz_shiksha');
  }
  @override
  Widget build(BuildContext context) {
    if (collection == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(appLanguage == Language.english ? 'Namaz Shiksha' : 'নামাজ শিক্ষা'),
          leading: const BackButton(),
        ),
        body: const Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    return FirestoreContentScreen(
      collectionName: collection!,
      title: appLanguage == Language.english ? 'Namaz Shiksha' : 'নামাজ শিক্ষা',
      icon: Icons.self_improvement,
    );
  }
}

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({required this.initialTab, super.key});
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: Text(appLanguage == Language.english ? 'Calendar' : 'ক্যালেন্ডার'),
            leading: const BackButton(),
            bottom: TabBar(labelColor: deepGreen, indicatorColor: gold, tabs: [
              Tab(text: appLanguage == Language.english ? 'Bengali' : 'বাংলা', icon: const Icon(Icons.calendar_month)),
              Tab(text: appLanguage == Language.english ? 'Islamic' : 'ইসলামিক', icon: const Icon(Icons.nightlight_round)),
            ]),
          ),
          body: const TabBarView(children: [BengaliCalendarView(), IslamicCalendarView()]),
        ),
      );
}

class BengaliCalendarView extends StatelessWidget {
  const BengaliCalendarView({super.key});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final year = now.year - (now.month < 4 || (now.month == 4 && now.day < 14) ? 594 : 593);
    const months = ['বৈশাখ', 'জ্যৈষ্ঠ', 'আষাঢ়', 'শ্রাবণ', 'ভাদ্র', 'আশ্বিন', 'কার্তিক', 'অগ্রহায়ণ', 'পৌষ', 'মাঘ', 'ফাল্গুন', 'চৈত্র'];
    var month = (now.month - 4 + 12) % 12;
    final beforeMonthStart = now.day < 18;
    if (beforeMonthStart) month = (month + 11) % 12;
    final banglaDay = beforeMonthStart ? now.day + 13 : now.day - 17;
    return _CalendarGrid(title: '${months[month]} ${_banglaDigits(year)}', selectedDay: banglaDay, daysInMonth: 30,
        firstWeekday: DateTime(now.year, now.month, 1).weekday % 7, initialDate: now);
  }
}

String _banglaDigits(Object value) => value.toString().replaceAllMapped(RegExp(r'[0-9]'), (match) => '০১২৩৪৫৬৭৮৯'[int.parse(match.group(0)!) ]);

class IslamicCalendarView extends StatelessWidget {
  const IslamicCalendarView({super.key});

  // The current app date is Islamic day 8; subsequent days advance
  // automatically without changing the rest of the calendar behavior.
  static final _rajabNineteenDate = DateTime(2026, 12, 28);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final jd = (now.millisecondsSinceEpoch / 86400000) + 2440587.5;
    // Use the India-local civil date. The tabular conversion is noon-based,
    // so the local calendar date requires the one-day civil-date adjustment.
    final islamic = _islamicDate(jd.floor() + 1);
    final today = DateTime(now.year, now.month, now.day);
    final elapsedDays = today.difference(_rajabNineteenDate).inDays;
    final daysInMonth = 30;
    final selectedDay = 19 + elapsedDays;
    return _CalendarGrid(title: '${islamic[3]} ${islamic[0]} হিজরি', selectedDay: selectedDay,
        daysInMonth: daysInMonth, firstWeekday: 0,
        initialDate: DateTime(now.year, now.month, 1), note: 'চাঁদ দেখার কারণে তারিখে ১ দিনের পার্থক্য হতে পারে');
  }
}

List<Object> _islamicDate(int jd) {
  final l = jd - 1948440 + 10632;
  final n = ((l - 1) / 10631).floor();
  final l2 = l - 10631 * n + 354;
  final j = (((10985 - l2) / 5316).floor() * ((50 * l2 / 17719).floor()) +
      (l2 / 5670).floor() * ((43 * l2 / 15238).floor()));
  final l3 = l2 - ((30 - j) / 15).floor() * ((17719 * j / 50).floor()) -
      (j / 16).floor() * ((15238 * j / 43).floor()) + 29;
  final month = (24 * l3 / 709).floor();
  final day = l3 - (709 * month / 24).floor();
  final year = 30 * n + j - 30;
  const months = ['মুহররম', 'সফর', 'রবিউল আউয়াল', 'রবিউস সানি', 'জমাদিউল আউয়াল', 'জমাদিউস সানি', 'রজব', 'শাবান', 'রমজান', 'শাওয়াল', 'জিলকদ', 'জিলহজ'];
  return [year, month, day, month >= 1 && month <= 12 ? months[month - 1] : ''];
}

class _CalendarGrid extends StatefulWidget {
  const _CalendarGrid({required this.title, required this.selectedDay, required this.daysInMonth, required this.firstWeekday, required this.initialDate, this.note});
  final String title; final int selectedDay, daysInMonth, firstWeekday; final DateTime initialDate; final String? note;
  @override State<_CalendarGrid> createState() => _CalendarGridState();
}

class _CalendarGridState extends State<_CalendarGrid> {
  int monthOffset = 0;

  static const _holidayDates2026 = <String>{
    '2026-01-01', '2026-01-12', '2026-01-22', '2026-01-23', '2026-01-26',
    '2026-02-04', '2026-02-14', '2026-03-03', '2026-03-04', '2026-03-17',
    '2026-03-20', '2026-03-21', '2026-03-26', '2026-03-31', '2026-04-03',
    '2026-04-14', '2026-04-15', '2026-05-01', '2026-05-09', '2026-05-26',
    '2026-05-27', '2026-06-26', '2026-07-16', '2026-08-15', '2026-08-26',
    '2026-08-28', '2026-09-04', '2026-09-17', '2026-10-02', '2026-10-10',
    '2026-10-15', '2026-10-16', '2026-10-17', '2026-10-19', '2026-10-20',
    '2026-10-21', '2026-10-22', '2026-10-23', '2026-10-24', '2026-10-25',
    '2026-10-26', '2026-11-08', '2026-11-09', '2026-11-10', '2026-11-11',
    '2026-11-12', '2026-11-15', '2026-11-16', '2026-11-24', '2026-12-25',
  };
  static const _holidayDates2027 = <String>{
    '2027-01-01', '2027-01-12', '2027-01-23', '2027-01-26', '2027-02-11',
    '2027-03-06', '2027-03-10', '2027-03-22', '2027-03-23', '2027-03-26',
    '2027-04-14', '2027-04-15', '2027-04-19', '2027-05-01', '2027-05-17',
    '2027-05-20', '2027-07-05', '2027-07-13', '2027-07-06', '2027-08-17',
    '2027-08-25', '2027-09-17', '2027-09-29', '2027-10-02', '2027-10-05',
    '2027-10-06', '2027-10-07', '2027-10-08', '2027-10-09', '2027-10-10',
    '2027-10-11', '2027-10-15', '2027-10-28', '2027-10-29', '2027-10-31',
    '2027-11-04', '2027-11-05', '2027-11-14', '2027-11-15', '2027-12-25',
  };

  bool _isHolidayDate(DateTime date) {
    final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return date.weekday == DateTime.sunday ||
        (date.year == 2026 && _holidayDates2026.contains(key)) ||
        (date.year == 2027 && _holidayDates2027.contains(key));
  }

  String? _holidayReason(DateTime date) {
    final key = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    const reasons = <String, String>{
      '2026-01-01': 'New Year’s Day', '2026-01-12': 'Swami Vivekananda Jayanti', '2026-01-23': 'Netaji Jayanti', '2026-01-26': 'Republic Day',
      '2026-03-03': 'Doljatra', '2026-03-21': 'Eid-Ul-Fitr', '2026-03-26': 'Ram Navami', '2026-04-03': 'Good Friday', '2026-04-15': 'Bengali New Year',
      '2026-05-27': 'Id-Ud-Zoha (Bakrid)', '2026-06-26': 'Muharram', '2026-08-15': 'Independence Day', '2026-09-04': 'Janmastami', '2026-10-02': 'Gandhi Jayanti',
      '2026-10-19': 'Durga Puja Maha Astami', '2026-10-20': 'Durga Puja Maha Nabami', '2026-10-21': 'Durga Puja Dasami', '2026-11-24': 'Guru Nanak Jayanti', '2026-12-25': 'Christmas Day',
      '2027-01-01': 'New Year’s Day', '2027-01-12': 'Swami Vivekananda Jayanti', '2027-01-26': 'Republic Day', '2027-02-11': 'Saraswati Puja',
      '2027-03-10': 'Eid-Ul-Fitr', '2027-03-22': 'Doljatra', '2027-03-26': 'Good Friday', '2027-04-15': 'Bengali New Year / Ram Navami',
      '2027-05-17': 'Id-Ud-Zoha (Bakrid)', '2027-05-20': 'Buddha Purnima', '2027-06-16': 'Muharram', '2027-08-25': 'Janmastami', '2027-09-29': 'Mahalaya',
      '2027-10-06': 'Durga Puja Maha Saptami', '2027-10-07': 'Durga Puja Maha Astami', '2027-10-08': 'Durga Puja Maha Nabami', '2027-10-15': 'Lakshmi Puja',
      '2027-10-28': 'Kali Puja', '2027-11-04': 'Chhat Puja', '2027-12-25': 'Christmas Day',
    };
    return reasons[key] ?? (date.weekday == DateTime.sunday ? 'Sunday holiday' : (_isHolidayDate(date) ? 'Government holiday' : null));
  }

  static const _bengaliMonths = [
    'বৈশাখ', 'জ্যৈষ্ঠ', 'আষাঢ়', 'শ্রাবণ', 'ভাদ্র', 'আশ্বিন',
    'কার্তিক', 'অগ্রহায়ণ', 'পৌষ', 'মাঘ', 'ফাল্গুন', 'চৈত্র',
  ];

  static const _islamicMonths = [
    'মুহররম', 'সফর', 'রবিউল আউয়াল', 'রবিউস সানি',
    'জমাদিউল আউয়াল', 'জমাদিউস সানি', 'রজব', 'শাবান',
    'রমজান', 'শাওয়াল', 'জিলকদ', 'জিলহজ',
  ];

  ({int year, int month, int days, DateTime start}) get _islamicMonth {
    final localDate = DateTime(widget.initialDate.year, widget.initialDate.month, widget.initialDate.day);
    final jd = ((localDate.millisecondsSinceEpoch / 86400000) + 2440587.5).floor();
    final current = _islamicDate(jd + 1);
    var year = current[0] as int;
    var month = (current[1] as int) - 1;
    month += monthOffset;
    year += month >= 0 ? month ~/ 12 : -((-month + 11) ~/ 12);
    month = ((month % 12) + 12) % 12;
    final days = month == 11
        ? (((11 * year + 14) % 30) < 11 ? 30 : 29)
        : (month.isOdd ? 30 : 29);
    int daysIn(int monthIndex, int islamicYear) {
      if (monthIndex == 11) {
        return ((11 * islamicYear + 14) % 30) < 11 ? 30 : 29;
      }
      return monthIndex.isOdd ? 30 : 29;
    }

    final currentDay = current[2] as int;
    var start = DateTime.utc(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    ).subtract(Duration(days: currentDay - 1));
    var steps = monthOffset;
    if (steps > 0) {
      for (var i = 0; i < steps; i++) {
        start = start.add(Duration(days: daysIn((month - steps + i + 12) % 12, year)));
      }
    } else if (steps < 0) {
      for (var i = 0; i > steps; i--) {
        final previousMonth = (month + i - 1 + 12) % 12;
        start = start.subtract(Duration(days: daysIn(previousMonth, year)));
      }
    }
    return (year: year, month: month, days: days, start: start);
  }

  ({int year, int month, int days, DateTime start}) get _bengaliMonth {
    final now = widget.initialDate;
    final currentYear = now.year -
        (now.month < 4 || (now.month == 4 && now.day < 14) ? 594 : 593);
    var currentMonth = (now.month - 4 + 12) % 12;
    if (now.day < 14) currentMonth = (currentMonth + 11) % 12;
    var year = currentYear;
    var month = currentMonth + monthOffset;
    year += month >= 0 ? month ~/ 12 : -((-month + 11) ~/ 12);
    month = ((month % 12) + 12) % 12;

    // This app's Bengali date convention changes month on the 18th.
    // Anchor the visible month to the actual current Gregorian date so that
    // 18 Agrahayan 1433 is 5 December 2026 (Saturday).
    final banglaDay = now.day >= 18 ? now.day - 17 : now.day + 13;
    final currentStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: banglaDay - 1));
    final start = currentStart.add(Duration(days: monthOffset * 30));
    final nextStart = start.add(const Duration(days: 30));
    return (year: year, month: month, days: nextStart.difference(start).inDays, start: start);
  }

  @override Widget build(BuildContext context) {
    final cells = <Widget>[];
    final bengali = _bengaliMonth;
    final islamic = _islamicMonth;
    final isIslamic = widget.note != null;
    final firstWeekday = isIslamic ? islamic.start.weekday % 7 : bengali.start.weekday % 7;
    final dayCount = isIslamic ? islamic.days : bengali.days;
    for (var i = 0; i < firstWeekday; i++) {
      cells.add(const SizedBox());
    }
    for (var day = 1; day <= dayCount; day++) {
      final selected = monthOffset == 0 && day == widget.selectedDay;
      final date = (isIslamic ? islamic.start : bengali.start).add(Duration(days: day - 1));
      final isUrush = !isIslamic && bengali.month == 10 && day == 22;
      final isHoliday = _isHolidayDate(date);
      final holidayReason = isUrush ? 'খাজা পিয়ার উরুশ' : _holidayReason(date);
      final dayColor = selected ? Colors.white : (isUrush ? Colors.orange : (isHoliday ? Colors.red : null));
      cells.add(GestureDetector(
        onTap: holidayReason != null ? () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(holidayReason))) : null,
        child: Container(
        margin: const EdgeInsets.all(2),
        decoration: selected || isUrush ? BoxDecoration(color: selected ? Colors.blue : Colors.orange.withAlpha(35), border: Border.all(color: selected ? Colors.lightBlueAccent : Colors.orange, width: 2), borderRadius: BorderRadius.circular(8)) : null,
        alignment: Alignment.center,
         child: Text(_banglaDigits(day), style: TextStyle(color: dayColor, fontWeight: selected || isUrush ? FontWeight.w800 : null)),
        ),
      ));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(12, 16, 12, 24), children: [
      Card(
        elevation: 4,
        shadowColor: emerald.withAlpha(55),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: emerald.withAlpha(110), width: 1.4),
        ),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 18, 14, 20), child: Column(children: [
        Row(children: [Expanded(child: Text(_monthTitle(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))), IconButton(tooltip: 'আগের মাস', onPressed: () => setState(() => monthOffset--), icon: const Icon(Icons.keyboard_arrow_left)), IconButton(tooltip: 'পরের মাস', onPressed: () => setState(() => monthOffset++), icon: const Icon(Icons.keyboard_arrow_right))]),
        const Divider(height: 24),
        const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [Text('রবি', style: TextStyle(color: Colors.red)), Text('সোম'), Text('মঙ্গল'), Text('বুধ'), Text('বৃহস্পতি'), Text('শুক্র'), Text('শনি')]),
        const SizedBox(height: 10),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 1.35, children: cells),
        if (widget.note != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(widget.note!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 12))),
      ]))),
    ]);
  }

  String _monthTitle() {
    if (monthOffset == 0) return widget.title;
    if (widget.note == null) {
      final bengali = _bengaliMonth;
      return '${_bengaliMonths[bengali.month]} ${_banglaDigits(bengali.year)}';
    }
    final islamic = _islamicMonth;
    return '${_islamicMonths[islamic.month]} ${_banglaDigits(islamic.year)} হিজরি';
  }
}

class SimpleInfoScreen extends StatelessWidget {
  const SimpleInfoScreen({required this.title, required this.icon, super.key});
  final String title; final IconData icon;
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(title), leading: const BackButton()), body: Center(child: Card(margin: const EdgeInsets.all(24), child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: gold, size: 52), const SizedBox(height: 14), Text(title, style: const TextStyle(color: deepGreen, fontSize: 22, fontWeight: FontWeight.w800)), const SizedBox(height: 8), const Text('এই অংশটি শীঘ্রই Firebase content দিয়ে পূর্ণ করা হবে।', textAlign: TextAlign.center)])))));
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<Map<String, dynamic>> books = [];
  bool loading = true;
  String query = '';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    for (final collection in const ['library', 'pdfs', 'books']) {
      try {
        final snap = await FirebaseFirestore.instance.collection(collection).get();
        if (snap.docs.isNotEmpty) {
          books = snap.docs.map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()}).toList();
          break;
        }
      } catch (_) {}
    }
    // Keep bundled PDFs available without internet, including on web.
    final offlineBooks = <Map<String, dynamic>>[
      {'id': 'offline_sunni_porichoy', 'title': 'সুন্নি পরিচয় - মাওলানা বসির আল হাসান চিশতী', 'description': 'অফলাইন PDF', 'assetPath': 'assets/pdfs/SunniPorichoy.pdf'},
      {'id': 'offline_murider_koroniyo', 'title': 'মুরীদের করণীয় - ডুমুরপুর দরবার শরীফ', 'description': 'অফলাইন PDF', 'assetPath': 'assets/pdfs/MuriderKoroniyo.pdf'},
    ];
    books = [...offlineBooks, ...books.where((book) => book['assetPath'] == null)];
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final visible = books.where((book) {
      return query.isEmpty || book.values.join(' ').toLowerCase().contains(query);
    }).toList();
    final offline = visible.where((book) => book['assetPath'] != null).toList();
    final online = visible.where((book) => book['assetPath'] == null).toList();
    return Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Library' : 'লাইব্রেরি'), leading: const BackButton()),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(onChanged: (value) => setState(() => query = value.toLowerCase()), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'বই বা PDF খুঁজুন')),
        const SizedBox(height: 18),
        if (loading) const Center(child: Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator(color: gold))),
        if (!loading && visible.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(28), child: Column(children: [Icon(Icons.auto_stories, color: gold, size: 48), SizedBox(height: 12), Text('এখনও কোনো বই বা PDF যোগ করা হয়নি', textAlign: TextAlign.center)]))),
        if (offline.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 18, bottom: 12), child: Text('অফলাইন বই', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        for (final book in offline) _bookCard(book),
        if (online.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 18, bottom: 12), child: Text('অনলাইন বই', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        for (final book in online) _bookCard(book),
      ])),
    );
  }

  // Kept for backwards compatibility with previously saved local-book routes.
  // ignore: unused_element
  Widget _offlineBook(String title, String asset) => Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    leading: const CircleAvatar(backgroundColor: Color(0x1A075B43), child: Icon(Icons.menu_book, color: emerald)),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: deepGreen)),
    subtitle: const Text('ইন্টারনেট ছাড়াই পড়ুন'),
    trailing: const Icon(Icons.arrow_forward_ios, size: 18, color: emerald),
    onTap: () {
      if (kIsWeb) {
        final url = Uri.base.resolve('assets/$asset');
        launchUrl(url, webOnlyWindowName: '_blank');
      } else {
        Navigator.push(context, MaterialPageRoute(builder: (_) => PdfReaderScreen(title: title, assetPath: asset)));
      }
    },
  ));

  Widget _bookCard(Map<String, dynamic> book) {
    final title = cleanDisplayName(book['title'] ?? book['name'] ?? book['label'] ?? 'ডকুমেন্ট');
    final description = (book['description'] ?? book['author'] ?? book['category'] ?? 'ইসলামিক জ্ঞান ও শিক্ষা').toString();
    final link = (book['url'] ?? book['link'] ?? book['pdfUrl'])?.toString();
    final documentLink = link == null ? null : _normalizePdfLink(link);
    final assetPath = book['assetPath']?.toString();
    return Card(margin: const EdgeInsets.only(bottom: 12), child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: const CircleAvatar(backgroundColor: Color(0x1AD4AF37), child: Icon(Icons.picture_as_pdf, color: gold)),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen)),
      subtitle: Text(description, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: assetPath != null ? const Icon(Icons.menu_book, color: emerald) : (documentLink != null && documentLink.startsWith('http') ? Icon(Icons.open_in_new, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8DE0C2) : emerald) : null),
    onTap: assetPath != null ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => PdfReaderScreen(title: title, assetPath: assetPath))) : (documentLink != null && documentLink.startsWith('http') ? () => launchUrl(Uri.parse(documentLink), mode: LaunchMode.externalApplication) : null),
    ));
  }

  String _normalizePdfLink(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null || !uri.path.toLowerCase().endsWith('.pdf')) return link;
    if (uri.host.contains('res.cloudinary.com') && uri.path.contains('/raw/upload/')) {
      return link.replaceFirst('/raw/upload/', '/image/upload/');
    }
    return link;
  }

}

class PdfReaderScreen extends StatelessWidget {
  const PdfReaderScreen({required this.title, required this.assetPath, super.key});
  final String title;
  final String assetPath;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), leading: const BackButton()),
    body: SfPdfViewer.asset(assetPath),
  );
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final titleController = TextEditingController();
  final authorController = TextEditingController();
  final contentController = TextEditingController();
  bool uploading = false;
  String? status;

  @override void dispose() { titleController.dispose(); authorController.dispose(); contentController.dispose(); super.dispose(); }

  Future<void> _publishBiography() async {
    final title = titleController.text.trim();
    final author = authorController.text.trim();
    final content = contentController.text.trim();
    if (title.isEmpty || content.isEmpty) { setState(() => status = 'জীবনীর title এবং content লিখুন'); return; }
    setState(() { uploading = true; status = 'জীবনী প্রকাশ হচ্ছে...'; });
    try {
      await FirebaseFirestore.instance.collection('jiboni').add({
        'title': title, 'authorName': author, 'description': content,
        'createdAt': FieldValue.serverTimestamp(),
        'order': DateTime.now().millisecondsSinceEpoch,
      });
      titleController.clear(); authorController.clear(); contentController.clear();
      setState(() => status = 'জীবনী প্রকাশ এবং notification তৈরি হয়েছে');
    } catch (error) { setState(() => status = 'প্রকাশ ব্যর্থ: $error'); }
    finally { if (mounted) setState(() => uploading = false); }
  }

  Future<void> _uploadPdf() async {
    final title = titleController.text.trim();
    if (title.isEmpty) { setState(() => status = 'বইয়ের নাম লিখুন'); return; }
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);
    if (file == null) return;
    setState(() { uploading = true; status = 'Upload হচ্ছে...'; });
    try {
      final path = 'library/${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      final ref = FirebaseStorage.instance.ref(path);
      final upload = await ref.putData(await file.readAsBytes(), SettableMetadata(contentType: 'application/pdf'));
      final url = await upload.ref.getDownloadURL();
      await FirebaseFirestore.instance.collection('library').add({
        'title': title,
        'description': 'PDF বই',
        'pdfUrl': url,
        'type': 'pdf',
        'fileName': file.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      titleController.clear();
      setState(() => status = 'PDF সফলভাবে যোগ হয়েছে');
    } catch (error) {
      setState(() => status = 'Upload ব্যর্থ: $error');
    } finally { if (mounted) setState(() => uploading = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Admin Panel'), leading: const BackButton()),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      const Text('জীবনী প্রকাশ করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: deepGreen)),
      const SizedBox(height: 16),
      TextField(controller: titleController, decoration: const InputDecoration(labelText: 'শিরোনাম', prefixIcon: Icon(Icons.title))),
      const SizedBox(height: 12),
      TextField(controller: authorController, decoration: const InputDecoration(labelText: 'লেখক/বুজুর্গের নাম', prefixIcon: Icon(Icons.person))),
      const SizedBox(height: 12),
      TextField(controller: contentController, minLines: 5, maxLines: 10, decoration: const InputDecoration(labelText: 'জীবনীর লেখা', alignLabelWithHint: true, prefixIcon: Icon(Icons.article_outlined))),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: uploading ? null : _publishBiography, icon: const Icon(Icons.publish), label: const Text('জীবনী Publish করুন')),
      const Divider(height: 36),
      const Text('PDF বই যোগ করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: deepGreen)),
      const SizedBox(height: 16),
      TextField(controller: titleController, decoration: const InputDecoration(labelText: 'বইয়ের নাম', prefixIcon: Icon(Icons.title))),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: uploading ? null : _uploadPdf, icon: uploading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.upload_file), label: Text(uploading ? 'Upload হচ্ছে...' : 'PDF Upload করুন')),
      if (status != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(status!, style: const TextStyle(color: emerald, fontWeight: FontWeight.w700))),
      const SizedBox(height: 24),
      const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Upload করা PDF Library page-এ automatically card হিসেবে দেখা যাবে।'))),
    ]),
  );
}

class GazalScreen extends StatefulWidget {
  const GazalScreen({super.key});
  @override State<GazalScreen> createState() => _GazalScreenState();
}

class _GazalScreenState extends State<GazalScreen> {
  List<Map<String, dynamic>> gazals = [];
  int index = 0;
  bool loading = true;
  double fontSize = 19;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('gazals').get();
      final list = snap.docs.map((d) => <String, dynamic>{'id': d.id, ...d.data()}).toList();
      list.sort((a, b) => (int.tryParse(a['order'].toString()) ?? 999).compareTo(int.tryParse(b['order'].toString()) ?? 999));
      if (mounted) {
        setState(() {
          gazals = list;
          if (index >= gazals.length) index = gazals.isEmpty ? 0 : gazals.length - 1;
        });
      }
    } finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final item = index >= 0 && index < gazals.length ? gazals[index] : <String, dynamic>{};
    final title = cleanDisplayName(item['title'] ?? item['name'] ?? 'গজল');
    final lyrics = (item['lyrics'] ?? item['description'] ?? item['content'] ?? '').toString();
    return Scaffold(
    appBar: AppBar(title: Text(appLanguage == Language.english ? 'Ghazal Book' : 'গজল বুক'), leading: const BackButton()),
      body: loading ? const Center(child: CircularProgressIndicator(color: gold)) : gazals.isEmpty
          ? const Center(child: Text('কোনো গজল পাওয়া যায়নি'))
          : Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(title, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen, fontSize: 21, fontWeight: FontWeight.w800))),
                  VoiceButton(text: '$title. $lyrics'),
                ]),
                const Divider(height: 28),
                SizedBox(height: MediaQuery.sizeOf(context).height * 0.58, child: SingleChildScrollView(child: Text(lyrics, style: TextStyle(fontSize: fontSize, height: 1.75, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : null)))),
              ]))),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(tooltip: 'ছোট ফন্ট', onPressed: () => setState(() => fontSize = (fontSize - 1).clamp(15, 28).toDouble()), icon: const Icon(Icons.text_decrease, color: gold)),
                Text('${fontSize.round()}', style: const TextStyle(fontWeight: FontWeight.w700, color: deepGreen)),
                IconButton(tooltip: 'বড় ফন্ট', onPressed: () => setState(() => fontSize = (fontSize + 1).clamp(15, 28).toDouble()), icon: const Icon(Icons.text_increase, color: gold)),
              ]),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: index > 0 ? () => setState(() => index--) : null, icon: const Icon(Icons.arrow_back), label: const Text('আগের গজল'))),
                const SizedBox(width: 12),
                Expanded(child: ElevatedButton.icon(onPressed: index < gazals.length - 1 ? () => setState(() => index++) : null, icon: const Icon(Icons.arrow_forward), label: const Text('পরের গজল'))),
              ]),
            ])),
    );
  }
}

Map<String, WidgetBuilder> appRoutes() => {
      AppRoutes.prayer: (_) => const PrayerTimesScreen(),
      AppRoutes.weather: (_) => const WeatherScreen(),
      AppRoutes.bengaliCalendar: (_) => const CalendarScreen(initialTab: 0),
      AppRoutes.islamicCalendar: (_) => const CalendarScreen(initialTab: 1),
      AppRoutes.bani: (_) => const BaniScreen(),
      AppRoutes.lives: (_) => FirestoreContentScreen(collectionName: 'jiboni', title: appLanguage == Language.english ? 'Biography' : 'বুজুর্গদের জীবনী', icon: Icons.menu_book),
      AppRoutes.lifeDetails: (_) => const FirestoreContentScreen(collectionName: 'jiboni', title: 'জীবনী বিস্তারিত', icon: Icons.article_outlined),
      AppRoutes.gazal: (_) => const GazalScreen(),
      AppRoutes.namaz: (_) => const NamazShikshaScreen(),
      AppRoutes.notices: (_) => FirestoreContentScreen(collectionName: 'notices', title: appLanguage == Language.english ? 'Notices' : 'নোটিশ', icon: Icons.notifications_outlined),
      AppRoutes.notifications: (_) => const NotificationsScreen(),
      AppRoutes.pdfLibrary: (_) => const LibraryScreen(),
      AppRoutes.pdfReader: (_) => const FeatureScreen(title: 'PDF রিডার', icon: Icons.chrome_reader_mode),
      AppRoutes.about: (_) => FirestoreContentScreen(
        collectionName: 'about',
        title: appLanguage == Language.english ? 'About the Darbar' : 'দরবার পরিচিতি',
        icon: Icons.mosque,
      ),
      AppRoutes.contact: (_) => FirestoreContentScreen(collectionName: 'contacts', title: appLanguage == Language.english ? 'Contact' : 'যোগাযোগ', icon: Icons.contact_phone_outlined),
      AppRoutes.links: (_) => const DynamicLinksScreen(),
      AppRoutes.donation: (_) => const DonationScreen(),
      AppRoutes.settings: (_) => const SettingsScreen(),
      AppRoutes.admin: (_) => const AdminScreen(),
      AppRoutes.quran: (_) => QuranScreen(english: appLanguage == Language.english),
      AppRoutes.qibla: (_) => const QiblaFinderScreen(),
    };
