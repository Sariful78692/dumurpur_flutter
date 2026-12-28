// ignore_for_file: deprecated_member_use, unused_element, unnecessary_underscores

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio/just_audio.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'dart:convert';

import '../data/quran_database.dart';
import '../data/quran_repository.dart';
import '../models/surah.dart';

final Future<List<String>> _cachedAssetLines = rootBundle
    .loadString('assets/quran/quran-uthmani.txt')
    .then((text) => text.split(RegExp(r'\r?\n')).where((line) => line.trim().isNotEmpty).toList());

Future<List<String>> _assetLines() => _cachedAssetLines;

// The bundled database contains the number for some installations. Keep the
// canonical names here so both database and web/asset Quran screens behave the
// same way without changing the stored Quran data.
const _surahNames = <String>[
  'Al-Fatihah',
  'Al-Baqarah',
  'Aal-E-Imran',
  'An-Nisa',
  'Al-Maidah',
  'Al-Anam',
  'Al-Araf',
  'Al-Anfal',
  'At-Tawbah',
  'Yunus',
  'Hud',
  'Yusuf',
  'Ar-Rad',
  'Ibrahim',
  'Al-Hijr',
  'An-Nahl',
  'Al-Isra',
  'Al-Kahf',
  'Maryam',
  'Ta-Ha',
  'Al-Anbiya',
  'Al-Hajj',
  'Al-Muminun',
  'An-Nur',
  'Al-Furqan',
  'Ash-Shuara',
  'An-Naml',
  'Al-Qasas',
  'Al-Ankabut',
  'Ar-Rum',
  'Luqman',
  'As-Sajdah',
  'Al-Ahzab',
  'Saba',
  'Fatir',
  'Ya-Sin',
  'As-Saffat',
  'Sad',
  'Az-Zumar',
  'Ghafir',
  'Fussilat',
  'Ash-Shura',
  'Az-Zukhruf',
  'Ad-Dukhan',
  'Al-Jathiyah',
  'Al-Ahqaf',
  'Muhammad',
  'Al-Fath',
  'Al-Hujurat',
  'Qaf',
  'Adh-Dhariyat',
  'At-Tur',
  'An-Najm',
  'Al-Qamar',
  'Ar-Rahman',
  'Al-Waqiah',
  'Al-Hadid',
  'Al-Mujadilah',
  'Al-Hashr',
  'Al-Mumtahanah',
  'As-Saff',
  'Al-Jumuah',
  'Al-Munafiqun',
  'At-Taghabun',
  'At-Talaq',
  'At-Tahrim',
  'Al-Mulk',
  'Al-Qalam',
  'Al-Haqqah',
  'Al-Maarij',
  'Nuh',
  'Al-Jinn',
  'Al-Muzzammil',
  'Al-Muddaththir',
  'Al-Qiyamah',
  'Al-Insan',
  'Al-Mursalat',
  'An-Naba',
  'An-Naziat',
  'Abasa',
  'At-Takwir',
  'Al-Infitar',
  'Al-Mutaffifin',
  'Al-Inshiqaq',
  'Al-Buruj',
  'At-Tariq',
  'Al-Ala',
  'Al-Ghashiyah',
  'Al-Fajr',
  'Al-Balad',
  'Ash-Shams',
  'Al-Layl',
  'Ad-Duha',
  'Ash-Sharh',
  'At-Tin',
  'Al-Alaq',
  'Al-Qadr',
  'Al-Bayyinah',
  'Az-Zalzalah',
  'Al-Adiyat',
  'Al-Qariah',
  'At-Takathur',
  'Al-Asr',
  'Al-Humazah',
  'Al-Fil',
  'Quraysh',
  'Al-Maun',
  'Al-Kawthar',
  'Al-Kafirun',
  'An-Nasr',
  'Al-Masad',
  'Al-Ikhlas',
  'Al-Falaq',
  'An-Nas',
];
const _bengaliSurahNames = <int, String>{
  1: 'আল-ফাতিহা',
  2: 'আল-বাকারা',
  3: 'আলে ইমরান',
  4: 'আন-নিসা',
  5: 'আল-মায়িদা',
  6: 'আল-আনআম',
  7: 'আল-আরাফ',
  8: 'আল-আনফাল',
  9: 'আত-তাওবা',
  10: 'ইউনুস',
  11: 'হুদ',
  12: 'ইউসুফ',
  18: 'আল-কাহফ',
  19: 'মারইয়াম',
  20: 'ত্বা-হা',
  36: 'ইয়াসিন',
  55: 'আর-রহমান',
  56: 'আল-ওয়াকিয়া',
  67: 'আল-মুলক',
  78: 'আন-নাবা',
  112: 'আল-ইখলাস',
  113: 'আল-ফালাক',
  114: 'আন-নাস',
};

String _localizedSurahName(Surah surah, bool english) {
  final fallback = surah.surahNumber <= _surahNames.length
      ? _surahNames[surah.surahNumber - 1]
      : 'Surah ${surah.surahNumber}';
  if (english) {
    return (surah.englishName?.trim().isNotEmpty ?? false)
        ? surah.englishName!
        : fallback;
  }
  final stored = surah.bengaliName.trim();
  // Older bundled rows are saved as “সূরা 1”; use the real name when that is
  // all the row contains, while preserving any richer imported Bengali name.
  final hasBengaliText = RegExp(r'[\u0980-\u09FF]').hasMatch(stored);
  if (stored.isNotEmpty && hasBengaliText && !RegExp(r'\d').hasMatch(stored)) {
    return stored.replaceFirst(RegExp(r'^সূরা'), 'সুরা');
  }
  return 'সুরা ${_bengaliSurahNames[surah.surahNumber] ?? surah.surahNumber}';
}

Future<List<Surah>> _assetSurahs() async {
  final lines = await _assetLines();
  final counts = <int, int>{};
  for (final line in lines) {
    final parts = line.split('|');
    final number = parts.isNotEmpty ? int.tryParse(parts.first) : null;
    if (number != null) counts[number] = (counts[number] ?? 0) + 1;
  }
  return counts.entries
      .map(
        (entry) => Surah(
          id: entry.key,
          surahNumber: entry.key,
          arabicName: 'Surah ${entry.key}',
          bengaliName: 'Surah ${entry.key}',
          ayahCount: entry.value,
          sortOrder: entry.key,
        ),
      )
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
}

class AudioSettingsScreen extends StatefulWidget {
  const AudioSettingsScreen({super.key});

  @override
  State<AudioSettingsScreen> createState() => _AudioSettingsScreenState();
}

