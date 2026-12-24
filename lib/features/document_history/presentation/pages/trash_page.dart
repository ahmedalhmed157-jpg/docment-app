import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../data/document_history_service.dart';
import '../../data/saved_ocr_document.dart';
import '../../services/download_service.dart';

class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();
  static const DownloadService _downloads = DownloadService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  List<DownloadEntry> _files = const <DownloadEntry>[];
  bool _loading = true;
  bool _loadError = false;

  bool get _isEmpty => _documents.isEmpty && _files.isEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final documents = await _history.getDeletedDocuments();
      final files = await _downloads.trashed();
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _files = files;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  Future<void> _restore(SavedOcrDocument document) async {
    final strings = context.strings;
    await _history.restoreDocument(document.id);
    if (!mounted) return;
    AppSnack.show(context, strings.restoreSuccess);
    _load();
  }

  Future<void> _delete(SavedOcrDocument document) async {
    final strings = context.strings;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.deletePermanently,
      message: strings.deletePermanentlyConfirm,
      destructive: true,
    );
    if (!confirmed) return;
    await _history.permanentlyDeleteDocument(document.id);
    if (!mounted) return;
    AppSnack.show(context, strings.deletePermanentlySuccess);
    _load();
  }

  Future<void> _restoreFile(DownloadEntry file) async {
    final strings = context.strings;
    final restored = await _downloads.restore(file);
    if (!mounted) return;
    AppSnack.show(
      context,
      restored ? strings.restoreFileSuccess : strings.operationFailed,
      error: !restored,
    );
    _load();
  }

  Future<void> _deleteFile(DownloadEntry file) async {
    final strings = context.strings;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.deletePermanently,
      message: '${file.name}\n${strings.deletePermanentlyConfirm}',
      destructive: true,
    );
    if (!confirmed) return;
    await _downloads.deletePermanently(file);
    if (!mounted) return;
    AppSnack.show(context, strings.deletePermanentlySuccess);
    _load();
  }

  Future<void> _emptyTrash() async {
    final strings = context.strings;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.emptyTrash,
      message: strings.emptyTrashConfirm,
      destructive: true,
    );
    if (!confirmed) return;
    await _history.emptyTrash();
    await _downloads.emptyTrash();
    if (!mounted) return;
    AppSnack.show(context, strings.deletePermanentlySuccess);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(strings.trash),
        actions: [
          if (!_isEmpty)
            IconButton(
              tooltip: strings.emptyTrash,
              onPressed: _emptyTrash,
              icon: const Icon(Icons.delete_forever_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeletonList(count: 5),
            )
          : _loadError
          ? AppErrorState(message: strings.loadFailed, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: _isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        AppEmptyState(
                          icon: Icons.delete_sweep_outlined,
                          title: strings.noTrash,
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_files.isNotEmpty) ...[
                          SectionHeader(title: strings.trashedFiles),
                          const SizedBox(height: 8),
                          for (final file in _files) _fileCard(file),
                          const SizedBox(height: 18),
                        ],
                        if (_documents.isNotEmpty) ...[
                          SectionHeader(title: strings.documents),
                          const SizedBox(height: 8),
                          for (final document in _documents)
                            _documentCard(document),
                        ],
                      ],
                    ),
            ),
    );
  }

  Widget _documentCard(SavedOcrDocument document) {
    final colors = context.colors;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.delete_outline_rounded, color: colors.textSecondary),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatDateTime(document.deletedAt ?? document.updatedAt),
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _actions(
            onRestore: () => _restore(document),
            onDelete: () => _delete(document),
          ),
        ],
      ),
    );
  }

  Widget _fileCard(DownloadEntry file) {
    final colors = context.colors;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.insert_drive_file_outlined,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${formatFileSize(file.size)} · '
                      '${formatDateTime(file.modifiedAt)}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _actions(
            onRestore: () => _restoreFile(file),
            onDelete: () => _deleteFile(file),
          ),
        ],
      ),
    );
  }

  Widget _actions({
    required VoidCallback onRestore,
    required VoidCallback onDelete,
  }) {
    final strings = context.strings;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onRestore,
            icon: const Icon(Icons.restore_rounded, size: 18),
            label: Text(strings.restore),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: onDelete,
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.danger,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: Text(strings.deletePermanently),
          ),
        ),
      ],
    );
  }
}
