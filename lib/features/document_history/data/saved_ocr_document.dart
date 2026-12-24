class SavedOcrDocument {
  final String id;
  final String title;
  final String source;
  final List<String> imagePaths;
  final List<String> extractedTexts;

  /// Structured receipt data returned by Gemini for this document, if any.
  final Map<String, dynamic>? receiptData;

  /// Document-level intelligence (seller, dates, summary, uncertain fields).
  /// Optional so documents saved before this field existed still decode.
  final Map<String, dynamic>? smartData;

  /// Untouched page paths kept beside the processed ones, so the original and
  /// filtered images can still be compared after reopening a saved document.
  /// Null for documents saved before image comparison existed.
  final List<String>? sourceImagePaths;

  /// Filter name per page, aligned with [imagePaths]. Null for legacy pages.
  final List<String>? imageFilters;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final DateTime? deletedAt;
  final String? lockCodeHash;

  /// Whether the user explicitly saved this document to the Library.
  /// History entries are created automatically and stay unsaved until the
  /// user chooses "Save file".
  final bool isSaved;

  const SavedOcrDocument({
    required this.id,
    required this.title,
    required this.source,
    required this.imagePaths,
    required this.extractedTexts,
    this.receiptData,
    this.smartData,
    this.sourceImagePaths,
    this.imageFilters,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.deletedAt,
    this.lockCodeHash,
    this.isSaved = false,
  });

  bool get hasText => extractedTexts.any((text) => text.trim().isNotEmpty);
  bool get isLocked => lockCodeHash != null && lockCodeHash!.isNotEmpty;
  bool get isOcr => source.toLowerCase() == 'ocr';

  /// Legacy documents have no separate source copy; their saved pages are the
  /// only originals available.
  List<String> get effectiveSourceImagePaths => sourceImagePaths ?? imagePaths;

  String get combinedText => extractedTexts
      .asMap()
      .entries
      .where((entry) => entry.value.trim().isNotEmpty)
      .map((entry) {
        if (extractedTexts.length == 1) return entry.value.trim();
        return '--- ${entry.key + 1} ---\n${entry.value.trim()}';
      })
      .join('\n\n');

  SavedOcrDocument copyWith({
    String? title,
    String? source,
    List<String>? imagePaths,
    List<String>? extractedTexts,
    Map<String, dynamic>? receiptData,
    bool clearReceiptData = false,
    Map<String, dynamic>? smartData,
    bool clearSmartData = false,
    List<String>? sourceImagePaths,
    List<String>? imageFilters,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isDeleted,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    String? lockCodeHash,
    bool clearLockCodeHash = false,
    bool? isSaved,
  }) {
    return SavedOcrDocument(
      id: id,
      title: title ?? this.title,
      source: source ?? this.source,
      imagePaths: imagePaths ?? this.imagePaths,
      extractedTexts: extractedTexts ?? this.extractedTexts,
      receiptData: clearReceiptData ? null : (receiptData ?? this.receiptData),
      smartData: clearSmartData ? null : (smartData ?? this.smartData),
      sourceImagePaths: sourceImagePaths ?? this.sourceImagePaths,
      imageFilters: imageFilters ?? this.imageFilters,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      lockCodeHash: clearLockCodeHash
          ? null
          : (lockCodeHash ?? this.lockCodeHash),
      isSaved: isSaved ?? this.isSaved,
    );
  }

  static Map<String, dynamic>? _decodeReceiptData(Object? value) {
    if (value is! Map) return null;
    return Map<String, dynamic>.from(value);
  }

  static List<String>? _decodeStringList(Object? value) {
    if (value is! List) return null;
    return value.whereType<String>().toList(growable: false);
  }

  factory SavedOcrDocument.fromJson(Map<String, dynamic> json) {
    return SavedOcrDocument(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Saved document',
      source: json['source'] as String? ?? 'ocr',
      imagePaths: (json['imagePaths'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      extractedTexts: (json['extractedTexts'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      receiptData: _decodeReceiptData(json['receiptData']),
      smartData: _decodeReceiptData(json['smartData']),
      sourceImagePaths: _decodeStringList(json['sourceImagePaths']),
      imageFilters: _decodeStringList(json['imageFilters']),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isDeleted: json['isDeleted'] as bool? ?? false,
      deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? ''),
      lockCodeHash: json['lockCodeHash'] as String?,
      // Documents saved before the Library was separated from History were
      // always shown in Saved, so keep them there after the upgrade.
      isSaved: json['isSaved'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'source': source,
    'imagePaths': imagePaths,
    'extractedTexts': extractedTexts,
    'receiptData': receiptData,
    'smartData': smartData,
    if (sourceImagePaths != null) 'sourceImagePaths': sourceImagePaths,
    if (imageFilters != null) 'imageFilters': imageFilters,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isDeleted': isDeleted,
    'deletedAt': deletedAt?.toIso8601String(),
    'lockCodeHash': lockCodeHash,
    'isSaved': isSaved,
  };
}
