import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/db/app_database.dart';

/// Authentification biométrique (empreinte / Windows Hello), isolée pour pouvoir être testée.
abstract class BiometricAuth {
  Future<bool> isAvailable();
  Future<bool> authenticate(String reason);
}

class LocalBiometricAuth implements BiometricAuth {
  final _auth = LocalAuthentication();

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }
}

class SecurityConfig {
  const SecurityConfig({this.configured = false, this.username = '', this.biometric = false});

  final bool configured;
  final String username;
  final bool biometric;
}

enum LoginResult { ok, wrong, lockedOut }

/// Identifiant + mot de passe (jamais stockés en clair : PBKDF2-HMAC-SHA256 avec sel aléatoire)
/// et verrou biométrique facultatif.
class SecurityService {
  SecurityService(this._db,
      {BiometricAuth? biometric, this.iterations = 60000, DateTime Function()? now})
      : biometric = biometric ?? LocalBiometricAuth(),
        _now = now ?? DateTime.now;

  final AppDatabase _db;
  final BiometricAuth biometric;
  final int iterations;
  final DateTime Function() _now;

  static const maxAttempts = 5;
  static const lockout = Duration(seconds: 30);
  int _failures = 0;
  DateTime? _lockedUntil;

  Future<SecurityConfig> load() async {
    final hash = await _db.getSetting('sec_hash') ?? '';
    return SecurityConfig(
      configured: hash.isNotEmpty,
      username: await _db.getSetting('sec_user') ?? '',
      biometric: (await _db.getSetting('sec_bio')) == '1',
    );
  }

  /// Secondes restantes avant de pouvoir réessayer (0 si aucun blocage).
  int get lockedSeconds {
    final u = _lockedUntil;
    if (u == null) return 0;
    final s = u.difference(_now()).inSeconds + 1;
    return s > 0 ? s : 0;
  }

  /// Retourne un message d'erreur, ou null si le mot de passe est acceptable.
  static String? checkNewCredentials(String user, String password, String confirm) {
    if (user.trim().length < 3) return "L'identifiant doit contenir au moins 3 caractères.";
    if (password.length < 6) return 'Le mot de passe doit contenir au moins 6 caractères.';
    if (password != confirm) return 'Les deux mots de passe sont différents.';
    return null;
  }

  Future<void> setCredentials(String user, String password) async {
    final salt = _randomSalt();
    await _db.setSetting('sec_user', user.trim());
    await _db.setSetting('sec_salt', salt);
    await _db.setSetting('sec_iter', '$iterations');
    await _db.setSetting('sec_hash', hashPassword(password, salt, iterations));
    _failures = 0;
    _lockedUntil = null;
  }

  Future<LoginResult> verify(String user, String password) async {
    if (lockedSeconds > 0) return LoginResult.lockedOut;
    final ok = await _matches(user, password);
    if (ok) {
      _failures = 0;
      _lockedUntil = null;
      return LoginResult.ok;
    }
    if (++_failures >= maxAttempts) {
      _failures = 0;
      _lockedUntil = _now().add(lockout);
      return LoginResult.lockedOut;
    }
    return LoginResult.wrong;
  }

  Future<bool> _matches(String user, String password) async {
    final salt = await _db.getSetting('sec_salt') ?? '';
    final stored = await _db.getSetting('sec_hash') ?? '';
    final iter = int.tryParse(await _db.getSetting('sec_iter') ?? '') ?? iterations;
    final storedUser = await _db.getSetting('sec_user') ?? '';
    if (stored.isEmpty) return false;
    final h = hashPassword(password, salt, iter);
    final userOk = storedUser.toLowerCase() == user.trim().toLowerCase();
    return _constantEquals(h, stored) && userOk;
  }

  /// Vérifie uniquement le mot de passe (pour changer ou désactiver la protection).
  Future<bool> verifyPassword(String password) async {
    final user = await _db.getSetting('sec_user') ?? '';
    return _matches(user, password);
  }

  Future<void> removeCredentials() async {
    for (final k in ['sec_user', 'sec_salt', 'sec_iter', 'sec_hash', 'sec_bio']) {
      await _db.setSetting(k, '');
    }
  }

  Future<void> setBiometric(bool on) => _db.setSetting('sec_bio', on ? '1' : '0');

  Future<bool> unlockWithBiometric() async {
    if ((await _db.getSetting('sec_bio')) != '1') return false;
    return biometric.authenticate("Déverrouiller Studio Contrats");
  }

  static String hashPassword(String password, String salt, int iterations) {
    final key = utf8.encode(password);
    final hmac = Hmac(sha256, key);
    final s = utf8.encode(salt);
    // PBKDF2, un seul bloc de 32 octets.
    var u = hmac.convert([...s, 0, 0, 0, 1]).bytes;
    final out = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return base64Encode(out);
  }

  static String _randomSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static bool _constantEquals(String a, String b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return d == 0;
  }
}
