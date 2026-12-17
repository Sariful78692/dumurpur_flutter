class LastRead {
  const LastRead({required this.id, required this.ayahId, required this.surahNumber, required this.ayahNumber, this.juzNumber, this.scrollOffset, required this.updatedAt});
  final int id, ayahId, surahNumber, ayahNumber, updatedAt;
  final int? juzNumber;
  final double? scrollOffset;
  factory LastRead.fromMap(Map<String, Object?> m) => LastRead(id: m['id'] as int, ayahId: m['ayah_id'] as int, surahNumber: m['surah_number'] as int, ayahNumber: m['ayah_number'] as int, juzNumber: m['juz_number'] as int?, scrollOffset: (m['scroll_offset'] as num?)?.toDouble(), updatedAt: m['updated_at'] as int);
}
