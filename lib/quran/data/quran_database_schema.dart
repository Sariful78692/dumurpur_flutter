const int quranDatabaseVersion = 2;

const String createArabicAlphabet = '''
CREATE TABLE arabic_alphabet (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  letter TEXT NOT NULL UNIQUE,
  name_bn TEXT NOT NULL,
  sound_bn TEXT NOT NULL,
  sort_order INTEGER NOT NULL
)''';

const String createContentSources = '''
CREATE TABLE content_sources (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  source_code TEXT NOT NULL UNIQUE,
  content_type TEXT NOT NULL,
  title TEXT NOT NULL,
  author TEXT,
  publisher TEXT,
  edition TEXT,
  language TEXT NOT NULL,
  license_text TEXT,
  permission_reference TEXT,
  version TEXT,
  checksum TEXT,
  verified_by TEXT,
  verified_at INTEGER,
  created_at INTEGER NOT NULL
)''';

const String createSurahs = '''
CREATE TABLE surahs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  surah_number INTEGER NOT NULL UNIQUE CHECK (surah_number BETWEEN 1 AND 114),
  arabic_name TEXT NOT NULL,
  bengali_name TEXT NOT NULL,
  english_name TEXT,
  revelation_type TEXT,
  ayah_count INTEGER NOT NULL CHECK (ayah_count >= 0),
  page_start INTEGER,
  page_end INTEGER,
  juz_start INTEGER,
  sort_order INTEGER NOT NULL
)''';

const String createJuz = '''
CREATE TABLE juz (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  juz_number INTEGER NOT NULL UNIQUE CHECK (juz_number BETWEEN 1 AND 30),
  start_surah_number INTEGER NOT NULL,
  start_ayah_number INTEGER NOT NULL CHECK (start_ayah_number > 0),
  end_surah_number INTEGER NOT NULL,
  end_ayah_number INTEGER NOT NULL CHECK (end_ayah_number > 0),
  display_name_bn TEXT,
  sort_order INTEGER NOT NULL,
  FOREIGN KEY (start_surah_number) REFERENCES surahs(surah_number),
  FOREIGN KEY (end_surah_number) REFERENCES surahs(surah_number)
)''';

const String createAyahs = '''
CREATE TABLE ayahs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  surah_number INTEGER NOT NULL,
  ayah_number INTEGER NOT NULL CHECK (ayah_number > 0),
  global_ayah_number INTEGER NOT NULL UNIQUE,
  page_number INTEGER,
  juz_number INTEGER,
  hizb_number INTEGER,
  rub_number INTEGER,
  is_sajdah INTEGER NOT NULL DEFAULT 0 CHECK (is_sajdah IN (0, 1)),
  created_at INTEGER NOT NULL,
  UNIQUE (surah_number, ayah_number),
  FOREIGN KEY (surah_number) REFERENCES surahs(surah_number),
  FOREIGN KEY (juz_number) REFERENCES juz(juz_number)
)''';

const String createAyahTexts = '''
CREATE TABLE ayah_texts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ayah_id INTEGER NOT NULL UNIQUE,
  arabic_text TEXT NOT NULL,
  source_id INTEGER NOT NULL,
  text_checksum TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
  created_at INTEGER NOT NULL,
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE,
  FOREIGN KEY (source_id) REFERENCES content_sources(id)
)''';

const String createTranslations = '''
CREATE TABLE ayah_translations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ayah_id INTEGER NOT NULL,
  source_id INTEGER NOT NULL,
  language_code TEXT NOT NULL,
  translation_text TEXT NOT NULL,
  text_checksum TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
  is_primary INTEGER NOT NULL DEFAULT 0 CHECK (is_primary IN (0, 1)),
  created_at INTEGER NOT NULL,
  UNIQUE (ayah_id, source_id, language_code),
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE,
  FOREIGN KEY (source_id) REFERENCES content_sources(id)
)''';

const String createTafsirs = '''
CREATE TABLE ayah_tafsirs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ayah_id INTEGER NOT NULL,
  source_id INTEGER NOT NULL,
  language_code TEXT NOT NULL,
  tafsir_text TEXT NOT NULL,
  text_checksum TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
  is_primary INTEGER NOT NULL DEFAULT 0 CHECK (is_primary IN (0, 1)),
  created_at INTEGER NOT NULL,
  UNIQUE (ayah_id, source_id, language_code),
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE,
  FOREIGN KEY (source_id) REFERENCES content_sources(id)
)''';

const String createPronunciations = '''
CREATE TABLE ayah_pronunciations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ayah_id INTEGER NOT NULL,
  source_id INTEGER NOT NULL,
  language_code TEXT NOT NULL,
  pronunciation_text TEXT NOT NULL,
  text_checksum TEXT NOT NULL,
  verified INTEGER NOT NULL DEFAULT 0 CHECK (verified IN (0, 1)),
  created_at INTEGER NOT NULL,
  UNIQUE (ayah_id, source_id, language_code),
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE,
  FOREIGN KEY (source_id) REFERENCES content_sources(id)
)''';