class _AudioSettingsScreenState extends State<AudioSettingsScreen> {
  String _reciter = 'Alafasy_128kbps';
  double _speed = 1.0;
  double _volume = 1.0;
  bool _autoNext = true;
  static const reciters = <String, String>{
    'Alafasy_128kbps': 'Mishary Alafasy',
    'Husary_64kbps': 'Mahmoud Al-Husary',
    'Abdul_Basit_Murattal_192kbps': 'Abdul Basit',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _reciter = prefs.getString('quran_reciter') ?? _reciter;
      _speed = prefs.getDouble('quran_playback_speed') ?? 1.0;
      _volume = prefs.getDouble('quran_volume') ?? 1.0;
      _autoNext = prefs.getBool('quran_auto_next') ?? true;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_reciter', _reciter);
    await prefs.setDouble('quran_playback_speed', _speed);
    await prefs.setDouble('quran_volume', _volume);
    await prefs.setBool('quran_auto_next', _autoNext);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Audio Settings')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Reciter', style: TextStyle(fontWeight: FontWeight.bold)),
        DropdownButton<String>(
          isExpanded: true,
          value: _reciter,
          items: reciters.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              setState(() => _reciter = v);
              _save();
            }
          },
        ),
        const SizedBox(height: 20),
        Text(
          'Playback speed: ${_speed}x',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Slider(
          value: _speed,
          min: 1.0,
          max: 1.5,
          divisions: 2,
          label: '${_speed}x',
          onChanged: (v) {
            setState(() => _speed = v);
            _save();
          },
        ),
        Text(
          'Volume: ${(_volume * 100).round()}%',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        Slider(
          value: _volume,
          onChanged: (v) {
            setState(() => _volume = v);
            _save();
          },
        ),
        SwitchListTile(
          title: const Text('Auto-play next ayah'),
          value: _autoNext,
          onChanged: (v) {
            setState(() => _autoNext = v);
            _save();
          },
        ),
      ],
    ),
  );
}

Future<List<Map<String, Object?>>> _assetAyahs(int surahNumber) async {
  final lines = await _assetLines();
  return lines
      .map((line) => line.split('|'))
      .where(
        (parts) => parts.length >= 3 && int.tryParse(parts[0]) == surahNumber,
      )
      .map(
        (parts) => <String, Object?>{
          'ayah_number': int.parse(parts[1]),
          'arabic_text': parts.sublist(2).join('|').trim(),
        },
      )
      .toList();
}

