// ignore_for_file: deprecated_member_use, unused_element

import 'package:firebase_core/firebase_core.dart';

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite_common/sqflite.dart' show databaseFactory;

import 'firebase_options.dart';
import 'screens/app_screens.dart';
import 'quran/quran.dart';

const emerald = Color(0xFF075B43);
const deepGreen = Color(0xFF064735);
const gold = Color(0xFFD4AF37);
const background = Color(0xFFF8FAF7);
bool firebaseReady = false;

DateTime? noticeDateValue(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  final iso = DateTime.tryParse(text);
  if (iso != null) return iso;
  final match = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
  if (match == null) return null;
  return DateTime(int.parse(match.group(3)!), int.parse(match.group(2)!), int.parse(match.group(1)!));
}

int compareNoticesNewestFirst(Map<String, dynamic> a, Map<String, dynamic> b) {
  DateTime? dateOf(Map<String, dynamic> item) {
    for (final field in const ['dateAdded', 'createdAt', 'updatedAt', 'timestamp', 'publishedAt', 'date']) {
      final date = noticeDateValue(item[field]);
      if (date != null) return date;
    }
    return null;
  }
  final aDate = dateOf(a), bDate = dateOf(b);
  if (aDate != null || bDate != null) {
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    return bDate.compareTo(aDate);
  }
  final aOrder = int.tryParse(a['order']?.toString() ?? '') ?? 999;
  final bOrder = int.tryParse(b['order']?.toString() ?? '') ?? 999;
  return aOrder.compareTo(bOrder);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }
  // Keep the dashboard visible even when Firebase Web configuration or
  // network access is unavailable during local UI development.
  try {
    // Do not keep the native splash screen waiting on Firebase/network setup.
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
    unawaited(_recordAppInstall());
    // Keep Firestore data available when the device goes offline after the
    // first successful load.
    try {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
    } catch (error) {
      debugPrint('Offline Firestore cache setup skipped: $error');
    }
    // Notification permission/token setup must not hold the app on the
    // native splash screen. It can finish in the background after launch.
    if (!kIsWeb) unawaited(_setupNotificationsSafely());
  } catch (error) {
    debugPrint('Firebase initialization skipped: $error');
  }
  final prefs = await SharedPreferences.getInstance();
  final language = prefs.getString('language') == 'en'
      ? Language.english
      : Language.bengali;
  runApp(DarbarApp(prefs: prefs, initialLanguage: language));
}

Future<void> _recordAppInstall() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    var installId = prefs.getString('app_install_id');
    if (installId == null || installId.isEmpty) {
      installId =
          '${DateTime.now().microsecondsSinceEpoch}_${Object().hashCode}';
      await prefs.setString('app_install_id', installId);
    }
    final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    final deviceInfo = DeviceInfoPlugin();
    String model = 'Unknown device';
    String os = platform;
    if (kIsWeb) {
      final info = await deviceInfo.webBrowserInfo;
      model = info.browserName.name;
      os = info.platform ?? 'web';
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      final info = await deviceInfo.androidInfo;
      model = '${info.manufacturer} ${info.model}'.trim();
      os = 'Android ${info.version.release}';
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final info = await deviceInfo.iosInfo;
      model = info.utsname.machine;
      os = '${info.systemName} ${info.systemVersion}';
    }
    await FirebaseFirestore.instance
        .collection('app_installs')
        .doc(installId)
        .set({
          'deviceId': installId,
          'platform': platform,
          'device': kIsWeb ? 'Web browser' : platform,
          'model': model,
          'os': os,
          'phone': '',
          'installedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  } catch (error) {
    debugPrint('Install analytics skipped: $error');
  }
}

Future<void> _setupNotificationsSafely() async {
  try {
    await _setupNotifications();
  } catch (error) {
    debugPrint('Notification setup skipped: $error');
  }
}

Future<void> _setupNotifications() async {
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission(alert: true, badge: true, sound: true);
  await messaging.subscribeToTopic('darbar_updates');
  final tts = FlutterTts();
  await tts.setLanguage('bn-BD');
  await tts.setSpeechRate(0.48);
  FirebaseMessaging.onMessage.listen((message) async {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'নতুন আপডেট';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    await tts.speak('$title. $body');
  });
  final token = await messaging.getToken();
  if (token != null) {
    await FirebaseFirestore.instance
        .collection('notification_tokens')
        .doc(token)
        .set({
          'token': token,
          'updatedAt': FieldValue.serverTimestamp(),
          'platform': 'flutter',
        });
  }
}

enum Language { bengali, english }

Language appLanguage = Language.bengali;
final ValueNotifier<Language> languageNotifier = ValueNotifier(appLanguage);

