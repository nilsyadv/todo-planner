import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/presentation/auth_providers.dart';
import 'tenant.dart';

part 'tenant_providers.g.dart';

/// `main()` replaces this with the registry loaded from disk.
@Riverpod(keepAlive: true)
TenantRegistry tenantRegistry(Ref ref) => MemoryTenantRegistry();

/// The user whose data is on screen, or null while nobody is signed in.
@Riverpod(keepAlive: true)
Tenant? currentTenant(Ref ref) {
  final account = ref.watch(authControllerProvider).value;
  if (account == null) return null;
  return ref.watch(tenantRegistryProvider).resolve(account.tenantKey);
}
