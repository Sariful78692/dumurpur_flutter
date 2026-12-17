class Ayah {
  const Ayah({required this.id, required this.surahNumber, required this.ayahNumber, required this.globalAyahNumber, this.pageNumber, this.juzNumber, this.hizbNumber, this.rubNumber, required this.isSajdah, required this.createdAt});
  final int id, surahNumber, ayahNumber, globalAyahNumber, isSajdah, createdAt;
  final int? pageNumber, juzNumber, hizbNumber, rubNumber;
  factory Ayah.fromMap(Map<String, Object?> m) => Ayah(id: m['id'] as int, surahNumber: m['surah_number'] as int, ayahNumber: m['ayah_number'] as int, globalAyahNumber: m['global_ayah_number'] as int, pageNumber: m['page_number'] as int?, juzNumber: m['juz_number'] as int?, hizbNumber: m['hizb_number'] as int?, rubNumber: m['rub_number'] as int?, isSajdah: m['is_sajdah'] as int, createdAt: m['created_at'] as int);
}
