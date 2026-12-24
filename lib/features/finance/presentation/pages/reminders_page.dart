import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/notifications/app_notification_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../reminder.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();
  final ReminderStore _store = ReminderStore();

  List<Reminder> _reminders = const <Reminder>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final documents = await _history.getDocuments();
      final reminders = await _store.syncExtracted(documents);
      if (!mounted) return;
      setState(() {
        _reminders = reminders;
        _loading = false;
      });
      await _scheduleReminderNotifications(reminders);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scheduleReminderNotifications(List<Reminder> items) async {
    final now = DateTime.now();
    for (final r in items) {
      final dueAt = r.dueAt;
      final id = 2000 + (r.id.hashCode & 0x7fffffff) % 100000;
      if (r.done || !dueAt.isAfter(now)) {
        await AppNotificationService.instance.cancel(id);
        continue;
      }
      await AppNotificationService.instance.schedule(
        id: id,
        title: 'DocumentApp',
        body: r.title,
        when: dueAt,
      );
    }
  }

  Future<void> _toggle(Reminder reminder) async {
    await _store.setDone(reminder.id, !reminder.done);
    await _load();
    if (mounted) {
      AppSnack.show(
        context,
        reminder.done
            ? context.strings.reminderUpdated
            : context.strings.reminderSaved,
      );
    }
  }

  Future<void> _remove(Reminder reminder) async {
    await _store.remove(reminder.id);
    await _load();
    if (mounted) AppSnack.show(context, context.strings.reminderRemoved);
  }

  Future<void> _openDocument(String documentId) async {
    final document = await _history.getDocument(documentId);
    if (!mounted || document == null) return;
    await DocumentActions.open(context, document, onChanged: _load);
  }

  Future<void> _addManual() async {
    final strings = context.strings;
    final titleController = TextEditingController();
    final now = DateTime.now();
    final picked = await showDialog<({String title, DateTime date})>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.colors;
        DateTime date = DateTime(now.year, now.month, now.day);
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.surfaceElevated,
              title: Text(strings.addReminder),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    decoration: InputDecoration(
                      hintText: strings.reminderTitleInput,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.event_outlined, color: colors.primary),
                    title: Text(formatDate(date)),
                    trailing: Text(
                      strings.change,
                      style: TextStyle(fontSize: 12),
                    ),
                    onTap: () async {
                      final selected = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(now.year - 1),
                        lastDate: DateTime(now.year + 5),
                      );
                      if (selected == null) return;
                      setDialogState(() => date = selected);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(strings.cancel),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;
                    Navigator.pop(dialogContext, (title: title, date: date));
                  },
                  child: Text(strings.save),
                ),
              ],
            );
          },
        );
      },
    );
    titleController.dispose();
    if (picked == null || !mounted) return;
    await _store.add(
      Reminder(
        id: 'manual-${DateTime.now().microsecondsSinceEpoch}',
        documentId: '',
        title: picked.title,
        dueAt: picked.date,
        source: ReminderSource.manual,
      ),
    );
    await _load();
    if (mounted) AppSnack.show(context, strings.reminderSaved);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final now = DateTime.now();
    final sorted = List<Reminder>.of(_reminders)
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.reminderTitle),
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: strings.addReminder,
            onPressed: _addManual,
            icon: Icon(Icons.add_rounded, color: colors.primary),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              AppPageHeader(
                title: strings.reminderTitle,
                subtitle: strings.reminderHint,
                icon: Icons.event_available_rounded,
              ),
              const SizedBox(height: 14),
              InfoBanner(
                icon: Icons.info_outline_rounded,
                text: strings.reminderInAppOnly,
                color: colors.secondary,
              ),
              const SizedBox(height: 14),
              if (_loading)
                const AppSkeletonList(count: 3)
              else if (sorted.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.event_available_outlined,
                    title: strings.reminderEmpty,
                    message: strings.reminderHint,
                    actionLabel: strings.addReminder,
                    onAction: _addManual,
                    compact: true,
                  ),
                )
              else
                for (final reminder in sorted)
                  _ReminderCard(
                    reminder: reminder,
                    now: now,
                    strings: strings,
                    colors: colors,
                    onToggle: () => _toggle(reminder),
                    onRemove: () => _remove(reminder),
                    onOpen: reminder.documentId.isEmpty
                        ? null
                        : () => _openDocument(reminder.documentId),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final DateTime now;
  final AppStrings strings;
  final AppColors colors;
  final VoidCallback onToggle;
  final VoidCallback onRemove;
  final VoidCallback? onOpen;

  const _ReminderCard({
    required this.reminder,
    required this.now,
    required this.strings,
    required this.colors,
    required this.onToggle,
    required this.onRemove,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final overdue = reminder.isOverdue(now);
    final soon = reminder.isDueSoon(now);
    final statusColor = reminder.done
        ? colors.success
        : overdue
        ? colors.danger
        : soon
        ? colors.warning
        : colors.primary;
    final statusLabel = reminder.done
        ? strings.done
        : overdue
        ? strings.overdueLabel
        : soon
        ? strings.dueSoonLabel
        : formatDate(reminder.dueAt);

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                reminder.source == ReminderSource.manual
                    ? Icons.alarm_rounded
                    : Icons.auto_awesome_rounded,
                size: 18,
                color: statusColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  reminder.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    decoration: reminder.done
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ),
              PillBadge(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strings.reminderDateInput}: ${formatDate(reminder.dueAt)}',
                  style: TextStyle(color: colors.textSecondary, fontSize: 11),
                ),
              ),
              TextButton(
                onPressed: onToggle,
                child: Text(
                  reminder.done ? strings.restoreReminder : strings.markDone,
                  style: TextStyle(fontSize: 11),
                ),
              ),
              if (onOpen != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: strings.documentTitle,
                  onPressed: onOpen,
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: 17,
                    color: colors.primary,
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: strings.delete,
                onPressed: onRemove,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: colors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
