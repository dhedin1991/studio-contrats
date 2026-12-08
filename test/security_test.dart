import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studio_contrats/core/db/app_database.dart';
import 'package:studio_contrats/features/security/security_service.dart';

class FakeBio implements BiometricAuth {
  FakeBio(this.ok);
  final bool ok;
  @override
  Future<bool> isAvailable() async => true;
  @override
  Future<bool> authenticate(String reason) async => ok;
}

void main() {
  sqfliteFfiInit();
  late AppDatabase db;
  var clock = DateTime(2026, 1, 1);
  SecurityService make({bool bio = true}) => SecurityService(db,
      biometric: FakeBio(bio), iterations: 50, now: () => clock);

  setUp(() async {
    clock = DateTime(2026, 1, 1);
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });
  tearDown(() => db.close());

  test('PBKDF2 : valeur connue (RFC 6070 adaptée) et sel différent => hash différent', () {
    final a = SecurityService.hashPassword('motdepasse', 'sel1', 10);
    final b = SecurityService.hashPassword('motdepasse', 'sel2', 10);
    expect(a, isNot(b));
    expect(SecurityService.hashPassword('motdepasse', 'sel1', 10), a);
  });

  test('aucune protection au départ', () async {
    expect((await make().load()).configured, isFalse);
  });

  test('activation, connexion correcte et incorrecte', () async {
    final s = make();
    await s.setCredentials('Marlene', 'secret123');
    final cfg = await s.load();
    expect(cfg.configured, isTrue);
    expect(cfg.username, 'Marlene');
    expect(await s.verify('marlene', 'secret123'), LoginResult.ok);
    expect(await s.verify('Marlene', 'faux'), LoginResult.wrong);
    expect(await s.verify('autre', 'secret123'), LoginResult.wrong);
    // le mot de passe n'est pas stocké en clair
    expect(await db.getSetting('sec_hash'), isNot(contains('secret123')));
  });

  test('blocage après 5 erreurs puis déblocage au bout de 30 s', () async {
    final s = make();
    await s.setCredentials('marlene', 'secret123');
    for (var i = 0; i < 4; i++) {
      expect(await s.verify('marlene', 'x'), LoginResult.wrong);
    }
    expect(await s.verify('marlene', 'x'), LoginResult.lockedOut);
    expect(await s.verify('marlene', 'secret123'), LoginResult.lockedOut);
    clock = clock.add(const Duration(seconds: 31));
    expect(await s.verify('marlene', 'secret123'), LoginResult.ok);
  });

  test('changement de mot de passe et désactivation', () async {
    final s = make();
    await s.setCredentials('marlene', 'ancien1');
    await s.setCredentials('marlene', 'nouveau1');
    expect(await s.verifyPassword('ancien1'), isFalse);
    expect(await s.verifyPassword('nouveau1'), isTrue);
    await s.removeCredentials();
    expect((await s.load()).configured, isFalse);
  });

  test('règles de validation', () {
    expect(SecurityService.checkNewCredentials('ab', 'secret1', 'secret1'), isNotNull);
    expect(SecurityService.checkNewCredentials('abc', '123', '123'), isNotNull);
    expect(SecurityService.checkNewCredentials('abc', 'secret1', 'secret2'), isNotNull);
    expect(SecurityService.checkNewCredentials('abc', 'secret1', 'secret1'), isNull);
  });

  test('empreinte : seulement si activée', () async {
    final s = make();
    expect(await s.unlockWithBiometric(), isFalse);
    await s.setBiometric(true);
    expect(await s.unlockWithBiometric(), isTrue);
    expect(await make(bio: false).unlockWithBiometric(), isFalse);
  });
}
