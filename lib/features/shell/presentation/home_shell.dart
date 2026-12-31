import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/popup.dart';
import '../../auth/presentation/saved_login_providers.dart';
import '../../onboarding/presentation/tour_providers.dart';
import 'app_drawer.dart';
import 'top_nav.dart';

/// Lets any tab open the side bar of the shell it lives in.
final homeScaffoldKey = GlobalKey<ScaffoldState>();

/// The main pages ([NavBranch]) share the top navigation ([TopNav]) and a side
/// bar with the profile and every other destination. There is no bottom bar.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  bool _asking = false;
  bool _tourOpened = false;

  /// After an email login: offer to keep it on this device.
  Future<void> _ask(SaveOffer offer) async {
    _asking = true;
    final offers = ref.read(saveOfferProvider.notifier);
    final saved = ref.read(savedLoginProvider.notifier);
    final yes = await askPopup(
      context,
      icon: Icons.fingerprint,
      title: 'Log in faster next time?',
      message:
          'Save ${offer.email} for quick unlock on this device. Next time, '
          'your fingerprint or screen lock (pattern, PIN or password) logs '
          'you in — no password to type, and none is stored.',
      confirm: 'Save',
      cancel: 'Not now',
    );
    if (yes) await saved.save(offer.email);
    offers.clear();
    _asking = false;
  }

  @override
  Widget build(BuildContext context) {
    // A brand-new account sees the welcome tour once.
    final showTour = ref.watch(shouldShowTourProvider).value ?? false;
    if (showTour && !_tourOpened) {
      _tourOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.push('/welcome');
      });
    }
    final offer = ref.watch(saveOfferProvider);
    if (offer != null && !_asking) {
      _asking = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _asking = false;
        _ask(offer);
      });
    }
    // Back on any other page returns to Today first.
    return PopScope(
      canPop: widget.shell.currentIndex == NavBranch.today.index,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.shell.goBranch(NavBranch.today.index);
      },
      child: Scaffold(
        key: homeScaffoldKey,
        drawer: AppDrawer(shell: widget.shell),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // On wide screens the main pages show it in their own header.
              if (topNavInline(
                context,
                calendar: widget.shell.currentIndex == NavBranch.calendar.index,
              ))
                const SizedBox.shrink()
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: TopNav(shell: widget.shell),
                ),
              Expanded(child: widget.shell),
            ],
          ),
        ),
      ),
    );
  }
}
