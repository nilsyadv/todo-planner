import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/email_auth.dart';
import '../data/saved_login.dart';
import '../domain/account.dart';
import 'auth_providers.dart';

/// A login the person may want saved on this device; the app asks once the
/// home page is showing (the login page is already gone by then).
class SaveOffer {
  const SaveOffer(this.email, this.password);

  final String email;
  final String password;
}

class SaveOfferController extends Notifier<SaveOffer?> {
  @override
  SaveOffer? build() => null;

  /// Remembers the offer when it makes sense: the device has a lock and this
  /// exact login is not saved yet.
  Future<void> offer(String email, String password) async {
    final normalized = EmailAuthService.normalizeEmail(email);
    if (!await ref.read(deviceLockProvider).isAvailable()) return;
    final saved = await ref.read(savedLoginStoreProvider).read();
    if (saved != null &&
        saved.email == normalized &&
        saved.password == password) {
      return;
    }
    state = SaveOffer(normalized, password);
  }

  void clear() => state = null;
}

final saveOfferProvider = NotifierProvider<SaveOfferController, SaveOffer?>(
  SaveOfferController.new,
);

/// The email of the login saved on this device (null = none). The password
/// itself is never held in state.
class SavedLoginController extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async =>
      (await ref.watch(savedLoginStoreProvider).read())?.email;

  Future<void> save(String email, String password) async {
    final normalized = EmailAuthService.normalizeEmail(email);
    await ref
        .read(savedLoginStoreProvider)
        .save(SavedLogin(email: normalized, password: password));
    state = AsyncData(normalized);
  }

  Future<void> remove() async {
    await ref.read(savedLoginStoreProvider).clear();
    state = const AsyncData(null);
  }

  /// Fingerprint or screen lock first, then the normal email login with the
  /// saved password. Throws [AuthException] with a readable message.
  Future<void> unlockAndLogIn() async {
    final ok = await ref
        .read(deviceLockProvider)
        .unlock('Unlock to log in to TODO Planner');
    if (!ok) throw const AuthException('Unlock was cancelled.');
    final saved = await ref.read(savedLoginStoreProvider).read();
    if (saved == null) {
      state = const AsyncData(null);
      throw const AuthException(
        'No saved login found. Log in with your password.',
      );
    }
    try {
      await ref
          .read(authControllerProvider.notifier)
          .logInWithEmail(email: saved.email, password: saved.password);
    } on AuthException catch (e) {
      throw AuthException(
        '${e.message} If you changed your password, forget the saved login '
        'and save it again.',
        code: e.code,
      );
    }
  }
}

final savedLoginProvider =
    AsyncNotifierProvider<SavedLoginController, String?>(
      SavedLoginController.new,
    );
