import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/auth/data/saved_login.dart';

import '../../support/fake_auth.dart';
import '../../support/test_app.dart';

void main() {
  setUpAll(TestApp.setUpAll);

  test('the saved password follows a password change', () async {
    final store = MemorySavedLoginStore()
      ..login = const SavedLogin(email: 'a@b.co', password: 'old-password');
    await store.updatePasswordFor('other@b.co', 'x');
    expect(store.login?.password, 'old-password');
    await store.updatePasswordFor('a@b.co', 'new-password');
    expect(store.login?.password, 'new-password');
  });
}
