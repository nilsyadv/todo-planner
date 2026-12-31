import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../categories/presentation/screens/categories_screen.dart';
import '../../shell/presentation/top_nav.dart';
import '../../templates/presentation/templates_screen.dart';

/// Categories and templates on one page. The address says which one shows
/// (`/library`, `/library?tab=templates`), so links always land right.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.templates = false});

  final bool templates;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _templates = GlobalKey<TemplatesViewState>();
  bool _templateOpen = false;

  @override
  void didUpdateWidget(LibraryScreen old) {
    super.didUpdateWidget(old);
    if (!widget.templates) _templateOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final inline = topNavInline(context);
    final views = SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: false, label: Text('Categories')),
        ButtonSegment(value: true, label: Text('Templates')),
      ],
      selected: {widget.templates},
      onSelectionChanged: (v) =>
          context.go(v.first ? '/library?tab=templates' : '/library'),
    );
    final add = PageAction(
      'New category',
      tooltip: 'Add category',
      onPressed: () => editCategory(context, ref, null),
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MainPageHeader(
          left: PageTitle(widget.templates ? 'Templates' : 'Categories'),
          right: inline
              ? views
              : widget.templates
              ? const SizedBox.shrink()
              : add,
        ),
        if (!inline) ...[
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: views,
          ),
        ],
        const SizedBox(height: 14),
      ],
    );

    return PopScope(
      // Back first closes an open template, then leaves the page.
      canPop: !_templateOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _templates.currentState?.close();
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: widget.templates
              ? TemplatesView(
                  key: _templates,
                  header: header,
                  onOpenChanged: (open) => setState(() => _templateOpen = open),
                )
              : CategoriesView(header: header, action: inline ? add : null),
        ),
      ),
    );
  }
}
