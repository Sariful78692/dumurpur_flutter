class ContentSource {
  const ContentSource({required this.id, required this.sourceCode, required this.contentType, required this.title, this.author, this.publisher, this.edition, required this.language, this.licenseText, this.permissionReference, this.version, this.checksum, this.verifiedBy, this.verifiedAt, required this.createdAt});
  final int id, createdAt;
  final String sourceCode, contentType, title, language;
  final String? author, publisher, edition, licenseText, permissionReference, version, checksum, verifiedBy;
  final int? verifiedAt;
  factory ContentSource.fromMap(Map<String, Object?> m) => ContentSource(id: m['id'] as int, sourceCode: m['source_code'] as String, contentType: m['content_type'] as String, title: m['title'] as String, author: m['author'] as String?, publisher: m['publisher'] as String?, edition: m['edition'] as String?, language: m['language'] as String, licenseText: m['license_text'] as String?, permissionReference: m['permission_reference'] as String?, version: m['version'] as String?, checksum: m['checksum'] as String?, verifiedBy: m['verified_by'] as String?, verifiedAt: m['verified_at'] as int?, createdAt: m['created_at'] as int);
}