class Strings {
  const Strings(this.language);
  final Language language;
  bool get en => language == Language.english;
  String get name => en
      ? 'Dumurpur Chistiya Nizamiya Darbar Sharif'
      : 'ডুমুরপুর চিশতীয়া নিজামিয়া দরবার শরীফ';
  String get home => en ? 'Home' : 'হোম';
  String get library => en ? 'Library' : 'লাইব্রেরি';
  String get notices => en ? 'Notices' : 'নোটিশ';
  String get settings => en ? 'Settings' : 'সেটিংস';
  String get welcome => en ? 'Assalamu Alaikum' : 'আসসালামু আলাইকুম';
  String get subtitle => en
      ? 'Welcome to the spiritual home of peace and guidance.'
      : 'শান্তি ও হেদায়েতের আধ্যাত্মিক ঠিকানায় আপনাকে স্বাগতম।';
  String get today => en ? "Today's highlights" : 'আজকের বিশেষ আয়োজন';
  String get prayers => en ? 'Prayer Times' : 'নামাজের সময়';
  String get latest => en ? 'Latest Notices' : 'সর্বশেষ নোটিশ';
  String get bani => en ? 'Words of the Pious' : 'বুজুর্গদের বাণী';
  String get intro => en ? 'About the Darbar' : 'দরবার পরিচিতি';
  String get all => en ? 'View all' : 'সব দেখুন';
}

class DarbarApp extends StatefulWidget {
  const DarbarApp({
    required this.prefs,
    required this.initialLanguage,
    super.key,
  });
  final SharedPreferences prefs;
  final Language initialLanguage;
  @override
  State<DarbarApp> createState() => _DarbarAppState();
}

