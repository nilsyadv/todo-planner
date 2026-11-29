import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/features/auth/domain/account.dart';
import 'package:planner/features/auth/presentation/auth_providers.dart';
import 'package:planner/features/backup/data/drive_gateway.dart';
import 'package:planner/features/backup/data/onedrive_gateway.dart';
import 'package:planner/features/backup/presentation/backup_providers.dart';

import '../../support/fake_auth.dart';

void main() {
  Future<DriveGateway> gatewayFor(AuthProvider p) async {
    final container = ProviderContainer(
      overrides: [
        accountStoreProvider.overrideWithValue(
          MemoryAccountStore(Account(provider: p, email: 'a@b.c', name: 'A')),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    return container.read(driveGatewayProvider);
  }

  test('a Google account backs up to Google Drive', () async {
    final g = await gatewayFor(AuthProvider.google);
    expect(g, isA<GoogleDriveGateway>());
    expect(g.cloudName, 'Google Drive');
  });

  test('a Microsoft account backs up to OneDrive', () async {
    final g = await gatewayFor(AuthProvider.microsoft);
    expect(g, isA<OneDriveGateway>());
    expect(g.cloudName, 'OneDrive');
  });
}
