import 'package:sqflite/sqflite.dart';

import 'quran_database_schema.dart';

Future<void> createQuranSchema(Database db, [int version = quranDatabaseVersion]) async {
  await db.execute('PRAGMA foreign_keys = ON');
  for (final statement in quranTableStatements) {
    await db.execute(statement);
  }
  for (final statement in quranIndexStatements) {
    await db.execute(statement);
  }
  await db.insert('database_metadata', {
    'key': 'schema_version',
    'value': quranDatabaseVersion.toString(),
  });
}

Future<void> migrateQuranSchema(Database db, int oldVersion, int newVersion) async {
  await db.execute('PRAGMA foreign_keys = ON');
  // Version 1 is the initial empty schema. Future migrations must be additive
  // and preserve user bookmarks and last-read state.
  if (oldVersion < 1 && newVersion >= 1) {
    await createQuranSchema(db);
  }
  if (oldVersion < 2 && newVersion >= 2) {
    await db.execute(createArabicAlphabet);
  }
}