class QuranScreen extends StatefulWidget {
  const QuranScreen({required this.english, super.key});
  final bool english;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  final QuranRepository _repository = QuranRepository(QuranDatabase());
  late Future<List<Surah>> _surahs;
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _surahs = kIsWeb ? _assetSurahs() : _repository.getSurahs();
  }

  Future<void> _showBookmarks() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getStringList('quran_bookmarks') ?? const <String>[];
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bookmarks'),
        content: keys.isEmpty
            ? const Text('এখনও কোনো আয়াত bookmark করা হয়নি।')
            : SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: keys
                      .map(
                        (key) => ListTile(
                          leading: const Icon(Icons.bookmark),
                          title: Text('Surah ${key.split(':').first}'),
                          subtitle: Text('Ayah ${key.split(':').last}'),
                          onTap: () {
                            final parts = key.split(':');
                            final surahNumber = int.tryParse(parts.first);
                            final ayahNumber = int.tryParse(parts.last);
                            if (surahNumber == null || ayahNumber == null) {
                              return;
                            }
                            Navigator.pop(context);
                            _surahs.then((items) {
                              if (!context.mounted) return;
                              final matches = items.where(
                                (item) => item.surahNumber == surahNumber,
                              );
                              if (matches.isNotEmpty) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AyahScreen(
                                      repository: _repository,
                                      surah: matches.first,
                                      english: widget.english,
                                      initialAyah: ayahNumber,
                                    ),
                                  ),
                                );
                              }
                            });
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('বন্ধ করুন'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchController.clear();
            }),
            icon: Icon(_searching ? Icons.close : Icons.search),
            tooltip: 'Search',
          ),
          IconButton(
            onPressed: _showBookmarks,
            icon: const Icon(Icons.bookmarks),
            tooltip: 'Bookmarks',
          ),
          IconButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AudioSettingsScreen()),
            ),
            icon: const Icon(Icons.settings),
            tooltip: 'Audio settings',
          ),
          IconButton(
            tooltip: 'কানজুল ঈমান পড়ুন',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => launchUrl(
              Uri.parse(
                'https://drive.google.com/file/d/1zgR1hensyiVHU2h0wk-Wmlsfbayx-UdR/view?usp=sharing',
              ),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search surah...',
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              )
            : Text(widget.english ? 'Quran' : 'কুরআন শরীফ'),
        leading: const BackButton(),
      ),
      body: FutureBuilder<List<Surah>>(
        future: _surahs,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Quran data could not be loaded.\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            );
          }
          final query = _searchController.text.trim().toLowerCase();
          final surahs = (snapshot.data ?? const <Surah>[])
              .where(
                (surah) =>
                    query.isEmpty ||
                    surah.surahNumber.toString() == query ||
                    surah.bengaliName.toLowerCase().contains(query) ||
                    (surah.englishName ?? '').toLowerCase().contains(query) ||
                    surah.arabicName.contains(query),
              )
              .toList();
          if (surahs.isEmpty) {
            return const Center(
              child: Text('Quran content will be added in the next step.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: surahs.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final surah = surahs[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('${surah.surahNumber}')),
                  title: Text(_localizedSurahName(surah, widget.english)),
                  subtitle: Text(
                    widget.english
                        ? '${surah.englishName ?? ''} • ${surah.ayahCount} ayahs'
                        : 'আয়াত ${surah.ayahCount}',
                  ),
                  trailing: Text(
                    surah.arabicName,
                    textDirection: TextDirection.rtl,
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AyahScreen(
                        repository: _repository,
                        surah: surah,
                        english: widget.english,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ArabicAlphabetScreen extends StatefulWidget {
  const ArabicAlphabetScreen({super.key});

  @override
  State<ArabicAlphabetScreen> createState() => _ArabicAlphabetScreenState();
}

class _ArabicAlphabetScreenState extends State<ArabicAlphabetScreen> {
  final FlutterTts _tts = FlutterTts();
  final QuranRepository _repository = QuranRepository(QuranDatabase());
  late final Future<List<Map<String, Object?>>> _lettersFuture;
  int? _speakingIndex;

  static const _fallbackLetters = <Map<String, Object?>>[
    {'letter': 'ا', 'name_bn': 'আলিফ', 'sound_bn': 'আ'},
    {'letter': 'ب', 'name_bn': 'বা', 'sound_bn': 'ব'},
    {'letter': 'ت', 'name_bn': 'তা', 'sound_bn': 'ত'},
    {'letter': 'ث', 'name_bn': 'ছা', 'sound_bn': 'ছ/স'},
    {'letter': 'ج', 'name_bn': 'জীম', 'sound_bn': 'জ'},
    {'letter': 'ح', 'name_bn': 'হা', 'sound_bn': 'হ'},
    {'letter': 'خ', 'name_bn': 'খা', 'sound_bn': 'খ'},
    {'letter': 'د', 'name_bn': 'দাল', 'sound_bn': 'দ'},
    {'letter': 'ذ', 'name_bn': 'যাল', 'sound_bn': 'য/জ'},
    {'letter': 'ر', 'name_bn': 'রা', 'sound_bn': 'র'},
    {'letter': 'ز', 'name_bn': 'ঝা', 'sound_bn': 'জ'},
    {'letter': 'س', 'name_bn': 'সীন', 'sound_bn': 'স'},
    {'letter': 'ش', 'name_bn': 'শীন', 'sound_bn': 'শ'},
    {'letter': 'ص', 'name_bn': 'স্বাদ', 'sound_bn': 'স'},
    {'letter': 'ض', 'name_bn': 'দ্বাদ', 'sound_bn': 'দ'},
    {'letter': 'ط', 'name_bn': 'ত্বা', 'sound_bn': 'ত'},
    {'letter': 'ظ', 'name_bn': 'য্বা', 'sound_bn': 'য'},
    {'letter': 'ع', 'name_bn': 'আইন', 'sound_bn': 'গলার ধ্বনি'},
    {'letter': 'غ', 'name_bn': 'গইন', 'sound_bn': 'গ'},
    {'letter': 'ف', 'name_bn': 'ফা', 'sound_bn': 'ফ'},
    {'letter': 'ق', 'name_bn': 'ক্বাফ', 'sound_bn': 'ক'},
    {'letter': 'ك', 'name_bn': 'কাফ', 'sound_bn': 'ক'},
    {'letter': 'ل', 'name_bn': 'লাম', 'sound_bn': 'ল'},
    {'letter': 'م', 'name_bn': 'মীম', 'sound_bn': 'ম'},
    {'letter': 'ن', 'name_bn': 'নূন', 'sound_bn': 'ন'},
    {'letter': 'ه', 'name_bn': 'হা', 'sound_bn': 'হ'},
    {'letter': 'و', 'name_bn': 'ওয়াও', 'sound_bn': 'ও/উ'},
    {'letter': 'ي', 'name_bn': 'ইয়া', 'sound_bn': 'ই/য়'},
  ];

  @override
  void initState() {
    super.initState();
    // sqflite web does not provide the native database implementation. Use
    // the bundled alphabet on web to avoid repeated browser resource errors.
    _lettersFuture = kIsWeb
        ? Future<List<Map<String, Object?>>>.value(_fallbackLetters)
        : _repository.getArabicAlphabet().catchError((_) => _fallbackLetters);
  }

  /* static const letters = <Map<String, String>>[
    {'letter': 'ا', 'name': 'আলিফ', 'sound': 'আ'},
    {'letter': 'ب', 'name': 'বা', 'sound': 'ব'},
    {'letter': 'ت', 'name': 'তা', 'sound': 'ত'},
    {'letter': 'ث', 'name': 'ছা', 'sound': 'ছ/স'},
    {'letter': 'ج', 'name': 'জীম', 'sound': 'জ'},
    {'letter': 'ح', 'name': 'হা', 'sound': 'হ'},
    {'letter': 'خ', 'name': 'খা', 'sound': 'খ'},
    {'letter': 'د', 'name': 'দাল', 'sound': 'দ'},
    {'letter': 'ذ', 'name': 'যাল', 'sound': 'য/জ'},
    {'letter': 'ر', 'name': 'রা', 'sound': 'র'},
    {'letter': 'ز', 'name': 'ঝা', 'sound': 'জ'},
    {'letter': 'س', 'name': 'সীন', 'sound': 'স'},
    {'letter': 'ش', 'name': 'শীন', 'sound': 'শ'},
    {'letter': 'ص', 'name': 'স্বাদ', 'sound': 'স'},
    {'letter': 'ض', 'name': 'দ্বাদ', 'sound': 'দ'},
    {'letter': 'ط', 'name': 'ত্বা', 'sound': 'ত'},
    {'letter': 'ظ', 'name': 'য্বা', 'sound': 'য'},
    {'letter': 'ع', 'name': 'আইন', 'sound': 'গলার ধ্বনি'},
    {'letter': 'غ', 'name': 'গইন', 'sound': 'গ'},
    {'letter': 'ف', 'name': 'ফা', 'sound': 'ফ'},
    {'letter': 'ق', 'name': 'ক্বাফ', 'sound': 'ক'},
    {'letter': 'ك', 'name': 'কাফ', 'sound': 'ক'},
    {'letter': 'ل', 'name': 'লাম', 'sound': 'ল'},
    {'letter': 'م', 'name': 'মীম', 'sound': 'ম'},
    {'letter': 'ن', 'name': 'নূন', 'sound': 'ন'},
    {'letter': 'ه', 'name': 'হা', 'sound': 'হ'},
    {'letter': 'و', 'name': 'ওয়াও', 'sound': 'ও/উ'},
    {'letter': 'ي', 'name': 'ইয়া', 'sound': 'ই/য়'},
  ]; */

  Future<void> _speak(int index, Map<String, Object?> item) async {
    setState(() => _speakingIndex = index);
    try {
      await _tts.stop();
      try {
        await _tts.setLanguage('ar-SA');
      } catch (_) {
        await _tts.setLanguage('ar');
      }
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.35);
      await _tts.speak(item['letter'] as String);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('উচ্চারণ চালু করা যায়নি।')),
        );
      }
    } finally {
      if (mounted) setState(() => _speakingIndex = null);
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('আরবি অক্ষর শিক্ষা'),
          leading: const BackButton(),
        ),
        body: FutureBuilder<List<Map<String, Object?>>>(
          future: _lettersFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || snapshot.data == null) {
              return const Center(child: Text('আরবি অক্ষরের তথ্য পাওয়া যায়নি।'));
            }
            final letters = snapshot.data!;
            return Column(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 190,
          ),
          itemCount: letters.length,
          itemBuilder: (context, index) {
            final item = letters[index];
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item['letter'] as String,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 42, height: 1.1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item['name_bn'] as String,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text('উচ্চারণ: ${item['sound_bn']}'),
                    IconButton(
                      tooltip: 'উচ্চারণ শুনুন',
                      onPressed: () => _speak(index, item),
                      icon: Icon(
                        _speakingIndex == index
                            ? Icons.volume_up
                            : Icons.play_circle_outline,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
                    ),
                  ),
                ),
                Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ArabicHarakatScreen(),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('পরের পাঠ: জোড়া অক্ষর'),
              ),
                ),
              ],
            );
          },
        ),
      );
}

class ArabicHarakatScreen extends StatefulWidget {
  const ArabicHarakatScreen({super.key});

  @override
  State<ArabicHarakatScreen> createState() => _ArabicHarakatScreenState();
}

