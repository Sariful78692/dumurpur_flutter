class Bookmark {
  const Bookmark({required this.id, required this.ayahId, this.label, this.note, required this.createdAt, required this.updatedAt});
  final int id, ayahId, createdAt, updatedAt;
  final String? label, note;
  factory Bookmark.fromMap(Map<String, Object?> m) => Bookmark(id: m['id'] as int, ayahId: m['ayah_id'] as int, label: m['label'] as String?, note: m['note'] as String?, createdAt: m['created_at'] as int, updatedAt: m['updated_at'] as int);
}
