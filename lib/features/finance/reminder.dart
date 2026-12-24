import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../document_history/data/saved_ocr_document.dart';
import 'smart_document_data.dart';

enum ReminderSource { extracted, manual }

class Reminder {
  final String id;
  final String documentId;
  final String title;
  final DateTime dueAt;
  final bool done;
  final ReminderSource source;

  const Reminder({
    required this.id,
    required this.documentId,
    required this.title,
    required this.dueAt,
    this.done = false,
    this.source = ReminderSource.extracted,
  });

  Reminder copyWith({bool? done}) => Reminder(
    id: id,
    documentId: documentId,
    title: title,
    dueAt: dueAt,
    done: done ?? this.done,
    source: source,
  );

  factory Reminder.fromJson(Map<String, dynamic> json) {
    final dueAt = DateTime.tryParse(json['dueAt'] as String? ?? '');
    if (dueAt == null) {
      throw const FormatException('Invalid reminder due date');
    }
    return Reminder(
      id: json['id'] as String? ?? '',
      documentId: json['documentId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      dueAt: dueAt,
      done: json['done'] as bool? ?? false,
      source: (json['source'] as String?) == 'manual'
          ? ReminderSource.manual
          : ReminderSource.extracted,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'documentId': documentId,
    'title': title,
    'dueAt': dueAt.toIso8601String(),
    'done': done,
    'source': source == ReminderSource.manual ? 'manual' : 'extracted',
  };
}

/// Small durable list of in-app reminders. It uses the same SharedPreferences
/// storage on every supported platform because reminders are a few records,
/// not a document store. Documents stay the source of truth: extracted
/// reminders are re-derived from them and removed when the document is gone.
class ReminderStore {
  static const String storageKey = 'smart.reminders';

  Future<List<Reminder>> load() async => (await _read()).reminders;

  /// Reads the store without ever replacing unreadable data. `ok` is false
  /// when storage itself failed; a single bad record is skipped but the rest
  /// are kept, so one corrupt reminder cannot erase the whole list.
  Future<({List<Reminder> reminders, bool ok})> _read() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return (reminders: const <Reminder>[], ok: true);
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return (reminders: const <Reminder>[], ok: true);
      }
      final reminders = <Reminder>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        try {
          final reminder = Reminder.fromJson(item);
          if (reminder.id.isNotEmpty) reminders.add(reminder);
        } on FormatException {
          // Skip only this record; valid manual reminders must survive.
        } catch (_) {
          // Same policy for any other malformed record.
        }
      }
      return (reminders: List<Reminder>.unmodifiable(reminders), ok: true);
    } catch (_) {
      // Missing plugin, corrupt JSON or a disabled store must never block the
      // dashboard; reminders are an optional convenience.
      return (reminders: const <Reminder>[], ok: false);
    }
  }

  Future<void> save(List<Reminder> reminders) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        storageKey,
        jsonEncode(reminders.map((reminder) => reminder.toJson()).toList()),
      );
    } catch (_) {
      // Storage can be unavailable in tests or private browsing. The in-memory
      // result is still returned to the caller.
    }
  }

  Future<void> add(Reminder reminder) async {
    final read = await _read();
    if (!read.ok) return;
    if (read.reminders.any((item) => item.id == reminder.id)) return;
    await save(<Reminder>[...read.reminders, reminder]);
  }

  Future<void> setDone(String id, bool done) async {
    final read = await _read();
    if (!read.ok) return;
    final reminders = List<Reminder>.of(read.reminders);
    final index = reminders.indexWhere((item) => item.id == id);
    if (index < 0) return;
    reminders[index] = reminders[index].copyWith(done: done);
    await save(reminders);
  }

  Future<void> remove(String id) async {
    final read = await _read();
    if (!read.ok) return;
    await save(read.reminders.where((item) => item.id != id).toList());
  }

  /// Adds due dates printed in documents and drops extracted reminders whose
  /// document no longer exists. Manual reminders are untouched.
  Future<List<Reminder>> syncExtracted(
    Iterable<SavedOcrDocument> documents,
  ) async {
    final read = await _read();
    final existing = read.reminders;
    final liveIds = documents
        .where((document) => !document.isDeleted && !document.isLocked)
        .map((document) => document.id)
        .toSet();
    final reminders = <Reminder>[
      ...existing.where(
        (reminder) =>
            reminder.source == ReminderSource.manual ||
            liveIds.contains(reminder.documentId),
      ),
    ];
    final knownIds = reminders.map((reminder) => reminder.id).toSet();

    for (final document in documents) {
      if (document.isDeleted || document.isLocked) continue;
      final smart = SmartDocumentData.from(
        smartData: document.smartData,
        receiptData: document.receiptData,
      );
      for (final date in smart.dates) {
        final id = _idFor(document.id, date.label, date.date);
        if (knownIds.contains(id)) continue;
        knownIds.add(id);
        reminders.add(
          Reminder(
            id: id,
            documentId: document.id,
            title: date.label,
            dueAt: date.date,
          ),
        );
      }
    }
    reminders.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    // Never overwrite a store that could not be read; otherwise valid records
    // would be destroyed by a temporary storage failure.
    if (read.ok) await save(reminders);
    return reminders;
  }

  static String _idFor(String documentId, String label, DateTime date) {
    final payload = utf8.encode(
      '$documentId|$label|${date.year}-${date.month}-${date.day}',
    );
    return sha256.convert(payload).toString().substring(0, 24);
  }
}

extension ReminderStatus on Reminder {
  bool isOverdue(DateTime now) => !done && dueAt.isBefore(now);

  bool isDueSoon(DateTime now, {Duration window = const Duration(days: 7)}) =>
      !done && !dueAt.isBefore(now) && dueAt.difference(now) <= window;
}
