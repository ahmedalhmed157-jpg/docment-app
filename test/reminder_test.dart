import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedOcrDocument _document({required String id, bool isDeleted = false}) {
  return SavedOcrDocument(
    id: id,
    title: 'عقد $id',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['عقد إيجار'],
    smartData: <String, dynamic>{
      'important_dates': [
        {'label': 'انتهاء الضمان', 'date': '2026-12-01'},
      ],
    },
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
    isDeleted: isDeleted,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('stores, toggles and removes manual reminders', () async {
    final store = ReminderStore();
    final reminder = Reminder(
      id: 'manual',
      documentId: 'doc',
      title: 'دفع الفاتورة',
      dueAt: DateTime(2026, 12, 1),
      source: ReminderSource.manual,
    );

    await store.add(reminder);
    expect((await store.load()).single.title, 'دفع الفاتورة');

    await store.setDone('manual', true);
    expect((await store.load()).single.done, isTrue);

    await store.remove('manual');
    expect(await store.load(), isEmpty);
  });

  test('derives extracted dates once and keeps them in sync', () async {
    final store = ReminderStore();
    final documents = [_document(id: 'doc-1'), _document(id: 'doc-2')];

    final first = await store.syncExtracted(documents);
    final second = await store.syncExtracted(documents);

    expect(first, hasLength(2));
    expect(second, hasLength(2));
    expect(first.map((item) => item.id), second.map((item) => item.id));
    expect(
      first.every((item) => item.source == ReminderSource.extracted),
      isTrue,
    );
  });

  test('drops extracted reminders when their document is deleted', () async {
    final store = ReminderStore();
    await store.add(
      Reminder(
        id: 'manual',
        documentId: 'doc',
        title: 'يدوي',
        dueAt: DateTime(2026, 12, 1),
        source: ReminderSource.manual,
      ),
    );
    await store.syncExtracted([_document(id: 'gone', isDeleted: true)]);

    final reminders = await store.load();
    expect(reminders, hasLength(1));
    expect(reminders.single.source, ReminderSource.manual);
  });

  test('reports overdue and due-soon reminders without notifying', () {
    final now = DateTime(2026, 11, 25);
    final overdue = Reminder(
      id: 'a',
      documentId: 'd',
      title: 'متأخر',
      dueAt: DateTime(2026, 11, 24),
    );
    final soon = Reminder(
      id: 'b',
      documentId: 'd',
      title: 'قريب',
      dueAt: DateTime(2026, 11, 28),
    );
    final done = overdue.copyWith(done: true);

    expect(overdue.isOverdue(now), isTrue);
    expect(soon.isDueSoon(now), isTrue);
    expect(done.isOverdue(now), isFalse);
  });

  test(
    'a corrupt stored list is ignored instead of crashing the app',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        ReminderStore.storageKey: 'not json',
      });
      expect(await ReminderStore().load(), isEmpty);
    },
  );

  test('one malformed record does not erase the valid reminders', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ReminderStore.storageKey: jsonEncode(<Object>[
        <String, dynamic>{
          'id': 'good',
          'documentId': '',
          'title': 'سليم',
          'dueAt': '2026-12-01T00:00:00.000',
          'done': false,
          'source': 'manual',
        },
        <String, dynamic>{
          'id': 'bad',
          'documentId': '',
          'title': 'تالف',
          'dueAt': 'not-a-date',
        },
      ]),
    });

    final store = ReminderStore();
    final reminders = await store.load();
    expect(reminders, hasLength(1));
    expect(reminders.single.id, 'good');

    await store.add(
      Reminder(
        id: 'another',
        documentId: '',
        title: 'جديد',
        dueAt: DateTime(2026, 12, 2),
        source: ReminderSource.manual,
      ),
    );
    final saved = await store.load();
    expect(saved.map((item) => item.id), ['good', 'another']);
  });
}