class _DarbarAppState extends State<DarbarApp> {
  late Language language = widget.initialLanguage;
  late ThemeMode themeMode = _readThemeMode();
  @override
  void initState() {
    super.initState();
    appLanguage = widget.initialLanguage;
    languageNotifier.value = widget.initialLanguage;
  }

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
    setState(() {
      language = value;
      appLanguage = value;
    });
    languageNotifier.value = value;
    widget.prefs.setString('language', value == Language.english ? 'en' : 'bn');
  }

  void setThemeMode(ThemeMode value) {
    setState(() => themeMode = value);
    widget.prefs.setString('theme_mode', value.name);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Dumurpur Darbar Sharif',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(seedColor: emerald)
          .copyWith(primary: emerald, secondary: gold),
      fontFamily: 'Noto Sans Bengali',
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFE8F5EE),
        foregroundColor: deepGreen,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black26,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: gold, width: 1),
        ),
      ),
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
      canvasColor: Colors.black,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: gold,
        surface: Colors.black,
        onSurface: Colors.white,
        onPrimary: Colors.black,
      ),
      textTheme: Typography.whiteMountainView.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      iconTheme: const IconThemeData(color: gold),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: gold),
      ),
      cardTheme: CardThemeData(
        color: Colors.black,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: Color(0xFF8DE0C2)),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF111111),
        prefixIconColor: gold,
        suffixIconColor: gold,
        labelStyle: TextStyle(color: Colors.white70),
        hintStyle: TextStyle(color: Colors.white54),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.black,
        indicatorColor: Color(0xFF4D3D00),
        iconTheme: WidgetStatePropertyAll(IconThemeData(color: gold)),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(color: Colors.white)),
      ),
      dividerColor: Color(0xFF2A2A2A),
    ),
    themeMode: themeMode,
    navigatorObservers: [SpeechNavigatorObserver()],
    routes: {
      ...appRoutes(),
      AppRoutes.settings: (_) => ThemeSettingsScreen(
        themeMode: themeMode,
        onThemeModeChanged: setThemeMode,
        language: language,
        onLanguageChanged: setLanguage,
      ),
    },
    home: SplashScreen(language: language, onLanguageChanged: setLanguage),
  );
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    required this.language,
    required this.onLanguageChanged,
    super.key,
  });
  final Language language;
  final ValueChanged<Language> onLanguageChanged;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _scale = Tween<double>(
      begin: 0.72,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    Future<void>.delayed(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => Dashboard(
            language: widget.language,
            onLanguageChanged: widget.onLanguageChanged,
          ),
          transitionDuration: const Duration(milliseconds: 500),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? Colors.black : const Color(0xFFE8F5EE),
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 150,
                    height: 150,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: emerald,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: emerald.withAlpha(70),
                          blurRadius: 28,
                          spreadRadius: 6,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/darbar_logo.png.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Welcome to Dumurpur Dorbar Shorif',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: dark ? Colors.white : deepGreen,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'App Creator SARIFUL ISLAM SHAKE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: dark ? Colors.white70 : emerald,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 30),
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: gold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Dashboard extends StatefulWidget {
  const Dashboard({
    required this.language,
    required this.onLanguageChanged,
    super.key,
  });
  final Language language;
  final ValueChanged<Language> onLanguageChanged;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int tab = 0;
  bool _bannerDismissed = false;
  late Language _language = widget.language;
  Strings get s => Strings(_language);

  @override
  void initState() {
    super.initState();
    languageNotifier.addListener(_syncLanguage);
  }

  void _syncLanguage() {
    if (mounted && _language != languageNotifier.value) {
      setState(() => _language = languageNotifier.value);
    }
  }

  @override
  void dispose() {
    languageNotifier.removeListener(_syncLanguage);
    super.dispose();
  }

  void _changeLanguage(Language value) {
    setState(() => _language = value);
    widget.onLanguageChanged(value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 68,
      title: Text(
        s.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          height: 1.1,
          fontWeight: FontWeight.w800,
          color: Theme.of(context).brightness == Brightness.dark ? gold : null,
        ),
      ),
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? Colors.black
          : const Color(0xFFE8F5EE),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: Padding(
        padding: const EdgeInsets.all(10),
        child: CircleAvatar(
          backgroundColor: emerald,
          child: ClipOval(
            child: Image.asset(
              'assets/images/darbar_logo.png.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () =>
              Navigator.pushNamed(context, AppRoutes.notifications),
          icon: Icon(
            Icons.notifications_none,
            color: Theme.of(context).brightness == Brightness.dark
                ? gold
                : emerald,
          ),
        ),
      ],
    ),
    body: SafeArea(
      child: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _welcome(),
                    const SizedBox(height: 24),
                    Header(s.today, null),
                    const SizedBox(height: 12),
                    _features(),
                    const SizedBox(height: 24),
                    Header(s.prayers, null),
                    const SizedBox(height: 12),
                    const PrayerCard(),
                    const SizedBox(height: 24),
                    RamadanChartCard(language: _language),
                    const SizedBox(height: 24),
                    Header(
                      s.latest,
                      s.all,
                      onTap: () => Navigator.pushNamed(context, AppRoutes.notices),
                    ),
                    const SizedBox(height: 12),
                    FirebaseNotice(language: _language),
                    const SizedBox(height: 24),
                    Header(s.bani, null),
                    const SizedBox(height: 12),
                    _quote(),
                    const SizedBox(height: 24),
                    Header(s.intro, null),
                    const SizedBox(height: 12),
                    Text(s.subtitle),
                  ]),
                ),
              ),
            ],
          ),
          Positioned(top: 8, left: 0, right: 0, child: _adminBanner()),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (v) async {
        setState(() => tab = v);
        if (v == 0) return;
        final navigator = Navigator.of(context);
        if (v == 1) await navigator.pushNamed(AppRoutes.pdfLibrary);
        if (v == 2) await navigator.pushNamed(AppRoutes.notices);
        if (v == 3) await navigator.pushNamed(AppRoutes.settings);
        if (mounted) setState(() => tab = 0);
      },
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: s.home,
        ),
        NavigationDestination(
          icon: const Icon(Icons.auto_stories_outlined),
          selectedIcon: const Icon(Icons.auto_stories),
          label: s.library,
        ),
        NavigationDestination(
          icon: const Icon(Icons.notifications_none),
          selectedIcon: const Icon(Icons.notifications),
          label: s.notices,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings),
          label: s.settings,
        ),
      ],
    ),
  );
  Widget _welcome() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: emerald,
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x26075B43),
          blurRadius: 20,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            'assets/images/KhankahSarif.jpg',
            width: double.infinity,
            height: 150,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'আসসালামু আলাইকুম',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      ],
    ),
  );
  Widget
  _adminBanner() => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: firebaseReady
        ? FirebaseFirestore.instance
              .collection('app_banner')
              .doc('active')
              .snapshots()
        : const Stream<DocumentSnapshot<Map<String, dynamic>>>.empty(),
    builder: (context, snapshot) {
      // Banner loading is optional. A Firestore permission/network error must
      // never prevent the dashboard from rendering.
      if (snapshot.hasError) return const SizedBox.shrink();
      final data = snapshot.data?.data();
      final isActive =
          data?['active'] == true ||
          data?['active']?.toString().toLowerCase() == 'true';
      final message = (data?['message'] ?? '').toString().trim();
      final dark = Theme.of(context).brightness == Brightness.dark;
      final visible = !_bannerDismissed && isActive && message.isNotEmpty;
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: visible
            ? Container(
                key: ValueKey(message),
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF2A2300)
                      : const Color(0xFFF6F1DD),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 12,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.campaign_outlined, color: dark ? gold : emerald),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: dark ? Colors.white : Colors.red,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _bannerDismissed = true),
                      icon: Icon(Icons.close, color: dark ? gold : emerald),
                    ),
                  ],
                ),
              )
            : const SizedBox(key: ValueKey('banner-hidden')),
      );
    },
  );
  Widget _features() => GridView.count(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisCount: MediaQuery.sizeOf(context).width < 360 ? 2 : 4,
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: MediaQuery.sizeOf(context).width < 360 ? 1.45 : 0.9,
    children: [
      Feature(Icons.mosque, 'দরবার পরিচিতি', route: AppRoutes.about),
      Feature(Icons.access_time, 'নামাজের সময়সূচী', route: AppRoutes.prayer),
      Feature(Icons.cloud_outlined, 'আবহাওয়া', route: AppRoutes.weather),
      Feature(Icons.self_improvement, 'নামাজ শিক্ষা', route: AppRoutes.namaz),
      Feature(Icons.menu_book, 'কুরআন শরীফ', route: AppRoutes.quran),
      Feature(Icons.school_outlined, 'আরবি অক্ষর শিক্ষা', route: AppRoutes.arabicAlphabet),
      Feature(Icons.auto_stories, 'কানজুল ঈমান', route: '/kanzul-iman'),
      Feature(
        Icons.calendar_month,
        'ক্যালেন্ডার',
        route: AppRoutes.bengaliCalendar,
      ),
      Feature(Icons.menu_book, 'বাণী', route: AppRoutes.bani),
      Feature(Icons.volunteer_activism, 'দান', route: AppRoutes.donation),
      Feature(
        Icons.contact_phone_outlined,
        'যোগাযোগ',
        route: AppRoutes.contact,
      ),
      Feature(Icons.menu_book, 'জীবনী', route: AppRoutes.lives),
      Feature(Icons.music_note, 'গজল', route: AppRoutes.gazal),
      Feature(Icons.public, 'লিংক', route: AppRoutes.links),
      Feature(
        Icons.explore_outlined,
        'কিবলা ফাইন্ডার',
        englishLabel: 'Qibla Finder',
        route: AppRoutes.qibla,
      ),
    ],
  );
  Widget _quote() => Builder(
    builder: (context) {
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pushNamed(context, AppRoutes.bani),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.format_quote, color: gold, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'আল্লাহর স্মরণেই অন্তরের প্রকৃত প্রশান্তি নিহিত।',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: dark ? const Color(0xFFF1F7F4) : deepGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: dark ? const Color(0xFF8DE0C2) : emerald),
              ],
            ),
          ),
        ),
      );
    },
  );
  String _date() {
    final d = DateTime.now();
    final value = '${d.day}/${d.month}/${d.year}';
    if (_language == Language.english) return value;
    const western = '0123456789';
    const bengali = '০১২৩৪৫৬৭৮৯';
    return value.split('').map((character) {
      final index = western.indexOf(character);
      return index == -1 ? character : bengali[index];
    }).join();
  }
}

