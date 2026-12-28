import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'quran_database_migrations.dart';
import 'quran_database_schema.dart';

class QuranDatabase {
  QuranDatabase({DatabaseFactory? factory})
      : _databaseFactory = factory ?? databaseFactory;

  final DatabaseFactory _databaseFactory;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final String path;
    if (kIsWeb) {
      path = 'quran.db';
    } else {
      final directory = await getApplicationSupportDirectory();
      final databaseDirectory = Directory(p.join(directory.path, 'quran'));
      await databaseDirectory.create(recursive: true);
      path = p.join(databaseDirectory.path, 'quran.db');
    }
    _database = await _databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: quranDatabaseVersion,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: createQuranSchema,
        onUpgrade: migrateQuranSchema,
      ),
    );
    await _importBundledArabicText(_database!);
    await _seedArabicAlphabet(_database!);
    return _database!;
  }

  Future<void> _seedArabicAlphabet(Database db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM arabic_alphabet'),
    );
    if ((count ?? 0) > 0) return;
    const data = [
      ['ا', 'আলিফ', 'আ'], ['ب', 'বা', 'ব'], ['ت', 'তা', 'ত'],
      ['ث', 'ছা', 'ছ/স'], ['ج', 'জীম', 'জ'], ['ح', 'হা', 'হ'],
      ['خ', 'খা', 'খ'], ['د', 'দাল', 'দ'], ['ذ', 'যাল', 'য/জ'],
      ['ر', 'রা', 'র'], ['ز', 'ঝা', 'জ'], ['س', 'সীন', 'স'],
      ['ش', 'শীন', 'শ'], ['ص', 'স্বাদ', 'স'], ['ض', 'দ্বাদ', 'দ'],
      ['ط', 'ত্বা', 'ত'], ['ظ', 'য্বা', 'য'], ['ع', 'আইন', 'গলার ধ্বনি'],
      ['غ', 'গইন', 'গ'], ['ف', 'ফা', 'ফ'], ['ق', 'ক্বাফ', 'ক'],
      ['ك', 'কাফ', 'ক'], ['ل', 'লাম', 'ল'], ['م', 'মীম', 'ম'],
      ['ن', 'নূন', 'ন'], ['ه', 'হা', 'হ'], ['و', 'ওয়াও', 'ও/উ'],
      ['ي', 'ইয়া', 'ই/য়'],
    ];
    final batch = db.batch();
    for (var i = 0; i < data.length; i++) {
      batch.insert('arabic_alphabet', {
        'letter': data[i][0], 'name_bn': data[i][1], 'sound_bn': data[i][2], 'sort_order': i,
      });
    }
    await batch.commit(noResult: true);
  }

  Future<void> _importBundledArabicText(Database db) async {
    final marker = await db.query(
      'database_metadata',
      where: 'key = ?',
      whereArgs: ['bundled_arabic_import_v1'],
      limit: 1,
    );
    if (marker.isNotEmpty) return;

    await db.insert('content_sources', {
      'source_code': 'tanzil_uthmani_v1_1',
      'content_type': 'quran_arabic',
      'title': 'Tanzil Quran Text (Uthmani, Version 1.1)',
      'language': 'ar',
      'license_text': 'CC BY 3.0; source: https://tanzil.net',
      'version': '1.1',
      'created_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    final sourceRows = await db.query(
      'content_sources',
      columns: ['id'],
      where: 'source_code = ?',
      whereArgs: ['tanzil_uthmani_v1_1'],
      limit: 1,
    );
    final sourceId = sourceRows.single['id'] as int;
    final text = await rootBundle.loadString('assets/quran/quran-uthmani.txt');
    final lines = text.split(RegExp(r'\r?\n')).where((line) => line.trim().isNotEmpty);
    final now = DateTime.now().millisecondsSinceEpoch;
    final surahNumbers = <int>{};
    final rows = <({int surah, int ayah, String text})>[];
    for (final line in lines) {
      final parts = line.split('|');
      if (parts.length < 3) continue;
      final surah = int.tryParse(parts[0]);
      final ayah = int.tryParse(parts[1]);
      if (surah == null || ayah == null) continue;
      final arabic = parts.sublist(2).join('|').trim();
      if (arabic.isEmpty) continue;
      surahNumbers.add(surah);
      rows.add((surah: surah, ayah: ayah, text: arabic));
    }
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final surah in surahNumbers.toList()..sort()) {
        batch.insert('surahs', {
          'surah_number': surah,
          'arabic_name': 'سورة $surah',
          'bengali_name': 'সূরা $surah',
          'ayah_count': rows.where((row) => row.surah == surah).length,
          'sort_order': surah,
        });
      }
      var globalAyah = 1;
      for (final row in rows) {
        final ayahId = globalAyah;
        batch.insert('ayahs', {
          'surah_number': row.surah,
          'ayah_number': row.ayah,
          'global_ayah_number': globalAyah++,
          'is_sajdah': 0,
          'created_at': now,
        });
        batch.insert('ayah_texts', {
          'ayah_id': ayahId,
          'arabic_text': row.text,
          'source_id': sourceId,
          'text_checksum': row.text.hashCode.toRadixString(16),
          'verified': 1,
          'created_at': now,
        });
      }
      await batch.commit(noResult: true);
      await txn.insert('database_metadata', {
        'key': 'bundled_arabic_import_v1',
        'value': '${rows.length} ayahs',
      });
    });
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> deleteForDevelopment() async {
    final db = await database;
    final path = db.path;
    await close();
    await _databaseFactory.deleteDatabase(path);
  }

}
