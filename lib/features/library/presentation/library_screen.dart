import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../categories/presentation/screens/categories_screen.dart';
import '../../templates/presentation/templates_screen.dart';

/// Categories and templates on one page: two tabs.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initialTab = 0});

  /// 0 = Categories, 1 = Templates.
  final int initialTab;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 1),
  )..addListener(() => setState(() {}));
  final _templates = GlobalKey<TemplatesViewState>();
  bool _templateOpen = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back first closes an open template, then leaves the page.
      canPop: !_templateOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _templates.currentState?.close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Categories & templates'),
          bottom: TabBar(
            controller: _tabs,
            tabs: const [
              Tab(icon: Icon(Icons.label_outline), text: 'Categories'),
              Tab(
                icon: Icon(Icons.dashboard_customize_outlined),
                text: 'Templates',
              ),
            ],
          ),
        ),
        floatingActionButton: _tabs.index == 0
            ? FloatingActionButton(
                heroTag: null,
                tooltip: 'Add category',
                onPressed: () => editCategory(context, ref, null),
                child: const Icon(Icons.add),
              )
            : null,
        body: TabBarView(
          controller: _tabs,
          children: [
            const CategoriesView(),
            TemplatesView(
              key: _templates,
              onOpenChanged: (open) => setState(() => _templateOpen = open),
            ),
          ],
        ),
      ),
    );
  }
}
