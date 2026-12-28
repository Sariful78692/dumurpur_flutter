import 'package:sqflite/sqflite.dart';

import '../models/ayah.dart';
import '../models/bookmark.dart';
import '../models/juz.dart';
import '../models/last_read.dart';
import '../models/surah.dart';
import 'quran_database.dart';

class QuranRepository {
  QuranRepository(this.database);
  final QuranDatabase database;

  Future<List<Surah>> getSurahs() async => (await (await database.database).query('surahs', orderBy: 'sort_order')).map(Surah.fromMap).toList();
  Future<List<Map<String, Object?>>> getArabicAlphabet() async => (await (await database.database).query('arabic_alphabet', orderBy: 'sort_order'));
  Future<List<Juz>> getJuz() async => (await (await database.database).query('juz', orderBy: 'sort_order')).map(Juz.fromMap).toList();
  Future<List<Ayah>> getAyahsForSurah(int surahNumber) async => (await (await database.database).query('ayahs', where: 'surah_number = ?', whereArgs: [surahNumber], orderBy: 'ayah_number')).map(Ayah.fromMap).toList();
  Future<List<Map<String, Object?>>> getArabicAyahsForSurah(int surahNumber) async => (await (await database.database).rawQuery('SELECT ayahs.ayah_number, ayah_texts.arabic_text FROM ayahs INNER JOIN ayah_texts ON ayah_texts.ayah_id = ayahs.id WHERE ayahs.surah_number = ? ORDER BY ayahs.ayah_number', [surahNumber]));

  Future<int> addBookmark({required int ayahId, String? label, String? note}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    return (await database.database).insert('bookmarks', {'ayah_id': ayahId, 'label': label, 'note': note, 'created_at': now, 'updated_at': now});
  }

  Future<List<Bookmark>> getBookmarks() async => (await (await database.database).query('bookmarks', orderBy: 'updated_at DESC')).map(Bookmark.fromMap).toList();

  Future<void> saveLastRead({required int ayahId, required int surahNumber, required int ayahNumber, int? juzNumber, double? scrollOffset}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await (await database.database).insert('last_read', {'id': 1, 'ayah_id': ayahId, 'surah_number': surahNumber, 'ayah_number': ayahNumber, 'juz_number': juzNumber, 'scroll_offset': scrollOffset, 'updated_at': now}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<LastRead?> getLastRead() async {
    final rows = await (await database.database).query('last_read', where: 'id = 1');
    return rows.isEmpty ? null : LastRead.fromMap(rows.single);
  }
}
