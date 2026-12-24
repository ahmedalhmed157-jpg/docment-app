import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../data/document_history_service.dart';
import '../../data/saved_ocr_document.dart';
import '../document_actions.dart';
import '../widgets/document_card.dart';

class SavedDocumentsPage extends StatefulWidget {
  const SavedDocumentsPage({super.key});

  @override
  State<SavedDocumentsPage> createState() => _SavedDocumentsPageState();
}

class _SavedDocumentsPageState extends State<SavedDocumentsPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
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
      final documents = await _history.getSavedDocuments();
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(title: Text(strings.saved)),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: AppSkeletonList(count: 5),
            )
          : _loadError
          ? AppErrorState(message: strings.loadFailed, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: _documents.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        AppEmptyState(
                          icon: Icons.bookmark_border_rounded,
                          title: strings.noDocuments,
                          message: strings.noDocumentsHint,
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final document in _documents)
                          DocumentCard(
                            document: document,
                            onTap: () => DocumentActions.open(
                              context,
                              document,
                              onChanged: _load,
                            ),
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
