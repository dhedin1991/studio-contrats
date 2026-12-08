import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'security_service.dart';

final securityServiceProvider =
    Provider<SecurityService>((ref) => SecurityService(ref.watch(databaseProvider)));

/// Remplacé dans main() par la configuration enregistrée.
final initialSecurityProvider = Provider<SecurityConfig>((ref) => const SecurityConfig());

class SecurityConfigController extends Notifier<SecurityConfig> {
  @override
  SecurityConfig build() => ref.read(initialSecurityProvider);

  Future<void> refresh() async {
    state = await ref.read(securityServiceProvider).load();
  }
}

final securityConfigProvider =
    NotifierProvider<SecurityConfigController, SecurityConfig>(SecurityConfigController.new);

/// true = l'application est verrouillée (écran de connexion affiché).
class LockController extends Notifier<bool> {
  @override
  bool build() => ref.read(initialSecurityProvider).configured;

  void lock() {
    if (ref.read(securityConfigProvider).configured) state = true;
  }

  void unlock() => state = false;
}

final lockProvider = NotifierProvider<LockController, bool>(LockController.new);
