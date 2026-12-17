// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:just_audio/just_audio.dart';
import 'package:http/http.dart' as http;

import 'dart:convert';

import '../data/quran_database.dart';
import '../data/quran_repository.dart';
import '../models/surah.dart';

Future<List<String>> _assetLines() async =>
    (await rootBundle.loadString('assets/quran/quran-uthmani.txt'))
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();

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
  if (stored.isNotEmpty && !RegExp(r'\d').hasMatch(stored)) {
    return stored.replaceFirst(RegExp(r'^সূরা'), 'সুরা');
  }
  return 'সুরা ${_bengaliSurahNames[surah.surahNumber] ?? fallback}';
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
            : Text(widget.english ? 'Quran' : 'কোরআন শরীফ'),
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
                    '${surah.englishName ?? ''} • ${surah.ayahCount} ayahs',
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
  final ScrollController _scrollController = ScrollController();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<PlayerState>? _audioStateSubscription;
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
  bool _restoredLastRead = false;
  bool _searching = false;
  bool _audioPaused = false;
  int _scrollRequestId = 0;
  final Map<int, GlobalKey> _ayahKeys = <int, GlobalKey>{};
  final Map<int, String> _translations = <int, String>{};
  bool _translationRequested = false;

  String _key(int ayah) => '${widget.surah.surahNumber}:$ayah';

  // Al-Fatiha's first displayed row is Bismillah, while its pronunciation
  // assets start one index earlier: row 1 -> asset 0, row 2 -> asset 1.
  // Other surahs use the actual-ayah mapping after their Bismillah prefix.
  int _mediaAyahNumber(int displayedAyah) {
    if (widget.surah.surahNumber == 1) {
      // The final Al-Fatiha pronunciation is stored as asset 7; the
      // preceding rows use the Bismillah-offset sequence (row 1 -> asset 0).
      if (displayedAyah == 7) return 7;
      return displayedAyah - 1;
    }
    if (widget.surah.surahNumber == 9) {
      return displayedAyah;
    }
    return displayedAyah + 1;
  }

  // EveryAyah audio numbers Al-Fatiha's Bismillah as 001001. Keep audio
  // numbering separate from the pronunciation-image numbering above.
  int _audioAyahNumber(int displayedAyah) => widget.surah.surahNumber == 1
      ? displayedAyah
      : _mediaAyahNumber(displayedAyah);

  List<int> _pronunciationAssets(int displayedAyah) {
    if (widget.surah.surahNumber == 1 && displayedAyah == 7) {
      return const [6, 7];
    }
    return [_mediaAyahNumber(displayedAyah)];
  }

  List<Map<String, Object?>> _displayAyahs(List<Map<String, Object?>> rows) {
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
      return stripped == text ? row : {...row, 'arabic_text': stripped};
    }).toList();
  }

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
    _loadSavedState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _audioStateSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _scrollToAyah(int ayah) async {
    final index = _availableAyahs.indexOf(ayah);
    if (index < 0 || !_scrollController.hasClients) return;
    final requestId = ++_scrollRequestId;

    // ListView.builder creates cards lazily. Move close to the target first,
    // then retry after new frames have had a chance to build the target card.
    for (var attempt = 0; attempt < 5; attempt++) {
      if (!mounted ||
          requestId != _scrollRequestId ||
          !_scrollController.hasClients) {
        return;
      }
      final target = _ayahKeys[ayah]?.currentContext;
      if (target != null) {
        if (!mounted || !target.mounted || requestId != _scrollRequestId) {
          return;
        }
        unawaited(
          Scrollable.ensureVisible(
            target,
            duration: const Duration(milliseconds: 300),
            alignment: 0.5,
            curve: Curves.easeOut,
          ),
        );
        return;
      }
      final estimate = (index * 360.0)
          .clamp(0.0, _scrollController.position.maxScrollExtent)
          .toDouble();
      // Position the list immediately so playback and the visible ayah stay
      // in sync. The exact card is centered on the next frame below.
      _scrollController.jumpTo(estimate);
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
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
    final url =
        'https://everyayah.com/data/$_reciter/${widget.surah.surahNumber.toString().padLeft(3, '0')}${audioAyah.toString().padLeft(3, '0')}.mp3';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('quran_reciter', _reciter);
      await _audioStateSubscription?.cancel();
      // Stop the previous source before loading the newly selected ayah.
      // This avoids the previous/first item continuing on some Android devices.
      await _audioPlayer.stop();
      await _audioPlayer.setAudioSource(
        AudioSource.uri(Uri.parse(url)),
        preload: true,
      );
      await _audioPlayer.setSpeed(_speed);
      await _audioPlayer.setVolume(_volume);
      _audioStateSubscription = _audioPlayer.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed && mounted) {
          if (_autoNext) {
            unawaited(_playNextAyah());
          } else {
            setState(() => _playingAyah = null);
          }
        }
      });
      if (mounted) {
        setState(() {
          _playingAyah = ayah;
          _audioPaused = false;
        });
        unawaited(_scrollToAyah(ayah));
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

  Future<void> _stopAudio() async {
    await _audioPlayer.stop();
    if (mounted) {
      setState(() {
        _playingAyah = null;
        _audioPaused = false;
      });
    }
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
        _searchController.text.isNotEmpty) {
      return;
    }
    final index = ayahs.indexWhere((ayah) => ayah['ayah_number'] == _lastRead);
    if (index < 0) return;
    _restoredLastRead = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final offset = (index * 150.0)
          .clamp(0.0, _scrollController.position.maxScrollExtent)
          .toDouble();
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
      );
    });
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
      future: kIsWeb
          ? _assetAyahs(widget.surah.surahNumber)
          : widget.repository.getArabicAyahsForSurah(widget.surah.surahNumber),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Ayahs could not be loaded.'));
        }
        final ayahs = _displayAyahs(
          snapshot.data ?? const <Map<String, Object?>>[],
        );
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
        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.all(16),
          itemCount: filteredAyahs.length,
          itemBuilder: (context, index) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            key: _ayahKeys.putIfAbsent(
              filteredAyahs[index]['ayah_number'] as int,
              GlobalKey.new,
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${filteredAyahs[index]['ayah_number']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        onPressed: () => _toggleAudio(
                          filteredAyahs[index]['ayah_number'] as int,
                        ),
                        icon: Icon(
                          _playingAyah == filteredAyahs[index]['ayah_number'] &&
                                  !_audioPaused
                              ? Icons.pause_circle
                              : Icons.play_circle,
                        ),
                        tooltip: 'Play tilawat',
                      ),
                      IconButton(
                        onPressed: () => _toggleBookmark(
                          filteredAyahs[index]['ayah_number'] as int,
                        ),
                        icon: Icon(
                          _bookmarks.contains(
                                _key(
                                  filteredAyahs[index]['ayah_number'] as int,
                                ),
                              )
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () => _saveLastRead(
                      filteredAyahs[index]['ayah_number'] as int,
                    ),
                    child: Text(
                      '${filteredAyahs[index]['arabic_text']}  ۝${filteredAyahs[index]['ayah_number']}',
                      textAlign: TextAlign.right,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 24, height: 2.0),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'বাংলা উচ্চারণ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: ColorFiltered(
                        colorFilter:
                            Theme.of(context).brightness == Brightness.dark
                            ? const ColorFilter.mode(
                                Colors.white,
                                BlendMode.srcIn,
                              )
                            : const ColorFilter.mode(
                                Colors.white,
                                BlendMode.modulate,
                              ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children:
                              _pronunciationAssets(
                                filteredAyahs[index]['ayah_number'] as int,
                              ).map((assetNumber) {
                                return Image.network(
                                  'https://quranapibn.sayed.app/images/bengaliP/${widget.surah.surahNumber}/${widget.surah.surahNumber}-$assetNumber.png',
                                  fit: BoxFit.fitWidth,
                                  alignment: Alignment.centerLeft,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox.shrink(),
                                );
                              }).toList(),
                        ),
                      ),
                    ),
                  ),
                  if (_translations[filteredAyahs[index]['ayah_number']] !=
                      null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _translations[filteredAyahs[index]['ayah_number']]!,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.6,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  if (index == 0 && _translations.isNotEmpty)
                    const Text(
                      'অনুবাদ: QuranEnc — Bengali Zakaria',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  if (_lastRead == filteredAyahs[index]['ayah_number'])
                    const Text(
                      'Last read',
                      textAlign: TextAlign.left,
                      style: TextStyle(fontSize: 12, color: Colors.green),
                    ),
                ],
              ),
            ),
          ),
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
                      Row(
                        children: [
                          const SizedBox(width: 12),
                          Text(
                            'Ayah $_playingAyah',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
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
                                setState(() => _reciter = value);
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setString('quran_reciter', value);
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
                    ],
                  );
                },
              ),
            ),
          ),
  );
}
