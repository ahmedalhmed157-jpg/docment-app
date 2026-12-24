import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/platform/open_file.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../services/download_service.dart';
import 'trash_page.dart';

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  static const DownloadService _service = DownloadService();
  List<DownloadEntry> _entries = const <DownloadEntry>[];
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final entries = await _service.list();
      if (!mounted) return;
      setState(() {
        _entries = entries;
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

  Future<void> _open(DownloadEntry entry) async {
    final opened = await openStoredFile(entry.path, name: entry.name);
    if (!mounted) return;
    if (!opened) {
      AppSnack.show(context, context.strings.openFailed, error: true);
    }
  }

  Future<void> _delete(DownloadEntry entry) async {
    final strings = context.strings;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.delete,
      message: '${entry.name}\n${strings.fileTrashConfirm}',
      destructive: true,
    );
    if (!confirmed) return;
    final deleted = await _service.delete(entry);
    if (!mounted) return;
    if (!deleted) {
      AppSnack.show(context, strings.operationFailed, error: true);
      return;
    }
    final navigator = Navigator.of(context);
    AppSnack.show(
      context,
      strings.downloadDeleted,
      action: SnackBarAction(
        label: strings.trash,
        textColor: context.colors.primary,
        onPressed: () => navigator.push<void>(
          MaterialPageRoute<void>(builder: (_) => const TrashPage()),
        ),
      ),
    );
    _load();
  }

  IconData _iconFor(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      case 'txt':
        return Icons.text_snippet_rounded;
      case 'jpg':
      case 'jpeg':
      case 'png':
        return Icons.image_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(title: Text(strings.downloads)),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeletonList(count: 5),
            )
          : _loadError
          ? AppErrorState(message: strings.loadFailed, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: _entries.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        AppEmptyState(
                          icon: Icons.download_done_rounded,
                          title: strings.noDownloads,
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _entries.length,
                      itemBuilder: (context, index) {
                        final entry = _entries[index];
                        final color = entry.isPdf
                            ? colors.danger
                            : entry.isImage
                            ? colors.primary
                            : colors.secondary;
                        return SurfaceCard(
                          margin: const EdgeInsets.only(bottom: 9),
                          padding: const EdgeInsets.all(11),
                          onTap: () => _open(entry),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  _iconFor(entry.extension),
                                  color: color,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${formatFileSize(entry.size)} · '
                                      '${formatDateTime(entry.modifiedAt)}',
                                      style: TextStyle(
                                        color: colors.textSecondary,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  color: colors.textSecondary,
                                ),
                                onSelected: (value) {
                                  if (value == 'open') _open(entry);
                                  if (value == 'delete') _delete(entry);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem<String>(
                                    value: 'open',
                                    child: ListTile(
                                      dense: true,
                                      leading: const Icon(
                                        Icons.open_in_new_rounded,
                                      ),
                                      title: Text(strings.open),
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'delete',
                                    child: ListTile(
                                      dense: true,
                                      leading: Icon(
                                        Icons.delete_outline_rounded,
                                        color: colors.danger,
                                      ),
                                      title: Text(strings.delete),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
