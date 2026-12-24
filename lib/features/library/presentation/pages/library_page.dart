import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/settings/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../../document_history/presentation/pages/downloads_page.dart';
import '../../../document_history/presentation/pages/saved_documents_page.dart';
import '../../../document_history/presentation/pages/trash_page.dart';
import '../../../document_history/presentation/widgets/document_card.dart';
import '../../../document_history/services/download_service.dart';
import '../../../document_reader/document_reader_service.dart';
import '../../../document_reader/presentation/pages/document_reader_page.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();
  static const DownloadService _downloadService = DownloadService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  List<SavedOcrDocument> _saved = const <SavedOcrDocument>[];
  List<SavedOcrDocument> _deleted = const <SavedOcrDocument>[];
  int _downloadCount = 0;
  int _trashedFiles = 0;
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
      final documents = await _history.getDocuments();
      final saved = await _history.getSavedDocuments();
      final deleted = await _history.getDeletedDocuments();
      final downloads = await _downloadService.list();
      final trashedFiles = await _downloadService.trashed();
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _saved = saved;
        _deleted = deleted;
        _downloadCount = downloads.length;
        _trashedFiles = trashedFiles.length;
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

  Future<void> _openReader() async {
    try {
      final path = await const DocumentReaderService().pickDocument();
      if (path == null || !mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => DocumentReaderPage(filePath: path),
        ),
      );
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, context.strings.openFailed, error: true);
      }
    }
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final settings = AppSettingsScope.of(context);
    final ocrCount = _documents.where((document) => document.isOcr).length;
    final scanCount = _documents.length - ocrCount;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            AppPageHeader(
              title: strings.libraryTitle(
                settings.userName.isEmpty
                    ? strings.greetingFallback
                    : settings.userName,
              ),
              subtitle: strings.librarySubtitle,
              icon: Icons.collections_bookmark_rounded,
            ),
            const SizedBox(height: 18),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.28,
              children: [
                _LibraryCard(
                  icon: Icons.bookmarks_rounded,
                  title: strings.saved,
                  subtitle: strings.savedHint,
                  count: _saved.length,
                  color: colors.primary,
                  onTap: () => _openPage(const SavedDocumentsPage()),
                ),
                _LibraryCard(
                  icon: Icons.delete_outline_rounded,
                  title: strings.trash,
                  subtitle: strings.trashHint,
                  count: _deleted.length + _trashedFiles,
                  color: colors.danger,
                  onTap: () => _openPage(const TrashPage()),
                ),
                _LibraryCard(
                  icon: Icons.download_rounded,
                  title: strings.downloads,
                  subtitle: strings.downloadsHint,
                  count: _downloadCount,
                  color: colors.warning,
                  onTap: () => _openPage(const DownloadsPage()),
                ),
                _LibraryCard(
                  icon: Icons.menu_book_rounded,
                  title: strings.documentReader,
                  subtitle: strings.readerHint,
                  count: null,
                  color: colors.secondary,
                  onTap: _openReader,
                ),
              ],
            ),
            const SizedBox(height: 14),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.insights_rounded, color: colors.primary, size: 20),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '$ocrCount ${strings.filterOcr} · '
                      '$scanCount ${strings.filterScan}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${_documents.length} ${strings.documents}',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.saved,
              actionLabel: strings.viewAll,
              onAction: () => _openPage(const SavedDocumentsPage()),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const AppSkeletonList(count: 3)
            else if (_loadError)
              SurfaceCard(
                child: AppErrorState(
                  message: strings.loadFailed,
                  onRetry: _load,
                ),
              )
            else if (_saved.isEmpty)
              SurfaceCard(
                child: AppEmptyState(
                  icon: Icons.bookmark_border_rounded,
                  title: strings.noDocuments,
                  message: strings.noDocumentsHint,
                  compact: true,
                ),
              )
            else
              for (final document in _saved.take(4))
                DocumentCard(
                  document: document,
                  onTap: () =>
                      DocumentActions.open(context, document, onChanged: _load),
                  onMenu: () => DocumentActions.showMenu(
                    context,
                    document,
                    onChanged: _load,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int? count;
  final Color color;
  final VoidCallback onTap;

  const _LibraryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: color.withValues(alpha: 0.16)),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const Spacer(),
              if (count != null)
                Text(
                  '$count',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
