class Juz {
  const Juz({required this.id, required this.juzNumber, required this.startSurahNumber, required this.startAyahNumber, required this.endSurahNumber, required this.endAyahNumber, this.displayNameBn, required this.sortOrder});
  final int id, juzNumber, startSurahNumber, startAyahNumber, endSurahNumber, endAyahNumber, sortOrder;
  final String? displayNameBn;
  factory Juz.fromMap(Map<String, Object?> m) => Juz(id: m['id'] as int, juzNumber: m['juz_number'] as int, startSurahNumber: m['start_surah_number'] as int, startAyahNumber: m['start_ayah_number'] as int, endSurahNumber: m['end_surah_number'] as int, endAyahNumber: m['end_ayah_number'] as int, displayNameBn: m['display_name_bn'] as String?, sortOrder: m['sort_order'] as int);
}