class Header extends StatelessWidget {
  const Header(this.title, this.action, {this.onTap, super.key});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext c) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(c).textTheme.titleLarge,
        ),
      ),
      if (action != null) ...[
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onTap,
          child: Text(
            action!,
            style: TextStyle(
              color: Theme.of(c).brightness == Brightness.dark
                  ? const Color(0xFF8DE0C2)
                  : emerald,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ],
  );
}

class Feature extends StatelessWidget {
  const Feature(
    this.icon,
    this.label, {
    required this.route,
    this.englishLabel,
    super.key,
  });
  final IconData icon;
  final String label;
  final String? englishLabel;
  final String route;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = dark ? const Color(0xFFF1F7F4) : deepGreen;
    final iconColor = dark ? const Color(0xFF8DE0C2) : emerald;
    final dashboardState = context.findAncestorStateOfType<_DashboardState>();
    final displayLabel =
        (dashboardState?._language ?? appLanguage) == Language.english
        ? (englishLabel ??
              switch (route) {
                AppRoutes.about => 'Darbar Info',
                AppRoutes.prayer => 'Prayer',
                AppRoutes.weather => 'Weather',
                AppRoutes.namaz => 'Prayer Learning',
                AppRoutes.bengaliCalendar => 'Calendar',
                AppRoutes.bani => 'Bani',
                AppRoutes.donation => 'Donation',
                AppRoutes.contact => 'Contact',
                AppRoutes.lives => 'Biography',
                AppRoutes.gazal => 'Gazal',
                AppRoutes.links => 'Links',
                AppRoutes.notices => 'Notices',
                AppRoutes.quran => 'The Holy Quran',
                '/kanzul-iman' => 'Kanzul Iman',
                _ => label,
              })
        : label;
    return Card(
      elevation: 1,
      shadowColor: emerald.withAlpha(35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: dark ? const Color(0xFF8DE0C2) : const Color(0x99D4AF37),
          width: 1.1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (route == '/kanzul-iman') {
            launchUrl(
              Uri.parse('https://drive.google.com/file/d/1zgR1hensyiVHU2h0wk-Wmlsfbayx-UdR/view?usp=sharing'),
              mode: LaunchMode.externalApplication,
            );
          } else if (route == AppRoutes.quran) {
            // Open Quran directly so route lookup or other dashboard work
            // cannot delay the tap response.
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => QuranScreen(english: appLanguage == Language.english),
              ),
            );
          } else if (route == AppRoutes.arabicAlphabet) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ArabicAlphabetScreen()),
            );
          } else {
            Navigator.pushNamed(context, route);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0x268DE0C2)
                      : const Color(0x12075B43),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                displayLabel,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: labelColor,
                ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Map<String, String> homePrayerTimes = const {};

