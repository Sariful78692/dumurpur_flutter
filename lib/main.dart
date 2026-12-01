// ignore_for_file: deprecated_member_use, unused_element

import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'screens/app_screens.dart';

const emerald = Color(0xFF075B43);
const deepGreen = Color(0xFF064735);
const gold = Color(0xFFD4AF37);
const background = Color(0xFFF8FAF7);
bool firebaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep the dashboard visible even when Firebase Web configuration or
  // network access is unavailable during local UI development.
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    firebaseReady = true;
    await _setupNotifications();
  } catch (error) {
    debugPrint('Firebase initialization skipped: $error');
  }
  final prefs = await SharedPreferences.getInstance();
  final language = prefs.getString('language') == 'en' ? Language.english : Language.bengali;
  runApp(DarbarApp(prefs: prefs, initialLanguage: language));
}

Future<void> _setupNotifications() async {
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission(alert: true, badge: true, sound: true);
  await messaging.subscribeToTopic('darbar_updates');
  final tts = FlutterTts();
  await tts.setLanguage('bn-BD');
  await tts.setSpeechRate(0.48);
  FirebaseMessaging.onMessage.listen((message) async {
    final title = message.notification?.title ?? message.data['title']?.toString() ?? 'নতুন আপডেট';
    final body = message.notification?.body ?? message.data['body']?.toString() ?? '';
    await tts.speak('$title. $body');
  });
  final token = await messaging.getToken();
  if (token != null) {
    await FirebaseFirestore.instance.collection('notification_tokens').doc(token).set({
      'token': token,
      'updatedAt': FieldValue.serverTimestamp(),
      'platform': 'flutter',
    });
  }
}

enum Language { bengali, english }

class Strings {
  const Strings(this.language);
  final Language language;
  bool get en => language == Language.english;
  String get name => en ? 'Dumurpur Chistiya Nizamiya Darbar Sharif' : 'ডুমুরপুর চিশতীয়া নিজামিয়া দরবার শরীফ';
  String get home => en ? 'Home' : 'হোম';
  String get library => en ? 'Library' : 'লাইব্রেরি';
  String get notices => en ? 'Notices' : 'নোটিশ';
  String get settings => en ? 'Settings' : 'সেটিংস';
  String get welcome => en ? 'Assalamu Alaikum' : 'আসসালামু আলাইকুম';
  String get subtitle => en ? 'Welcome to the spiritual home of peace and guidance.' : 'শান্তি ও হেদায়েতের আধ্যাত্মিক ঠিকানায় আপনাকে স্বাগতম।';
  String get today => en ? "Today's highlights" : 'আজকের বিশেষ আয়োজন';
  String get prayers => en ? 'Prayer Times' : 'নামাজের সময়';
  String get latest => en ? 'Latest Notices' : 'সর্বশেষ নোটিশ';
  String get bani => en ? 'Words of the Pious' : 'বুজুর্গদের বাণী';
  String get intro => en ? 'About the Darbar' : 'দরবার পরিচিতি';
  String get all => en ? 'View all' : 'সব দেখুন';
}

class DarbarApp extends StatefulWidget {
  const DarbarApp({required this.prefs, required this.initialLanguage, super.key});
  final SharedPreferences prefs;
  final Language initialLanguage;
  @override State<DarbarApp> createState() => _DarbarAppState();
}
class _DarbarAppState extends State<DarbarApp> {
  late Language language = widget.initialLanguage;
  late ThemeMode themeMode = _readThemeMode();

  ThemeMode _readThemeMode() {
    switch (widget.prefs.getString('theme_mode')) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
  void setLanguage(Language value) {
    setState(() => language = value);
    widget.prefs.setString('language', value == Language.english ? 'en' : 'bn');
  }
  void setThemeMode(ThemeMode value) {
    setState(() => themeMode = value);
    widget.prefs.setString('theme_mode', value.name);
  }
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'Dumurpur Darbar Sharif', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(seedColor: emerald).copyWith(primary: emerald, secondary: gold),
      fontFamily: 'Noto Sans Bengali',
      cardTheme: CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)))),
    darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4FD1A1), brightness: Brightness.dark).copyWith(
        primary: const Color(0xFF8DE0C2), secondary: gold, onSurface: const Color(0xFFF1F7F4),
      ),
      textTheme: Typography.whiteMountainView.apply(bodyColor: const Color(0xFFF1F7F4), displayColor: const Color(0xFFF1F7F4)),
      iconTheme: const IconThemeData(color: Color(0xFF8DE0C2)),
      cardTheme: CardThemeData(color: const Color(0xFF163D32), elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)))),
    themeMode: themeMode,
    routes: {...appRoutes(), AppRoutes.settings: (_) => ThemeSettingsScreen(themeMode: themeMode, onThemeModeChanged: setThemeMode, language: language, onLanguageChanged: setLanguage)},
    home: Dashboard(language: language, onLanguageChanged: setLanguage));
}

