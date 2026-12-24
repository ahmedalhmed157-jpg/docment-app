import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/settings/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../finance/smart_search.dart';
import '../../data/document_history_service.dart';
import '../../data/saved_ocr_document.dart';
import '../document_actions.dart';
import '../widgets/document_card.dart';

class DocumentHistoryPage extends StatefulWidget {
  final ValueChanged<int>? onNavigate;

  const DocumentHistoryPage({super.key, this.onNavigate});

  @override
  State<DocumentHistoryPage> createState() => _DocumentHistoryPageState();
}

class _DocumentHistoryPageState extends State<DocumentHistoryPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _filter = 'all';
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final documents = await _history.getDocuments();
      if (!mounted) return;
      setState(() {
        _documents = documents;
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

  List<SavedOcrDocument> get _filtered {
    return _documents
        .where((document) {
          final matchesFilter = switch (_filter) {
            'ocr' => document.isOcr,
            'scan' => !document.isOcr,
            _ => true,
          };
          if (!matchesFilter) return false;
          if (_query.trim().isEmpty) return true;
          // Uses the same search engine as the Smart Search page so amounts,
          // stores and Arabic-Indic digits work everywhere.
          return SmartSearch.matches(document, _query);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final settings = AppSettingsScope.of(context);
    final documents = _filtered;
    final latest = documents.isEmpty ? null : documents.first;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
          children: [
            AppPageHeader(
              title: strings.historyTitle(
                settings.userName.isEmpty
                    ? strings.greetingFallback
                    : settings.userName,
              ),
              subtitle: strings.historySubtitle,
              icon: Icons.history_rounded,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: strings.searchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterButton(
                    label: strings.filterAll,
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: strings.filterOcr,
                    selected: _filter == 'ocr',
                    color: colors.primary,
                    onTap: () => setState(() => _filter = 'ocr'),
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: strings.filterScan,
                    selected: _filter == 'scan',
                    color: colors.secondary,
                    onTap: () => setState(() => _filter = 'scan'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: AppSkeletonList(count: 4),
              )
            else if (_loadError)
              SurfaceCard(
                child: AppErrorState(
                  message: strings.loadFailed,
                  onRetry: _load,
                ),
              )
            else if (documents.isEmpty)
              SurfaceCard(
                child: AppEmptyState(
                  icon: _query.isEmpty
                      ? Icons.history_toggle_off_rounded
                      : Icons.search_off_rounded,
                  title: _query.isEmpty
                      ? strings.noDocuments
                      : strings.noSearchResults,
                  message: _query.isEmpty ? strings.noDocumentsHint : null,
                  actionLabel: _query.isEmpty && widget.onNavigate != null
                      ? strings.scanAction
                      : null,
                  onAction: _query.isEmpty && widget.onNavigate != null
                      ? () => widget.onNavigate!(0)
                      : null,
                ),
              )
            else ...[
              if (latest != null && _query.isEmpty) ...[
                SectionHeader(title: strings.latestDocument),
                const SizedBox(height: 10),
                _latestCard(context, latest),
                const SizedBox(height: 20),
              ],
              SectionHeader(title: strings.allDocuments),
              const SizedBox(height: 8),
              Text(
                '${documents.length} ${strings.documents}',
                style: TextStyle(color: colors.textSecondary, fontSize: 11.5),
              ),
              const SizedBox(height: 10),
              for (final document in documents)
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
          ],
        ),
      ),
    );
  }

  Widget _latestCard(BuildContext context, SavedOcrDocument document) {
    final colors = context.colors;
    final strings = context.strings;
    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          colors.primary.withValues(alpha: 0.09),
          colors.secondary.withValues(alpha: 0.04),
        ],
      ),
      border: Border.all(color: colors.primary.withValues(alpha: 0.14)),
      onTap: () => DocumentActions.open(context, document, onChanged: _load),
      child: Row(
        children: [
          GradientIcon(
            icon: document.isOcr
                ? Icons.text_snippet_rounded
                : Icons.document_scanner_rounded,
            size: 46,
          ),
          const SizedBox(width: 12),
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
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${strings.lastModified}: ${formatDateTime(document.updatedAt)}',
                  style: TextStyle(color: colors.textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  children: [
                    PillBadge(
                      label: document.isOcr
                          ? strings.ocrSource
                          : strings.scanSource,
                      color: document.isOcr ? colors.primary : colors.secondary,
                    ),
                    PillBadge(
                      label: strings.pagesCount(document.imagePaths.length),
                      color: colors.textSecondary,
                      icon: Icons.layers_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? color;
  final VoidCallback onTap;

  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = color ?? colors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? tone.withValues(alpha: 0.17) : colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? tone.withValues(alpha: 0.6) : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? tone : colors.textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