class PrayerCard extends StatefulWidget {
  const PrayerCard({super.key});
  @override
  State<PrayerCard> createState() => _PrayerCardState();
}

class RamadanChartScreen extends StatelessWidget {
  const RamadanChartScreen({required this.language, super.key});
  final Language language;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        language == Language.bengali ? 'রমজান চার্ট - ২০২৭' : 'Ramadan Chart',
      ),
      leading: const BackButton(),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        RamadanChartCard(
          language: language,
          openDetails: false,
          initiallyExpanded: true,
        ),
      ],
    ),
  );
}

class RamadanChartCard extends StatefulWidget {
  const RamadanChartCard({
    required this.language,
    this.openDetails = true,
    this.initiallyExpanded = false,
    super.key,
  });
  final Language language;
  final bool openDetails;
  final bool initiallyExpanded;
  @override
  State<RamadanChartCard> createState() => _RamadanChartCardState();
}

class _RamadanChartCardState extends State<RamadanChartCard> {
  late final int year = DateTime.now().year + 1;
  bool expanded = false;
  bool loading = false;
  Map<int, Map<String, String>> apiRows = {};

  @override
  void initState() {
    super.initState();
    expanded = widget.initiallyExpanded;
    _loadRamadanData();
  }

  DateTime get _start {
    // Calculated Ramadan dates used by the reference timetable for Kolkata.
    if (year == 2027) return DateTime(2027, 2, 8);
    if (year == 2028) return DateTime(2028, 1, 28);
    return DateTime(year, 2, 8).subtract(Duration(days: (year - 2027) * 10));
  }