class _ArabicHarakatScreenState extends State<ArabicHarakatScreen> {
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;

  static const _harakat = <Map<String, String>>[
    {'mark': 'َ', 'name': 'যবর / ফাতহা', 'example': 'بَ', 'sound': 'বা'},
    {'mark': 'ِ', 'name': 'যের / কাসরা', 'example': 'بِ', 'sound': 'বি'},
    {'mark': 'ُ', 'name': 'পেশ / দম্মা', 'example': 'بُ', 'sound': 'বু'},
    {'mark': 'ْ', 'name': 'জযম / সুকুন', 'example': 'بْ', 'sound': 'ব্'},
    {'mark': 'ّ', 'name': 'তাশদীদ', 'example': 'بّ', 'sound': 'ব্ব'},
    {'mark': 'ً', 'name': 'দুই যবর / ফাতহাতাইন', 'example': 'بً', 'sound': 'বান'},
    {'mark': 'ٍ', 'name': 'দুই যের / কাসরাতাইন', 'example': 'بٍ', 'sound': 'বিন'},
    {'mark': 'ٌ', 'name': 'দুই পেশ / দম্মাতাইন', 'example': 'بٌ', 'sound': 'বুন'},
  ];

  Future<void> _speak(int index, String text) async {
    setState(() => _speakingIndex = index);
    try {
      await _tts.stop();
      try {
        await _tts.setLanguage('ar-SA');
      } catch (_) {
        await _tts.setLanguage('ar');
      }
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.35);
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('উচ্চারণ চালু করা যায়নি।')),
        );
      }
    } finally {
      if (mounted) setState(() => _speakingIndex = null);
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('আরবি হরকত শিক্ষা'),
          leading: const BackButton(),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _harakat.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index == _harakat.length) {
              return FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ArabicJoinedLettersScreen(),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('পরের পাঠ: জোড়া অক্ষর'),
              );
            }
            final item = _harakat[index];
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                title: Text(item['name']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  '${item['example']}  —  উচ্চারণ: ${item['sound']}',
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 26, height: 1.5),
                ),
                trailing: IconButton(
                  tooltip: 'উচ্চারণ শুনুন',
                  onPressed: () => _speak(index, item['example']!),
                  icon: Icon(
                    _speakingIndex == index
                        ? Icons.volume_up
                        : Icons.play_circle_outline,
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class ArabicJoinedLettersScreen extends StatefulWidget {
  const ArabicJoinedLettersScreen({super.key});

  @override
  State<ArabicJoinedLettersScreen> createState() =>
      _ArabicJoinedLettersScreenState();
}

class _ArabicJoinedLettersScreenState extends State<ArabicJoinedLettersScreen> {
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;

  static const _joined = <Map<String, String>>[
    {'letters': 'ا + ب', 'word': 'اب', 'sound': 'আব'},
    {'letters': 'ب + ا', 'word': 'با', 'sound': 'বা'},
    {'letters': 'ت + ا', 'word': 'تا', 'sound': 'তা'},
    {'letters': 'م + ا', 'word': 'ما', 'sound': 'মা'},
    {'letters': 'ن + ا', 'word': 'نا', 'sound': 'না'},
    {'letters': 'ل + ا', 'word': 'لا', 'sound': 'লা'},
    {'letters': 'ك + ت + ب', 'word': 'كتب', 'sound': 'কাতাবা'},
    {'letters': 'د + ر + س', 'word': 'درس', 'sound': 'দারাসা'},
    {'letters': 'ق + ل + م', 'word': 'قلم', 'sound': 'কলম'},
    {'letters': 'و + ل + د', 'word': 'ولد', 'sound': 'ওয়ালাদ'},
    {'letters': 'ب + ا + ب', 'word': 'باب', 'sound': 'বাব'},
    {'letters': 'ن + و + ر', 'word': 'نور', 'sound': 'নূর'},
    {'letters': 'ك + ت + ا + ب', 'word': 'كتاب', 'sound': 'কিতাব'},
    {'letters': 'م + س + ج + د', 'word': 'مسجد', 'sound': 'মাসজিদ'},
    {'letters': 'ر + ب', 'word': 'رب', 'sound': 'রব'},
    {'letters': 'ح + م + د', 'word': 'حمد', 'sound': 'হামদ'},
  ];

  Future<void> _speak(int index, String word) async {
    setState(() => _speakingIndex = index);
    try {
      await _tts.stop();
      try {
        await _tts.setLanguage('ar-SA');
      } catch (_) {
        await _tts.setLanguage('ar');
      }
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.35);
      await _tts.speak(word);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('উচ্চারণ চালু করা যায়নি।')),
        );
      }
    } finally {
      if (mounted) setState(() => _speakingIndex = null);
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('জোড়া অক্ষর শিক্ষা'),
          leading: const BackButton(),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _joined.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = _joined[index];
            return Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                title: Text(
                  item['letters']!,
                  style: const TextStyle(fontSize: 16),
                ),
                subtitle: Text(
                  '${item['word']}  —  উচ্চারণ: ${item['sound']}',
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 22, height: 1.5),
                ),
                trailing: IconButton(
                  tooltip: 'উচ্চারণ শুনুন',
                  onPressed: () => _speak(index, item['word']!),
                  icon: Icon(
                    _speakingIndex == index
                        ? Icons.volume_up
                        : Icons.play_circle_outline,
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class AyahScreen extends StatefulWidget {
  const AyahScreen({
    required this.repository,
    required this.surah,
    required this.english,
    this.initialAyah,
    super.key,
  });
  final QuranRepository repository;
  final Surah surah;
  final bool english;
  final int? initialAyah;

  @override
  State<AyahScreen> createState() => _AyahScreenState();
}

class _AyahScreenState extends State<AyahScreen> {
  final Set<String> _bookmarks = <String>{};
  final TextEditingController _searchController = TextEditingController();
  final ItemScrollController _itemScrollController = ItemScrollController();
  final ItemPositionsListener _itemPositionsListener =
      ItemPositionsListener.create();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<PlayerState>? _audioStateSubscription;
  StreamSubscription<int?>? _audioIndexSubscription;
  int? _lastRead;
  int? _playingAyah;
  List<int> _availableAyahs = <int>[];
  String _reciter = 'Alafasy_128kbps';
  double _speed = 1.0;
  double _volume = 1.0;
  bool _reciterChosen = false;
  bool _autoNext = true;
  static const _reciters = <String, String>{
    'Alafasy_128kbps': 'Mishary Alafasy',
    'Husary_64kbps': 'Mahmoud Al-Husary',
    'Abdul_Basit_Murattal_192kbps': 'Abdul Basit',
  };
  static const _reciterSources = <String, String>{
    'Alafasy_128kbps': '128/ar.alafasy',
    'Husary_64kbps': '128/ar.husary',
    'Abdul_Basit_Murattal_192kbps': '192/ar.abdulbasitmurattal',
  };
  bool _restoredLastRead = false;
  bool _searching = false;
  bool _audioPaused = false;
  bool _completionHandling = false;
  final Map<int, String> _translations = <int, String>{};
  late final Future<List<Map<String, Object?>>> _ayahsFuture;
  bool _translationRequested = false;

  String _key(int ayah) => '${widget.surah.surahNumber}:$ayah';

  // EveryAyah audio numbers Al-Fatiha's Bismillah as 001001. Keep audio
  // numbering separate from the pronunciation-image numbering above.
  // The CDN uses the real Quran ayah number. Do not apply the old
  // pronunciation-image offset here; that made ayah 1 play ayah 2.
  int _audioAyahNumber(int displayedAyah) => displayedAyah == 0 ? 1 : displayedAyah;

  // 1-based global ayah number used by the Islamic Network audio CDN.
  int _globalAyahNumber(int surah, int ayah) {
    const counts = <int>[7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6];
    var total = 0;
    for (var i = 0; i < surah - 1 && i < counts.length; i++) {
      total += counts[i];
    }
    return total + ayah;
  }

  List<Map<String, Object?>> _displayAyahs(List<Map<String, Object?>> rows) {
    // In Al-Fatihah, Bismillah is part of ayah 1. Do not strip it.
    if (widget.surah.surahNumber == 1 || widget.surah.surahNumber == 9) {
      return rows;
    }
    return rows.map((row) {
      if (row['ayah_number'] != 1 || row['arabic_text'] is! String) {
        return row;
      }
      final text = row['arabic_text'] as String;
      final stripped = text.replaceFirst(
        RegExp(r'^بِسْمِ\s+[ٱا]للَّهِ\s+[ٱا]لرَّحْمَٰنِ\s+[ٱا]لرَّحِيمِ\s*'),
        '',
      );
      final cleaned = _stripArabicBismillahRobust(stripped);
      return cleaned == text ? row : {...row, 'arabic_text': cleaned};
    }).toList();
  }

  String _stripArabicBismillahRobust(String text) => text.replaceFirst(
        RegExp(
          '^\\s*\\u0628.*?\\u062d\\u0650\\u064a\\u0645[\\u064b-\\u0652\\u0670]*\\s*',
        ),
        '',
      );

  Future<void> _loadTranslations() async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://quranenc.com/api/v1/translation/sura/bengali_zakaria/${widget.surah.surahNumber}',
        ),
      );
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(response.body);
      final items = decoded is List
          ? decoded
          : (decoded['result'] ?? decoded['translations'] ?? const []);
      if (items is! List) return;
      for (final item in items) {
        if (item is Map) {
          final number = int.tryParse(
            '${item['aya'] ?? item['aya_number'] ?? item['verse']}',
          );
          final text =
              item['translation'] ?? item['translation_text'] ?? item['text'];
          if (number != null && text is String) _translations[number] = text;
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    // Create the ayah query once. Recreating it in FutureBuilder on every
    // setState caused the whole surah to be queried again while opening it,
    // changing audio state, or loading translations.
    _ayahsFuture = (kIsWeb
            ? _assetAyahs(widget.surah.surahNumber)
            : widget.repository.getArabicAyahsForSurah(widget.surah.surahNumber))
        .then(_displayAyahs);
    _loadSavedState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _audioStateSubscription?.cancel();
    _audioIndexSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _scrollToAyah(int ayah) async {
    final ayahIndex = _availableAyahs.indexOf(ayah);
    if (ayahIndex < 0 || !_itemScrollController.isAttached) return;
    final hasBismillahCard = widget.surah.surahNumber != 9 && widget.surah.surahNumber != 1;
    await _itemScrollController.scrollTo(
      index: ayahIndex + (hasBismillahCard ? 1 : 0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<void> _scrollToAyahAfterBuild(int ayah) async {
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await _scrollToAyah(ayah);
  }

  Future<void> _toggleAudio(int ayah) async {
    if (_playingAyah == ayah) {
      if (_audioPlayer.playing) {
        await _audioPlayer.pause();
        if (mounted) setState(() => _audioPaused = true);
      } else {
        await _audioPlayer.play();
        if (mounted) setState(() => _audioPaused = false);
      }
      return;
    }
    if (!_reciterChosen) {
      final selected = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Reciter নির্বাচন করুন'),
            content: DropdownButton<String>(
              isExpanded: true,
              value: _reciter,
              items: _reciters.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => _reciter = value);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, _reciter),
                child: const Text('নিশ্চিত করুন'),
              ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() => _reciterChosen = true);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('quran_reciter', selected);
    }
    final audioAyah = _audioAyahNumber(ayah);
    // EveryAyah stores the shared Bismillah recording as 001001.mp3.
    // Do not use the current surah number here, otherwise pressing the
    // Bismillah button plays that surah's first ayah.
    final audioSurah = ayah == 0 ? 1 : widget.surah.surahNumber;
    final globalAyah = _globalAyahNumber(audioSurah, audioAyah);
    final source = _reciterSources[_reciter] ?? _reciterSources.values.first;
    final url =
        'https://cdn.islamic.network/quran/audio/$source/$globalAyah.mp3';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('quran_reciter', _reciter);
      await _audioStateSubscription?.cancel();
      // Stop the previous source before loading the newly selected ayah.
      // This avoids the previous/first item continuing on some Android devices.
      await _audioPlayer.stop();
      await _audioPlayer.setAudioSource(
        AudioSource.uri(Uri.parse(url)),
        // Start playback immediately; waiting for the complete MP3 here made
        // the Play button feel stuck on slower connections.
        preload: false,
      );
      _completionHandling = false;
      await _audioPlayer.setSpeed(_speed);
      await _audioPlayer.setVolume(_volume);
      _audioStateSubscription = _audioPlayer.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed &&
            mounted &&
            !_completionHandling) {
          _completionHandling = true;
          unawaited(_handleAudioCompleted());
        }
      });
      if (mounted) {
        setState(() {
          _playingAyah = ayah;
          _audioPaused = false;
        });
        unawaited(_scrollToAyahAfterBuild(ayah));
      }
      await _audioPlayer.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Audio পাওয়া যায়নি।'),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _toggleAudio(ayah),
            ),
          ),
        );
      }
    }
  }

  Future<void> _toggleSurahAudio() async {
    if (_playingAyah != null) {
      if (_audioPlayer.playing) {
        await _audioPlayer.pause();
        if (mounted) setState(() => _audioPaused = true);
      } else {
        await _audioPlayer.play();
        if (mounted) setState(() => _audioPaused = false);
      }
      return;
    }
    if (_availableAyahs.isEmpty) return;

    if (!_reciterChosen) {
      final selected = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Reciter নির্বাচন করুন'),
            content: DropdownButton<String>(
              isExpanded: true,
              value: _reciter,
              items: _reciters.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => _reciter = value);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, _reciter),
                child: const Text('নিশ্চিত করুন'),
              ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() => _reciterChosen = true);
    }

    final includeBismillah = widget.surah.surahNumber != 9;
    final audioNumbers = <int>[
      // EveryAyah stores standalone Bismillah as SSS000.mp3. SSS001 is
      // already the first actual ayah, so do not offset the ayah numbers.
      if (includeBismillah) 0,
      ..._availableAyahs,
    ];
    final sources = audioNumbers
        .map(
          (audioAyah) => AudioSource.uri(
            Uri.parse(
              'https://cdn.islamic.network/quran/audio/${_reciterSources[_reciter] ?? _reciterSources.values.first}/${_globalAyahNumber(widget.surah.surahNumber, audioAyah)}.mp3',
            ),
          ),
        )
        .toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('quran_reciter', _reciter);
      await _audioStateSubscription?.cancel();
      await _audioIndexSubscription?.cancel();
      await _audioPlayer.stop();
      await _audioPlayer.setAudioSource(
        ConcatenatingAudioSource(children: sources),
        preload: false,
      );
      await _audioPlayer.setSpeed(_speed);
      await _audioPlayer.setVolume(_volume);
      _audioIndexSubscription = _audioPlayer.currentIndexStream.listen((index) {
        if (!mounted || index == null) return;
        final ayahIndex = includeBismillah ? index - 1 : index;
        setState(() {
          _playingAyah = ayahIndex < 0
              ? 0
              : _availableAyahs.elementAtOrNull(ayahIndex);
          _audioPaused = false;
        });
        if (ayahIndex >= 0 && ayahIndex < _availableAyahs.length) {
          unawaited(_scrollToAyah(_availableAyahs[ayahIndex]));
        }
      });
      _audioStateSubscription = _audioPlayer.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed && mounted) {
          setState(() {
            _playingAyah = null;
            _audioPaused = false;
          });
        }
      });
      if (mounted) setState(() => _playingAyah = includeBismillah ? 0 : 1);
      await _audioPlayer.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Audio পাওয়া যায়নি।')),
        );
      }
    }
  }

  Future<void> _handleAudioCompleted() async {
    final completedAyah = _playingAyah;
    if (completedAyah == null || !mounted) return;

    // Finish positioning the ayah that just ended before replacing the audio
    // source. This prevents the list from being reset to its first item.
    await _scrollToAyah(completedAyah);
    if (!mounted || _playingAyah != completedAyah) return;

    if (_autoNext) {
      await _playNextAyah();
    } else {
      setState(() => _playingAyah = null);
    }
  }

  Future<void> _stopAudio() async {
    await _audioPlayer.stop();
    if (mounted) {
      setState(() {
        _playingAyah = null;
        _audioPaused = false;
      });
    }
  }

  Future<void> _changeReciter(String value) async {
    final currentAyah = _playingAyah;
    setState(() => _reciter = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_reciter', value);
    if (currentAyah == null) return;
    await _audioPlayer.stop();
    await _audioStateSubscription?.cancel();
    await _audioIndexSubscription?.cancel();
    if (!mounted) return;
    setState(() {
      _playingAyah = null;
      _audioPaused = false;
    });
    await _toggleAudio(currentAyah);
  }

  Future<void> _playNextAyah() async {
    final current = _playingAyah;
    if (current == null) return;
    final index = _availableAyahs.indexOf(current);
    if (index >= 0 && index + 1 < _availableAyahs.length) {
      await _toggleAudio(_availableAyahs[index + 1]);
    } else if (mounted) {
      setState(() => _playingAyah = null);
    }
  }

  Future<void> _loadSavedState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bookmarks.addAll(
        prefs.getStringList('quran_bookmarks') ?? const <String>[],
      );
      _lastRead =
          prefs.getInt('quran_last_read_${widget.surah.surahNumber}') ??
          widget.initialAyah;
      final savedReciter = prefs.getString('quran_reciter');
      _reciter = savedReciter ?? 'Alafasy_128kbps';
      _reciterChosen = savedReciter != null;
      _speed = prefs.getDouble('quran_playback_speed') ?? 1.0;
      _volume = prefs.getDouble('quran_volume') ?? 1.0;
      _autoNext = prefs.getBool('quran_auto_next') ?? true;
    });
  }

  Future<void> _toggleBookmark(int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(ayah);
    setState(
      () => _bookmarks.contains(key)
          ? _bookmarks.remove(key)
          : _bookmarks.add(key),
    );
    await prefs.setStringList('quran_bookmarks', _bookmarks.toList());
  }

  Future<void> _saveLastRead(int ayah) async {
    setState(() => _lastRead = ayah);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_read_${widget.surah.surahNumber}', ayah);
    await prefs.setString(
      'quran_last_read',
      '${widget.surah.surahNumber}:$ayah',
    );
  }

  void _restoreLastRead(List<Map<String, Object?>> ayahs) {
    if (_restoredLastRead ||
        _lastRead == null ||
        _searchController.text.isNotEmpty ||
        _playingAyah != null) {
      return;
    }
    final index = ayahs.indexWhere((ayah) => ayah['ayah_number'] == _lastRead);
    if (index < 0) return;
    _restoredLastRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_itemScrollController.isAttached ||
          _playingAyah != null) {
        return;
      }
      final hasBismillahCard = widget.surah.surahNumber != 9 && widget.surah.surahNumber != 1;
      _itemScrollController.scrollTo(
        index: index + (hasBismillahCard ? 1 : 0),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
      );
    });
  }

  Widget _buildArabicBismillahCard(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        child: Column(children: [Text(
          '\u0628\u0650\u0633\u0652\u0645\u0650 \u0671\u0644\u0644\u0651\u064e\u0647\u0650 \u0671\u0644\u0631\u0651\u064e\u062d\u0652\u0645\u064e\u0670\u0646\u0650 \u0671\u0644\u0631\u0651\u064e\u062d\u0650\u064a\u0645\u0650',
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontSize: 26,
            height: 1.8,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ), const SizedBox(height: 8),
        const Text('বিসমিল্লাহির রাহমানির রাহিম', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        const Text('পরম করুণাময়, অতি দয়ালু আল্লাহর নামে।', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 8),
        IconButton(onPressed: () => _toggleAudio(0), tooltip: 'বিসমিল্লাহ শুনুন', icon: Icon(_playingAyah == 0 && !_audioPaused ? Icons.pause_circle : Icons.play_circle, size: 34)),
        ]),
      ),
    );
  }

  Widget _buildAyahCards(
    BuildContext context,
    List<Map<String, Object?>> ayahs,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (const bool.fromEnvironment('SHOW_LEGACY_QURAN_UI')) Center(
          child: FilledButton.icon(
            onPressed: _toggleSurahAudio,
            icon: Icon(
              _playingAyah != null && !_audioPaused
                  ? Icons.pause_circle
                  : Icons.play_circle,
            ),
            label: Text(
              _playingAyah == 0
                  ? 'Bismillah চলছে'
                  : _playingAyah == null
                      ? 'সূরা শুনুন'
                      : 'আয়াত $_playingAyah চলছে',
            ),
          ),
        ),
        for (final ayah in ayahs)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Play ayah ${ayah['ayah_number']}',
                          onPressed: () =>
                              _toggleAudio(ayah['ayah_number'] as int),
                          icon: Icon(
                            _playingAyah == ayah['ayah_number'] &&
                                    !_audioPaused
                                ? Icons.pause_circle
                                : Icons.play_circle,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Bookmark ayah ${ayah['ayah_number']}',
                          onPressed: () =>
                              _toggleBookmark(ayah['ayah_number'] as int),
                          icon: Icon(
                            _bookmarks.contains(
                              _key(ayah['ayah_number'] as int),
                            )
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                      onTap: () => _saveLastRead(ayah['ayah_number'] as int),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${ayah['arabic_text']} '),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                                child: Text(
                                  '${ayah['ayah_number']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontSize: 24, height: 2.0),
                      ),
                    ),
                  if (_lastRead == ayah['ayah_number'])
                    const Text(
                      'Last read',
                      style: TextStyle(fontSize: 12, color: Colors.green),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    '\u09ac\u09be\u0982\u09b2\u09be \u0989\u099a\u09cd\u099a\u09be\u09b0\u09a3',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey,
                    ),
                  ),
                  ColorFiltered(
                    colorFilter: Theme.of(context).brightness == Brightness.dark
                        ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
                        : const ColorFilter.mode(
                            Colors.white,
                            BlendMode.modulate,
                          ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!kIsWeb)
                          for (final assetNumber in <int>[
                          ayah['ayah_number'] as int,
                        ])
                          Image.network(
                            'https://quran.gov.bd/quran/bengaliP/${widget.surah.surahNumber}/$assetNumber-0.png',
                            fit: BoxFit.fitWidth,
                            alignment: Alignment.centerLeft,
                            errorBuilder: (context, error, stackTrace) =>
                                const Text(
                                  'উচ্চারণ লোড হয়নি',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red,
                                  ),
                                ),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const LinearProgressIndicator();
                            },
                          ),
                      ],
                    ),
                  ),
                  if (_translations[ayah['ayah_number'] as int] != null) ...[
                    const SizedBox(height: 12),
                    const Text(
                      '\u09ac\u09be\u0982\u09b2\u09be \u0985\u09a8\u09c1\u09ac\u09be\u09a6',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _translations[ayah['ayah_number'] as int]!,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (ayah == ayahs.last && _translations.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'অনুবাদ: QuranEnc.com — Bengali, Abu Bakr Zakaria',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAyahCard(
    BuildContext context,
    Map<String, Object?> ayah,
  ) => _buildAyahCards(context, <Map<String, Object?>>[ayah]);

  Widget _buildSurahCard(
    BuildContext context,
    List<Map<String, Object?>> ayahs,
  ) {
    return _buildAyahCards(context, ayahs);
    /*
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              textDirection: TextDirection.rtl,
              spacing: 6,
              runSpacing: 12,
              children: [
                for (final ayah in ayahs)
                  KeyedSubtree(
                    key: _ayahKeys.putIfAbsent(
                      ayah['ayah_number'] as int,
                      GlobalKey.new,
                    ),
                    child: InkWell(
                      onTap: () => _saveLastRead(ayah['ayah_number'] as int),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: '${ayah['arabic_text']} '),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                                child: Text(
                                  '${ayah['ayah_number']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontSize: 24, height: 2.0),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: FilledButton.icon(
                onPressed: _toggleSurahAudio,
                icon: Icon(
                  _playingAyah != null && !_audioPaused
                      ? Icons.pause_circle
                      : Icons.play_circle,
                ),
                label: Text(
                  _playingAyah == 0
                      ? 'Bismillah চলছে'
                      : _playingAyah == null
                          ? 'সূরা শুনুন'
                          : 'আয়াত $_playingAyah চলছে',
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final ayah in ayahs)
                  IconButton(
                    tooltip: 'Bookmark ayah ${ayah['ayah_number']}',
                    onPressed: () =>
                        _toggleBookmark(ayah['ayah_number'] as int),
                    icon: Icon(
                      _bookmarks.contains(_key(ayah['ayah_number'] as int))
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                  ),
              ],
            ),
            if (const bool.fromEnvironment('SHOW_LEGACY_QURAN_UI'))
              for (var index = 0; index < ayahs.length; index++)
              KeyedSubtree(
                key: _ayahKeys.putIfAbsent(
                  ayahs[index]['ayah_number'] as int,
                  GlobalKey.new,
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: index == ayahs.length - 1 ? 0 : 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${ayahs[index]['ayah_number']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: () => _toggleAudio(
                              ayahs[index]['ayah_number'] as int,
                            ),
                            icon: Icon(
                              _playingAyah == ayahs[index]['ayah_number'] &&
                                      !_audioPaused
                                  ? Icons.pause_circle
                                  : Icons.play_circle,
                            ),
                            tooltip: 'Play tilawat',
                          ),
                          IconButton(
                            onPressed: () => _toggleBookmark(
                              ayahs[index]['ayah_number'] as int,
                            ),
                            icon: Icon(
                              _bookmarks.contains(
                                _key(ayahs[index]['ayah_number'] as int),
                              )
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () => _saveLastRead(
                          ayahs[index]['ayah_number'] as int,
                        ),
                        child: Text(
                          '${ayahs[index]['arabic_text']}  ۝${ayahs[index]['ayah_number']}',
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(fontSize: 24, height: 2.0),
                        ),
                      ),
                      if (_lastRead == ayahs[index]['ayah_number'])
                        const Text(
                          'Last read',
                          style: TextStyle(fontSize: 12, color: Colors.green),
                        ),
                    ],
                  ),
                ),
              ),
            if (const bool.fromEnvironment('SHOW_SUPPLEMENTARY_QURAN_CONTENT')) ...[
              const Divider(height: 28),
              const Text(
              '\u09ac\u09be\u0982\u09b2\u09be \u0989\u099a\u09cd\u099a\u09be\u09b0\u09a3',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.grey,
              ),
              ),
              if (widget.surah.surahNumber != 9)
                const Padding(
                padding: EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  '\u09ac\u09bf\u09b8\u09ae\u09bf\u09b2\u09cd\u09b2\u09be\u09b9\u09bf\u09b0 \u09b0\u09be\u09b9\u09ae\u09be\u09a8\u09bf\u09b0 \u09b0\u09be\u09b9\u09bf\u09ae',
                  style: TextStyle(fontSize: 17, height: 1.7),
                ),
                ),
              ColorFiltered(
              colorFilter: Theme.of(context).brightness == Brightness.dark
                  ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
                  : const ColorFilter.mode(Colors.white, BlendMode.modulate),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final ayah in ayahs)
                    if (!const bool.fromEnvironment('DISABLE_REMOTE_PRONUNCIATION')) for (final assetNumber in <int>[ayahs[index]['ayah_number'] as int]
                      ayah['ayah_number'] as int,
                    ))
                      Image.network(
                          'https://quran.gov.bd/quran/bengaliP/${widget.surah.surahNumber}/$assetNumber-0.png',
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.centerLeft,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                ],
              ),
              ),
              const SizedBox(height: 18),
              const Text(
              '\u09ac\u09be\u0982\u09b2\u09be \u0985\u09a8\u09c1\u09ac\u09be\u09a6',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.grey,
              ),
              ),
              for (final ayah in ayahs)
              if (_translations[ayah['ayah_number'] as int] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '${ayah['ayah_number']}. ${_translations[ayah['ayah_number'] as int]!}',
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.6,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              if (_translations.isNotEmpty)
                const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'অনুবাদ: QuranEnc — Bengali Zakaria',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                ),
            ],
          ],
        ),
      ),
    );
    */
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: _searching
          ? TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search ayah...',
                border: InputBorder.none,
              ),
              onChanged: (_) => setState(() {}),
            )
          : Text(_localizedSurahName(widget.surah, widget.english)),
      leading: const BackButton(),
      actions: [
        IconButton(
          onPressed: () => setState(() {
            _searching = !_searching;
            if (!_searching) _searchController.clear();
          }),
          icon: Icon(_searching ? Icons.close : Icons.search),
          tooltip: 'Search ayah',
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, Object?>>>(
      future: _ayahsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Ayahs could not be loaded.'));
        }
        final ayahs = snapshot.data ?? const <Map<String, Object?>>[];
        final query = _searchController.text.trim();
        final filteredAyahs = query.isEmpty
            ? ayahs
            : ayahs
                  .where(
                    (ayah) =>
                        (ayah['arabic_text'] as String).contains(query) ||
                        '${ayah['ayah_number']}' == query,
                  )
                  .toList();
        if (filteredAyahs.isEmpty) {
          return const Center(child: Text('কোনো আয়াত পাওয়া যায়নি।'));
        }
        _availableAyahs = filteredAyahs
            .map((ayah) => ayah['ayah_number'] as int)
            .toList();
        if (!_translationRequested) {
          _translationRequested = true;
          _loadTranslations();
        }
        _restoreLastRead(ayahs);
        final hasBismillahCard =
            widget.surah.surahNumber != 9 && widget.surah.surahNumber != 1;
        return ScrollablePositionedList.builder(
          itemScrollController: _itemScrollController,
          itemPositionsListener: _itemPositionsListener,
          padding: const EdgeInsets.all(16),
          itemCount: filteredAyahs.length + (hasBismillahCard ? 1 : 0),
          itemBuilder: (context, index) {
            if (hasBismillahCard && index == 0) {
              return _buildArabicBismillahCard(context);
            }
            final ayahIndex = index - (hasBismillahCard ? 1 : 0);
            return _buildAyahCard(context, filteredAyahs[ayahIndex]);
          },
        );
      },
    ),
    bottomNavigationBar: _playingAyah == null
        ? null
        : SafeArea(
            child: Material(
              elevation: 8,
              color: Theme.of(context).colorScheme.surface,
              child: StreamBuilder<Duration>(
                stream: _audioPlayer.positionStream,
                builder: (context, snapshot) {
                  final position = snapshot.data ?? Duration.zero;
                  final duration = _audioPlayer.duration ?? Duration.zero;
                  final max = duration.inMilliseconds > 0
                      ? duration.inMilliseconds.toDouble()
                      : 1.0;
                  final value = position.inMilliseconds
                      .clamp(0, max.toInt())
                      .toDouble();
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Slider(
                        value: value,
                        max: max,
                        onChanged: duration == Duration.zero
                            ? null
                            : (value) => _audioPlayer.seek(
                                Duration(milliseconds: value.round()),
                              ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                          const SizedBox(width: 12),
                          Text(
                            'Ayah $_playingAyah',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 12),
                          DropdownButton<String>(
                            value: _reciter,
                            underline: const SizedBox.shrink(),
                            items: _reciters.entries
                                .map(
                                  (entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) async {
                              if (value != null) {
                                await _changeReciter(value);
                              }
                            },
                          ),
                          PopupMenuButton<double>(
                            initialValue: _speed,
                            tooltip: 'Playback speed',
                            onSelected: (speed) async {
                              setState(() => _speed = speed);
                              await _audioPlayer.setSpeed(speed);
                              final prefs =
                                  await SharedPreferences.getInstance();
                              await prefs.setDouble(
                                'quran_playback_speed',
                                speed,
                              );
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 1.0,
                                child: Text('Speed 1.0x'),
                              ),
                              PopupMenuItem(
                                value: 1.25,
                                child: Text('Speed 1.25x'),
                              ),
                              PopupMenuItem(
                                value: 1.5,
                                child: Text('Speed 1.5x'),
                              ),
                            ],
                            child: Text(
                              '${_speed}x',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          PopupMenuButton<double>(
                            initialValue: _volume,
                            tooltip: 'Volume',
                            onSelected: (volume) async {
                              setState(() => _volume = volume);
                              await _audioPlayer.setVolume(volume);
                              final prefs =
                                  await SharedPreferences.getInstance();
                              await prefs.setDouble('quran_volume', volume);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 0.0, child: Text('Mute')),
                              PopupMenuItem(
                                value: 0.5,
                                child: Text('Volume 50%'),
                              ),
                              PopupMenuItem(
                                value: 1.0,
                                child: Text('Volume 100%'),
                              ),
                            ],
                            child: Icon(
                              _volume == 0 ? Icons.volume_off : Icons.volume_up,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _audioPlayer.seek(
                              position - const Duration(seconds: 10),
                            ),
                            icon: const Icon(Icons.replay_10),
                          ),
                          IconButton(
                            onPressed: () async {
                              if (_audioPlayer.playing) {
                                await _audioPlayer.pause();
                                if (mounted) {
                                  setState(() => _audioPaused = true);
                                }
                              } else {
                                await _audioPlayer.play();
                                if (mounted) {
                                  setState(() => _audioPaused = false);
                                }
                              }
                            },
                            icon: Icon(
                              _audioPaused || !_audioPlayer.playing
                                  ? Icons.play_circle
                                  : Icons.pause_circle,
                              size: 32,
                            ),
                          ),
                          IconButton(
                            onPressed: _stopAudio,
                            icon: const Icon(Icons.stop_circle),
                          ),
                          const SizedBox(width: 8),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
  );
}
