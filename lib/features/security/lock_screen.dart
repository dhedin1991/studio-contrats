import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/app_logo.dart';
import 'security_providers.dart';
import 'security_service.dart';

/// Affiche le contenu et, par-dessus, l'écran de connexion tant que l'application est verrouillée.
/// Le contenu reste en mémoire : rien n'est perdu au verrouillage.
class SecurityGate extends ConsumerStatefulWidget {
  const SecurityGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SecurityGate> createState() => _SecurityGateState();
}

class _SecurityGateState extends ConsumerState<SecurityGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sur téléphone, on reverrouille dès que l'application quitte l'écran.
    if (state == AppLifecycleState.paused && defaultTargetPlatform == TargetPlatform.android) {
      ref.read(lockProvider.notifier).lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(lockProvider);
    return Stack(
      children: [
        Positioned.fill(
          child: ExcludeFocus(
            excluding: locked,
            child: IgnorePointer(ignoring: locked, child: widget.child),
          ),
        ),
        if (locked) const Positioned.fill(child: LockScreen()),
      ],
    );
  }
}

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _hide = true;
  bool _bioReady = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    final cfg = ref.read(securityConfigProvider);
    _user.text = cfg.username;
    if (cfg.biometric) _initBio();
  }

  Future<void> _initBio() async {
    final svc = ref.read(securityServiceProvider);
    final ok = await svc.biometric.isAvailable();
    if (!mounted) return;
    setState(() => _bioReady = ok);
    if (ok) _bio();
  }

  Future<void> _bio() async {
    final ok = await ref.read(securityServiceProvider).unlockWithBiometric();
    if (ok && mounted) ref.read(lockProvider.notifier).unlock();
  }

  Future<void> _login() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final svc = ref.read(securityServiceProvider);
    // Laisse l'interface se redessiner avant le calcul du hachage.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final r = await svc.verify(_user.text, _pass.text);
    if (!mounted) return;
    switch (r) {
      case LoginResult.ok:
        ref.read(lockProvider.notifier).unlock();
        return;
      case LoginResult.wrong:
        _error = 'Identifiant ou mot de passe incorrect.';
      case LoginResult.lockedOut:
        _startCountdown(svc);
    }
    setState(() => _busy = false);
  }

  void _startCountdown(SecurityService svc) {
    _tick?.cancel();
    void update() {
      final s = svc.lockedSeconds;
      if (!mounted) return;
      setState(() => _error = s > 0
          ? 'Trop de tentatives. Réessayez dans $s s.'
          : null);
      if (s <= 0) _tick?.cancel();
    }

    update();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => update());
  }

  @override
  void dispose() {
    _tick?.cancel();
    Future.delayed(const Duration(milliseconds: 500), () {
      _user.dispose();
      _pass.dispose();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: AppLogo(size: 56)),
                const SizedBox(height: 12),
                const Text('Studio Contrats',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text('Connexion requise',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 20),
                TextField(
                  key: const ValueKey('lock-user'),
                  controller: _user,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Identifiant', prefixIcon: Icon(Icons.person_outline, size: 18)),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('lock-pass'),
                  controller: _pass,
                  obscureText: _hide,
                  onSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    labelText: 'Mot de passe',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    suffixIcon: IconButton(
                      tooltip: _hide ? 'Afficher' : 'Masquer',
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 18),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12.5)),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  key: const ValueKey('lock-submit'),
                  onPressed: _busy ? null : _login,
                  child: Text(_busy ? 'Vérification…' : 'Déverrouiller'),
                ),
                if (_bioReady) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _bio,
                    icon: const Icon(Icons.fingerprint, size: 20),
                    label: const Text('Utiliser l’empreinte'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