  Future<void> _loadRamadanData() async {
    if (mounted) setState(() => loading = true);
    final result = <int, Map<String, String>>{};
    try {
      final months = <DateTime>{
        _start,
        DateTime(_start.year, _start.month + 1, 1),
      };
      for (final month in months) {
        final uri = Uri.parse(
          'https://api.aladhan.com/v1/calendar/${month.year}/${month.month}?latitude=21.88&longitude=88.18&method=1&school=1',
        );
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 15));
        if (response.statusCode != 200) continue;
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        for (final item in (body['data'] as List<dynamic>)) {
          final date = DateTime.parse(
            (item['date']['gregorian']['date'] as String)
                .split('-')
                .reversed
                .join('-'),
          );
          final day = date.difference(_start).inDays + 1;
          if (day < 1 || day > 30) continue;
          final timings = Map<String, dynamic>.from(item['timings'] as Map);
          result[day] = {
            for (final key in [
              'Fajr',
              'Sunrise',
              'Dhuhr',
              'Asr',
              'Maghrib',
              'Isha',
            ])
              key: _formatApiTime(timings[key]?.toString()),
          };
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        apiRows = result;
        loading = false;
      });
    }
  }

  String _formatApiTime(String? raw) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw ?? '');
    if (match == null) return '--:--';
    final hour = int.parse(match.group(1)!);
    return '${(hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0')}:${match.group(2)} ${hour >= 12 ? 'PM' : 'AM'}';
  }

  String _time(int baseMinutes, int day, {int drift = 0}) {
    final total = baseMinutes + (day * drift);
    final hour = (total ~/ 60) % 24;
    final minute = total % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  String _apiOrFallback(int day, String key, int base, int drift) =>
      apiRows[day]?[key] ?? _time(base, day, drift: drift);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: widget.openDetails
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          RamadanChartScreen(language: widget.language),
                    ),
                  )
                : () => setState(() => expanded = !expanded),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [emerald, Color(0xFF0C7B5A)]),
              ),
              child: Row(
                children: [
                  const Icon(Icons.nightlight_round, color: gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.language == Language.bengali
                          ? 'রমজান চার্ট - ২০২৭'
                          : 'Ramadan Chart - $year',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white),
                ],
              ),
            ),
          ),
          if (expanded) _table(dark),
        ],
      ),
    );
  }

  Widget _table(bool dark) {
    final today = DateTime.now();
    final headerStyle = TextStyle(
      color: dark ? Colors.white : deepGreen,
      fontSize: 11,
      fontWeight: FontWeight.w800,
    );
    final cellStyle = TextStyle(
      color: dark ? Colors.white70 : Colors.black87,
      fontSize: 10,
      fontWeight: FontWeight.w600,
    );
    final columns = ['Day', 'Date', 'Islamic date', 'Shehri', 'Iftar'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 332,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (loading) const LinearProgressIndicator(color: gold),
            Container(
              color: gold.withAlpha(45),
              child: Row(
                children: [
                  for (final value in columns)
                    _cell(
                      value,
                      headerStyle,
                      width: value == 'Islamic date' ? 92 : 60,
                    ),
                ],
              ),
            ),
            for (var day = 1; day <= 30; day++)
              Container(
                decoration: BoxDecoration(
                  color:
                      _start.add(Duration(days: day - 1)).year == today.year &&
                          _start.add(Duration(days: day - 1)).month ==
                              today.month &&
                          _start.add(Duration(days: day - 1)).day == today.day
                      ? (dark
                            ? const Color(0xFF4D3D00)
                            : const Color(0xFFFFE7A3))
                      : (day.isOdd
                            ? (dark
                                  ? const Color(0xFF111111)
                                  : const Color(0xFFFFFBF0))
                            : null),
                  border:
                      _start.add(Duration(days: day - 1)).year == today.year &&
                          _start.add(Duration(days: day - 1)).month ==
                              today.month &&
                          _start.add(Duration(days: day - 1)).day == today.day
                      ? Border.all(color: gold, width: 2)
                      : null,
                ),
                child: Row(
                  children: [
                    _cell('$day', cellStyle, width: 60),
                    _cell(
                      '${_start.add(Duration(days: day - 1)).day.toString().padLeft(2, '0')}/${_start.add(Duration(days: day - 1)).month.toString().padLeft(2, '0')}',
                      cellStyle,
                      width: 60,
                    ),
                    _cell(
                      '$day Ramadan ${year == 2027 ? 1448 : 1449}',
                      cellStyle,
                      width: 92,
                    ),
                    _cell(
                      _apiOrFallback(day, 'Fajr', 293, -1),
                      cellStyle,
                      width: 60,
                    ),
                    _cell(
                      _apiOrFallback(day, 'Maghrib', 1049, 1),
                      cellStyle,
                      width: 60,
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(
                '★ 27th Ramadan: Laylat al-Qadr • Dates may vary by local moon sighting.',
                style: TextStyle(
                  color: dark ? Colors.white60 : Colors.grey,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(String value, TextStyle style, {double width = 60}) => SizedBox(
    width: width,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
      child: Text(
        value,
        style: style,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

class _PrayerCardState extends State<PrayerCard> {
  static const _fallback = <String, String>{
    'Fajr': '04:43 AM',
    'Dhuhr': '11:27 AM',
    'Asr': '03:16 PM',
    'Maghrib': '04:52 PM',
    'Isha': '06:11 PM',
  };
  Map<String, String> times = _fallback;
  Timer? _countdownTimer;
  DateTime _now = DateTime.now();
  // Kulpi fallback coordinates (used only when GPS is unavailable).
  double _latitude = 22.08;
  double _longitude = 88.24;
  static const _prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  static const _prayerLabelsBn = ['ফজর', 'যোহর', 'আসর', 'মাগরিব', 'এশা'];
  static const _prayerLabelsEn = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  bool get _english => appLanguage == Language.english;
  List<String> get _prayerLabels =>
      _english ? _prayerLabelsEn : _prayerLabelsBn;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _load();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  int _minutes(String value) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return 0;
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final pm = match.group(3)!.toUpperCase() == 'PM';
    if (pm && hour != 12) hour += 12;
    if (!pm && hour == 12) hour = 0;
    return hour * 60 + minute;
  }

  List<DateTime> _prayerDates() {
    final midnight = DateTime(_now.year, _now.month, _now.day);
    return [
      for (final key in _prayerKeys)
        midnight.add(
          Duration(minutes: _minutes(times[key] ?? _fallback[key]!)),
        ),
    ];
  }

  ({String name, String time, Duration remaining, double progress})
  _nextPrayer() {
    final dates = _prayerDates();
    var previous = DateTime(_now.year, _now.month, _now.day);
    for (var i = 0; i < dates.length; i++) {
      if (dates[i].isAfter(_now)) {
        final total = dates[i].difference(previous).inSeconds;
        final left = dates[i].difference(_now).inSeconds;
        return (
          name: _prayerLabels[i],
          time: times[_prayerKeys[i]]!,
          remaining: Duration(seconds: left),
          progress: (1 - left / total).clamp(0.0, 1.0),
        );
      }
      previous = dates[i];
    }
    final tomorrow = dates.first.add(const Duration(days: 1));
    final total = tomorrow.difference(dates.last).inSeconds;
    final left = tomorrow.difference(_now).inSeconds;
    return (
      name: _prayerLabels.first,
      time: times[_prayerKeys.first]!,
      remaining: Duration(seconds: left),
      progress: (1 - left / total).clamp(0.0, 1.0),
    );
  }

  String _bengaliDigits(String value) => value.replaceAllMapped(
    RegExp(r'\d'),
    (m) => '০১২৩৪৫৬৭৮৯'[int.parse(m.group(0)!)],
  );

  String _countdownText(Duration value) {
    final hours = value.inHours.toString().padLeft(2, '0');
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    if (_english) return '$hours hours $minutes minutes remaining';
    return '${_bengaliDigits(hours)} ঘণ্টা ${_bengaliDigits(minutes)} মিনিট বাকি';
  }

  Future<void> _load() async {
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
          );
          _latitude = position.latitude;
          _longitude = position.longitude;
        }
      }
    } catch (_) {}
    final date = DateTime.now();
    final value =
        '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
    try {
      final response = await http
          .get(
            Uri.parse(
              'https://api.aladhan.com/v1/timings/$value?latitude=$_latitude&longitude=$_longitude&method=1&school=1',
            ),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final data =
          (jsonDecode(response.body) as Map<String, dynamic>)['data']['timings']
              as Map;
      final parsed = <String, String>{};
      for (final key in _fallback.keys) {
        final match = RegExp(r'^(\d{1,2}):(\d{2})')
            .firstMatch(data[key]?.toString() ?? '');
        if (match == null) continue;
        final hour = int.parse(match.group(1)!);
        parsed[key] =
            '${(hour % 12 == 0 ? 12 : hour % 12).toString().padLeft(2, '0')}:${match.group(2)} ${hour >= 12 ? 'PM' : 'AM'}';
      }
      if (mounted) {
        setState(() {
          times = {..._fallback, ...parsed};
          homePrayerTimes = {
            '05:00 AM': times['Fajr']!,
            '01:15 PM': times['Dhuhr']!,
            '04:30 PM': times['Asr']!,
            '06:05 PM': times['Maghrib']!,
            '07:30 PM': times['Isha']!,
          };
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext c) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    final next = _nextPrayer();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: gold.withAlpha(90))),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 58,
                      height: 58,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: next.progress,
                            strokeWidth: 6,
                            backgroundColor: gold.withAlpha(45),
                            color: gold,
                          ),
                          const Icon(Icons.access_time, size: 21, color: gold),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 220,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _english
                                ? 'Next prayer: ${next.name}'
                                : 'পরবর্তী নামাজ: ${next.name}',
                            style: TextStyle(
                              color: dark ? Colors.white : deepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${next.time}  •  ${_countdownText(next.remaining)}',
                            style: TextStyle(
                              color: dark ? Colors.white70 : Colors.grey,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 14,
              spacing: 12,
              children: [
                for (var i = 0; i < _prayerKeys.length; i++)
                  Prayer(
                    _prayerLabels[i],
                    times[_prayerKeys[i]] ?? _fallback[_prayerKeys[i]]!,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class Prayer extends StatelessWidget {
  const Prayer(this.name, this.time, {super.key});
  final String name;
  final String time;
  @override
  Widget build(BuildContext c) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    return Column(
      children: [
        const Icon(Icons.wb_sunny_outlined, size: 20, color: gold),
        const SizedBox(height: 6),
        Text(
          name,
          style: TextStyle(
            fontSize: 12,
            color: dark ? const Color(0xFFF1F7F4) : deepGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          homePrayerTimes[time] ?? time,
          style: TextStyle(
            fontSize: 10,
            color: dark ? Colors.white70 : Colors.grey,
          ),
        ),
      ],
    );
  }
}

class FirebaseNotice extends StatelessWidget {
  const FirebaseNotice({required this.language, super.key});
  final Language language;

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return Card(child: ListTile(title: Text(language == Language.english ? 'No notices available' : 'কোনো নোটিশ নেই')));
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('notices').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Notice stream error: ${snapshot.error}');
          return Card(child: ListTile(title: Text(language == Language.english ? 'Unable to load notices' : 'নোটিশ লোড করা যায়নি')));
        }
        if (!snapshot.hasData) {
          return const Card(child: ListTile(title: Text('লোড হচ্ছে…')));
        }
        final docs = snapshot.data!.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList()
          ..sort(compareNoticesNewestFirst);
        if (docs.isEmpty) {
          return Card(child: ListTile(title: Text(language == Language.english ? 'No notices available' : 'কোনো নোটিশ নেই')));
        }
        final data = docs.first;
        final title = (data['noticeTitle'] ?? data['title'] ?? data['name'] ?? data['label'] ?? data['heading'] ?? data['notice'] ?? data['message'] ?? data['body'] ?? data['text'] ?? data['content'] ?? data['description'] ?? '').toString().trim();
        final date = noticeDateValue(data['dateAdded'] ?? data['date']);
        final dateText = date == null
            ? data['date']?.toString()
            : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Card(child: ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0x1AD4AF37), child: Icon(Icons.campaign_outlined, color: gold)),
          title: Text(title.isEmpty ? (language == Language.english ? 'No notices available' : 'কোনো নোটিশ নেই') : title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: dark ? const Color(0xFFF1F7F4) : deepGreen)),
          subtitle: dateText == null ? null : Text(dateText),
          trailing: Icon(Icons.chevron_right, color: dark ? const Color(0xFF8DE0C2) : emerald),
          onTap: () => Navigator.pushNamed(context, AppRoutes.notices),
        ));
      },
    );
  }
}

class LegacyFirebaseNotice extends StatelessWidget {
  const LegacyFirebaseNotice({required this.language, super.key});
  final Language language;
  Future<List<Map<String, dynamic>>> _loadNotices() async {
    final prefs = await SharedPreferences.getInstance();
    final fresh = <Map<String, dynamic>>[];
    final notices = <Map<String, dynamic>>[];
    for (final collection in const ['notices', 'notifications', 'notice']) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection(collection)
            .limit(50)
            .get();
        final rows = snap.docs
            .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
            .toList();
        // The notices page uses the `notices` collection. Prefer it so an
        // unrelated notification cannot hide the latest actual notice.
        if (collection == 'notices') notices.addAll(rows);
        fresh.addAll(rows);
      } catch (_) {}
    }
    final result = notices.isNotEmpty ? notices : fresh;
    if (result.isNotEmpty) {
      return result;
    }
    // Firebase has no current notice, so do not show stale cached content.
    await prefs.remove('cache_notices');
    return <Map<String, dynamic>>[];
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadNotices(),
        builder: (context, snapshot) {
          final docs = (snapshot.data ?? []).toList()
            ..sort((a, b) {
              DateTime? dateOf(Map<String, dynamic> item) {
                final value = item['createdAt'] ?? item['updatedAt'] ??
                    item['timestamp'] ?? item['publishedAt'] ?? item['date'];
                if (value is Timestamp) return value.toDate();
                if (value is DateTime) return value;
                return DateTime.tryParse(value?.toString() ?? '');
              }
              final aDate = dateOf(a);
              final bDate = dateOf(b);
              if (aDate != null || bDate != null) {
                if (aDate == null) return 1;
                if (bDate == null) return -1;
                return bDate.compareTo(aDate);
              }
              final aOrder = int.tryParse(a['order']?.toString() ?? '') ?? 0;
              final bOrder = int.tryParse(b['order']?.toString() ?? '') ?? 0;
              return bOrder.compareTo(aOrder);
            });
          final data = docs.isNotEmpty ? docs.first : <String, dynamic>{};
          final title =
              (data['noticeTitle'] ??
                      data['title'] ??
                      data['name'] ??
                      data['label'] ??
                      data['heading'] ??
                      data['notice'] ??
                      data['message'] ??
                      data['body'] ??
                      data['text'] ??
                      data['content'] ??
                      data['description'] ??
                      '')
                  .toString()
                  .trim();
          final shown = title.isEmpty
              ? (language == Language.english
                    ? 'No notices available'
                    : 'ফাতেহার নিয়মাবলি')
              : title;
          final dark = Theme.of(context).brightness == Brightness.dark;
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 8,
              ),
              leading: const CircleAvatar(
                backgroundColor: Color(0x1AD4AF37),
                child: Icon(Icons.campaign_outlined, color: gold),
              ),
              title: Text(
                shown,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: dark ? const Color(0xFFF1F7F4) : deepGreen,
                ),
              ),
              subtitle: data['date'] == null
                  ? null
                  : Text(data['date'].toString()),
              trailing: Icon(
                Icons.chevron_right,
                color: dark ? const Color(0xFF8DE0C2) : emerald,
              ),
              onTap: data.isEmpty
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FirestoreContentScreen(
                            collectionName: 'notices',
                            title: language == Language.english
                                ? 'Notices'
                                : 'নোটিশ',
                            icon: Icons.notifications_outlined,
                          ),
                        ),
                      ),
            ),
          );
        },
      );
}

class Notice extends StatelessWidget {
  const Notice({required this.language, super.key});
  final Language language;
  @override
  Widget build(BuildContext c) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: const CircleAvatar(
        backgroundColor: Color(0x1AD4AF37),
        child: Icon(Icons.campaign_outlined, color: gold),
      ),
      title: Text(
        language == Language.english
            ? 'Welcome to our official Darbar app'
            : 'আমাদের অফিসিয়াল দরবার অ্যাপে স্বাগতম',
        style: const TextStyle(fontWeight: FontWeight.w700, color: deepGreen),
      ),
      subtitle: const Text('29 November 2026'),
      trailing: const Icon(Icons.chevron_right, color: emerald),
    ),
  );
}