class Dashboard extends StatefulWidget {
  const Dashboard({required this.language, required this.onLanguageChanged, super.key});
  final Language language;
  final ValueChanged<Language> onLanguageChanged;
  @override State<Dashboard> createState() => _DashboardState();
}
class _DashboardState extends State<Dashboard> {
  int tab = 0;
  Strings get s => Strings(widget.language);
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      backgroundColor: background, surfaceTintColor: Colors.transparent, elevation: 0,
      leading: Padding(padding: const EdgeInsets.all(8), child: CircleAvatar(backgroundColor: emerald, child: ClipOval(child: Image.asset('assets/images/darbar_logo.png.png', fit: BoxFit.cover)))),
      actions: [IconButton(tooltip: 'Notifications', onPressed: () => Navigator.pushNamed(context, AppRoutes.notifications), icon: const Icon(Icons.notifications_none, color: emerald))],
    ),
    body: SafeArea(child: CustomScrollView(slivers: [SliverPadding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      sliver: SliverList(delegate: SliverChildListDelegate([
        _welcome(), const SizedBox(height: 24), Header(s.today, s.all), const SizedBox(height: 12), _features(),
        const SizedBox(height: 24), Header(s.prayers, s.all), const SizedBox(height: 12), const PrayerCard(),
        const SizedBox(height: 24), Header(s.latest, s.all), const SizedBox(height: 12), FirebaseNotice(language: widget.language),
        const SizedBox(height: 24), Header(s.bani, null), const SizedBox(height: 12), _quote(),
        const SizedBox(height: 24), Header(s.intro, null), const SizedBox(height: 12), Text(s.subtitle)
      ])))])),
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) {
      setState(() => tab = v);
      if (v == 1) Navigator.pushNamed(context, AppRoutes.pdfLibrary);
      if (v == 2) Navigator.pushNamed(context, AppRoutes.notices);
      if (v == 3) Navigator.pushNamed(context, AppRoutes.settings);
    },
      destinations: [NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s.home),
        NavigationDestination(icon: const Icon(Icons.auto_stories_outlined), selectedIcon: const Icon(Icons.auto_stories), label: s.library),
        NavigationDestination(icon: const Icon(Icons.notifications_none), selectedIcon: const Icon(Icons.notifications), label: s.notices),
        NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: s.settings)]));
  Widget _welcome() => Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: emerald, borderRadius: BorderRadius.circular(24),
    boxShadow: const [BoxShadow(color: Color(0x26075B43), blurRadius: 20, offset: Offset(0, 8))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/images/KhankahSarif.jpg', width: double.infinity, height: 150, fit: BoxFit.cover)),
      const SizedBox(height: 16), const Text('আসসালামু আলাইকুম', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8), Text(s.subtitle, style: const TextStyle(color: Colors.white70))]));
  Widget _features() => GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: MediaQuery.sizeOf(context).width < 360 ? 2 : 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: MediaQuery.sizeOf(context).width < 360 ? 2.0 : 1.18,
    children: const [
      Feature(Icons.mosque, 'দরবার পরিচিতি', route: AppRoutes.about),
      Feature(Icons.access_time, 'নামাজ', route: AppRoutes.prayer),
      Feature(Icons.self_improvement, 'নামাজ শিক্ষা', route: AppRoutes.namaz),
      Feature(Icons.calendar_month, 'ক্যালেন্ডার', route: AppRoutes.bengaliCalendar),
      Feature(Icons.menu_book, 'বাণী', route: AppRoutes.bani),
      Feature(Icons.volunteer_activism, 'দান', route: AppRoutes.donation),
      Feature(Icons.contact_phone_outlined, 'যোগাযোগ', route: AppRoutes.contact),
      Feature(Icons.menu_book, 'জীবনী', route: AppRoutes.lives),
      Feature(Icons.music_note, 'গজল', route: AppRoutes.gazal),
      Feature(Icons.public, 'লিংক', route: AppRoutes.links),
    ]);
  Widget _quote() => Builder(builder: (context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote, color: gold, size: 30),
          const SizedBox(width: 10),
          Expanded(child: Text('আল্লাহর স্মরণেই অন্তরের প্রকৃত প্রশান্তি নিহিত।',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFF1F7F4) : deepGreen))),
        ],
      ),
    ),
  ));
  String _date() {
    final d = DateTime.now();
    final value = '${d.day}/${d.month}/${d.year}';
    if (widget.language == Language.english) return value;
    const western = '0123456789';
    const bengali = '০১২৩৪৫৬৭৮৯';
    return value.split('').map((character) {
      final index = western.indexOf(character);
      return index == -1 ? character : bengali[index];
    }).join();
  }
}

