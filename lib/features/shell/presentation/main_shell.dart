import 'package:flutter/material.dart';

import '../../account/presentation/pages/account_page.dart';
import '../../document_history/presentation/pages/document_history_page.dart';
import '../../library/presentation/pages/library_page.dart';
import '../../ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import '../../scan/presentation/pages/scan_page.dart';
import 'widgets/floating_nav_bar.dart';

/// Four destinations with the scanner as the default/home tab. Pages are kept
/// alive so switching tabs no longer discards scroll position, search text or
/// in-progress state.
class MainShell extends StatefulWidget {
  final OcrViewModel viewModel;

  const MainShell({super.key, required this.viewModel});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _select(int index) {
    if (_index == index) return;
    setState(() => _index = index);
  }

  Widget _pageFor(int index) {
    switch (index) {
      case 1:
        return const LibraryPage();
      case 2:
        return DocumentHistoryPage(onNavigate: _select);
      case 3:
        return const AccountPage();
      case 0:
      default:
        return ScanPage(viewModel: widget.viewModel, onNavigate: _select);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _select(0);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: IndexedStack(
          index: _index,
          children: [
            for (var index = 0; index < 4; index++)
              KeyedSubtree(
                key: PageStorageKey<int>(index),
                child: _pageFor(index),
              ),
          ],
        ),
        bottomNavigationBar: FloatingNavBar(index: _index, onSelected: _select),
      ),
    );
  }
}
