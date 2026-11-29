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
          // Two pill tabs in the theme's colours, not a plain underline.
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                height: 46,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TabBar(
                  controller: _tabs,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  splashFactory: NoSplash.splashFactory,
                  indicator: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  labelColor: Theme.of(context).colorScheme.onPrimary,
                  unselectedLabelColor: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                  tabs: const [
                    Tab(
                      height: 38,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.label_outline, size: 18),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Categories',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tab(
                      height: 38,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.dashboard_customize_outlined, size: 18),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Templates',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        floatingActionButton: _tabs.index == 0
            ? FloatingActionButton.extended(
                heroTag: null,
                shape: const StadiumBorder(),
                tooltip: 'Add category',
                onPressed: () => editCategory(context, ref, null),
                icon: const Icon(Icons.add),
                label: const Text('New category'),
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
