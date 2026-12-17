class Surah {
  const Surah({required this.id, required this.surahNumber, required this.arabicName, required this.bengaliName, this.englishName, this.revelationType, required this.ayahCount, this.pageStart, this.pageEnd, this.juzStart, required this.sortOrder});
  final int id, surahNumber, ayahCount, sortOrder;
  final String arabicName, bengaliName;
  final String? englishName, revelationType;
  final int? pageStart, pageEnd, juzStart;
  factory Surah.fromMap(Map<String, Object?> m) => Surah(id: m['id'] as int, surahNumber: m['surah_number'] as int, arabicName: m['arabic_name'] as String, bengaliName: m['bengali_name'] as String, englishName: m['english_name'] as String?, revelationType: m['revelation_type'] as String?, ayahCount: m['ayah_count'] as int, pageStart: m['page_start'] as int?, pageEnd: m['page_end'] as int?, juzStart: m['juz_start'] as int?, sortOrder: m['sort_order'] as int);
}
