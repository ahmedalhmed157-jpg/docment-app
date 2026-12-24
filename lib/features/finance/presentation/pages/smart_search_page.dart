import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../smart_search.dart';

class SmartSearchPage extends StatefulWidget {
  const SmartSearchPage({super.key});

  @override
  State<SmartSearchPage> createState() => _SmartSearchPageState();
}

class _SmartSearchPageState extends State<SmartSearchPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();

  final TextEditingController _controller = TextEditingController();
  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  String _query = '';
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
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

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final results = SmartSearch.find(_documents, _query);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.quickSearch),
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              AppPageHeader(
                title: strings.quickSearch,
                subtitle: strings.smartSearchSubtitle,
                icon: Icons.search_rounded,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: strings.smartSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: strings.clear,
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (_query.trim().isNotEmpty)
                Text(
                  strings.searchResults(results.length),
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const SizedBox(height: 8),
              if (_loading)
                const AppSkeletonList(count: 3)
              else if (_loadError)
                SurfaceCard(
                  child: AppErrorState(
                    message: strings.loadFailed,
                    onRetry: _load,
                  ),
                )
              else if (_query.trim().isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.search_rounded,
                    title: strings.smartSearchHint,
                    message: strings.smartSearchSubtitle,
                    compact: true,
                  ),
                )
              else if (results.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.search_off_rounded,
                    title: strings.noResults,
                    message: strings.smartSearchHint,
                    compact: true,
                  ),
                )
              else
                for (final result in results)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    onTap: () => DocumentActions.open(
                      context,
                      result.document,
                      onChanged: _load,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                result.document.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              formatDate(result.document.createdAt),
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final field in result.fields)
                              PillBadge(
                                label: _fieldLabel(field, strings),
                                color: colors.secondary,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  String _fieldLabel(SmartSearchField field, AppStrings strings) {
    return switch (field) {
      SmartSearchField.title => strings.documentTitle,
      SmartSearchField.text => strings.pageText,
      SmartSearchField.store => strings.storeLabel,
      SmartSearchField.summary => strings.summaryTitle,
      SmartSearchField.item => strings.itemsCount,
      SmartSearchField.amount => strings.financialTotal,
      SmartSearchField.date => strings.purchaseDateLabel,
    };
  }
}
