import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:dumurpur_darbar_flutter/quran/data/quran_database_migrations.dart';
import 'package:dumurpur_darbar_flutter/quran/data/quran_database_schema.dart';

void main() {
  // sqflite's native database factory is available on Android/iOS/macOS.
  // The Windows test host does not provide a SQLite factory unless an extra
  // FFI test dependency is added; no such production dependency is approved.
  final nativeSqflite = Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  group('Quran SQLite foundation', () {
    test('schema declarations contain all required tables and indexes', () {
      expect(quranDatabaseVersion, 1);
      expect(quranTableStatements, hasLength(14));
      for (final table in [
        'content_sources', 'surahs', 'juz', 'ayahs', 'ayah_texts',
        'ayah_translations', 'ayah_tafsirs', 'ayah_pronunciations',
        'bookmarks', 'last_read', 'audio_tracks', 'database_metadata',
      ]) {
        expect(quranTableStatements.any((sql) => sql.contains('TABLE $table')), isTrue);
      }
      expect(quranIndexStatements, isNotEmpty);
    });

    test('database initializes with foreign keys and expected version', () async {
      if (!nativeSqflite) return;
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: quranDatabaseVersion,
          onConfigure: (database) async => database.execute('PRAGMA foreign_keys = ON'),
          onCreate: createQuranSchema,
        ),
      );
      addTearDown(db.close);
      expect(await db.getVersion(), quranDatabaseVersion);
      expect((await db.rawQuery('PRAGMA foreign_keys')).single.values.single, 1);
      expect((await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")).length, greaterThanOrEqualTo(12));
    }, skip: !nativeSqflite);

    test('invalid Ayah references are rejected', () async {
      if (!nativeSqflite) return;
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, onConfigure: (database) async => database.execute('PRAGMA foreign_keys = ON'), onCreate: createQuranSchema),
      );
      addTearDown(db.close);
      await expectLater(db.insert('bookmarks', {'ayah_id': 999, 'created_at': 1, 'updated_at': 1}), throwsA(isA<DatabaseException>()));
    }, skip: !nativeSqflite);

    test('bookmark uniqueness permits multiple meaningful bookmarks', () async {
      if (!nativeSqflite) return;
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(version: 1, onCreate: (database, _) async {
        await createQuranSchema(database);
        await database.insert('surahs', {'surah_number': 1, 'arabic_name': 'x', 'bengali_name': 'x', 'ayah_count': 1, 'sort_order': 1});
        await database.insert('ayahs', {'surah_number': 1, 'ayah_number': 1, 'global_ayah_number': 1, 'created_at': 1});
      }));
      addTearDown(db.close);
      await db.insert('bookmarks', {'ayah_id': 1, 'label': 'first', 'created_at': 1, 'updated_at': 1});
      await db.insert('bookmarks', {'ayah_id': 1, 'label': 'second', 'created_at': 2, 'updated_at': 2});
      expect(await db.query('bookmarks'), hasLength(2));
    }, skip: !nativeSqflite);
  });
}