class Header extends StatelessWidget {
  const Header(this.title, this.action, {super.key}); final String title; final String? action;
  @override Widget build(BuildContext c) => Row(children: [
    Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(c).textTheme.titleLarge)),
    if (action != null) ...[const SizedBox(width: 8), Text(action!, style: TextStyle(color: Theme.of(c).brightness == Brightness.dark ? const Color(0xFF8DE0C2) : emerald, fontWeight: FontWeight.w700))]
  ]);
}
class Feature extends StatelessWidget {
  const Feature(this.icon, this.label, {required this.route, super.key});
  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark ? const Color(0xFFF1F7F4) : deepGreen;
    final iconColor = dark ? const Color(0xFF8DE0C2) : emerald;
    return Card(
      elevation: 1,
      shadowColor: emerald.withAlpha(35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: Color(0x99D4AF37), width: 1.1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pushNamed(context, route),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: dark ? const Color(0x268DE0C2) : const Color(0x12075B43), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: iconColor, size: 20)),
              const SizedBox(height: 4),
              Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w700, color: labelColor)),
            ],
          ),
        ),
      ),
    );
  }
}
class PrayerCard extends StatelessWidget {
  const PrayerCard({super.key});
  @override Widget build(BuildContext c) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 14, spacing: 12,
    children: const [Prayer('ফজর', '05:00 AM'), Prayer('যোহর', '01:15 PM'), Prayer('আসর', '04:30 PM'), Prayer('মাগরিব', '06:05 PM'), Prayer('এশা', '07:30 PM')])));
}
class Prayer extends StatelessWidget {
  const Prayer(this.name, this.time, {super.key}); final String name; final String time;
  @override Widget build(BuildContext c) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    return Column(children: [const Icon(Icons.wb_sunny_outlined, size: 20, color: gold), const SizedBox(height: 6),
      Text(name, style: TextStyle(fontSize: 12, color: dark ? const Color(0xFFF1F7F4) : deepGreen, fontWeight: FontWeight.w700)), Text(time, style: TextStyle(fontSize: 10, color: dark ? Colors.white70 : Colors.grey))]);
  }
}
class FirebaseNotice extends StatelessWidget {
  const FirebaseNotice({required this.language, super.key});
  final Language language;
  @override Widget build(BuildContext context) => FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
    future: firebaseReady ? FirebaseFirestore.instance.collection('notices').limit(1).get() : null,
    builder: (context, snapshot) {
      final data = snapshot.data?.docs.isNotEmpty == true ? snapshot.data!.docs.first.data() : <String, dynamic>{};
      final title = (data['title'] ?? data['name'] ?? '').toString().trim();
      final shown = title.isEmpty ? (language == Language.english ? 'No notice available' : 'কোনো নোটিশ পাওয়া যায়নি') : title;
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Card(child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), leading: const CircleAvatar(backgroundColor: Color(0x1AD4AF37), child: Icon(Icons.campaign_outlined, color: gold)), title: Text(shown, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: dark ? const Color(0xFFF1F7F4) : deepGreen)), subtitle: data['date'] == null ? null : Text(data['date'].toString()), trailing: Icon(Icons.chevron_right, color: dark ? const Color(0xFF8DE0C2) : emerald), onTap: title.isEmpty ? null : () => Navigator.pushNamed(context, AppRoutes.notices)));
    });
}

class Notice extends StatelessWidget {
  const Notice({required this.language, super.key}); final Language language;
  @override Widget build(BuildContext c) => Card(child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    leading: const CircleAvatar(backgroundColor: Color(0x1AD4AF37), child: Icon(Icons.campaign_outlined, color: gold)),
    title: Text(language == Language.english ? 'Welcome to our official Darbar app' : 'আমাদের অফিসিয়াল দরবার অ্যাপে স্বাগতম', style: const TextStyle(fontWeight: FontWeight.w700, color: deepGreen)),
    subtitle: const Text('29 November 2026'), trailing: const Icon(Icons.chevron_right, color: emerald)));
}