const String createBookmarks = '''
CREATE TABLE bookmarks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ayah_id INTEGER NOT NULL,
  label TEXT,
  note TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE
)''';

const String createLastRead = '''
CREATE TABLE last_read (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  ayah_id INTEGER NOT NULL,
  surah_number INTEGER NOT NULL,
  ayah_number INTEGER NOT NULL,
  juz_number INTEGER,
  scroll_offset REAL,
  updated_at INTEGER NOT NULL,
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE,
  FOREIGN KEY (surah_number, ayah_number) REFERENCES ayahs(surah_number, ayah_number),
  FOREIGN KEY (juz_number) REFERENCES juz(juz_number)
)''';

const String createLastReadInsertTrigger = '''
CREATE TRIGGER last_read_consistency_insert
BEFORE INSERT ON last_read
FOR EACH ROW
WHEN NOT EXISTS (
  SELECT 1 FROM ayahs
  WHERE id = NEW.ayah_id
    AND surah_number = NEW.surah_number
    AND ayah_number = NEW.ayah_number
)
BEGIN
  SELECT RAISE(ABORT, 'last_read Ayah and Surah do not match');
END''';

const String createLastReadUpdateTrigger = '''
CREATE TRIGGER last_read_consistency_update
BEFORE UPDATE OF ayah_id, surah_number, ayah_number ON last_read
FOR EACH ROW
WHEN NOT EXISTS (
  SELECT 1 FROM ayahs
  WHERE id = NEW.ayah_id
    AND surah_number = NEW.surah_number
    AND ayah_number = NEW.ayah_number
)
BEGIN
  SELECT RAISE(ABORT, 'last_read Ayah and Surah do not match');
END''';

const String createAudioTracks = '''
CREATE TABLE audio_tracks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  source_id INTEGER NOT NULL,
  surah_number INTEGER NOT NULL,
  ayah_id INTEGER,
  reciter_id TEXT NOT NULL,
  audio_type TEXT NOT NULL CHECK (audio_type IN ('ayah', 'surah')),
  remote_url TEXT NOT NULL,
  local_path TEXT,
  duration_ms INTEGER,
  file_size_bytes INTEGER,
  checksum TEXT,
  download_status TEXT NOT NULL DEFAULT 'not_downloaded',
  downloaded_at INTEGER,
  last_error TEXT,
  UNIQUE (source_id, reciter_id, audio_type, surah_number, ayah_id),
  FOREIGN KEY (source_id) REFERENCES content_sources(id),
  FOREIGN KEY (surah_number) REFERENCES surahs(surah_number),
  FOREIGN KEY (ayah_id) REFERENCES ayahs(id) ON DELETE CASCADE
)''';

const String createDatabaseMetadata = '''
CREATE TABLE database_metadata (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
)''';

const List<String> quranTableStatements = [
  createContentSources, createSurahs, createJuz, createAyahs, createAyahTexts,
  createTranslations, createTafsirs, createPronunciations, createBookmarks,
  createLastRead, createLastReadInsertTrigger, createLastReadUpdateTrigger,
  createAudioTracks, createArabicAlphabet, createDatabaseMetadata,
];

const List<String> quranIndexStatements = [
  'CREATE INDEX idx_juz_start ON juz(start_surah_number, start_ayah_number)',
  'CREATE INDEX idx_juz_end ON juz(end_surah_number, end_ayah_number)',
  'CREATE INDEX idx_ayahs_surah ON ayahs(surah_number, ayah_number)',
  'CREATE INDEX idx_ayahs_global ON ayahs(global_ayah_number)',
  'CREATE INDEX idx_ayahs_juz ON ayahs(juz_number)',
  'CREATE INDEX idx_ayahs_page ON ayahs(page_number)',
  'CREATE INDEX idx_translations_ayah_language ON ayah_translations(ayah_id, language_code)',
  'CREATE INDEX idx_tafsirs_ayah_language ON ayah_tafsirs(ayah_id, language_code)',
  'CREATE INDEX idx_pronunciations_ayah_language ON ayah_pronunciations(ayah_id, language_code)',
  'CREATE INDEX idx_bookmarks_ayah ON bookmarks(ayah_id)',
  'CREATE INDEX idx_bookmarks_updated ON bookmarks(updated_at)',
  'CREATE INDEX idx_audio_surah_type ON audio_tracks(surah_number, audio_type)',
  'CREATE INDEX idx_audio_ayah ON audio_tracks(ayah_id)',
  'CREATE INDEX idx_audio_status ON audio_tracks(download_status)',
  'CREATE INDEX idx_audio_reciter ON audio_tracks(reciter_id)',
];
