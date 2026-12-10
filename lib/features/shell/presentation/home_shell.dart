import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/saved_login_providers.dart';
import '../../onboarding/presentation/tour_providers.dart';
import 'app_drawer.dart';
import 'pill_nav.dart';

/// Lets any tab open the side bar of the shell it lives in.
final homeScaffoldKey = GlobalKey<ScaffoldState>();

/// The three main pages (Tasks, Calendar, Progress) share a side bar that
/// holds the profile and every other destination. There is no bottom bar.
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
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.fingerprint),
        title: const Text('Log in faster next time?'),
        content: Text(
          'Save the login for ${offer.email} on this device. Your '
          'password stays locked: using it needs your fingerprint or '
          'your screen lock (pattern, PIN or password).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (yes ?? false) await saved.save(offer.email, offer.password);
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
    return Scaffold(
      key: homeScaffoldKey,
      drawer: AppDrawer(shell: widget.shell),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(child: widget.shell),
            Positioned.fill(child: PillNav(shell: widget.shell)),
          ],
        ),
      ),
    );
  }
}

/// The ☰ button every main page shows.
class MenuButton extends StatelessWidget {
  const MenuButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Menu',
    icon: const Icon(Icons.menu),
    onPressed: () => homeScaffoldKey.currentState?.openDrawer(),
  );
}
