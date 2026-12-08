import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'security_providers.dart';
import 'security_service.dart';

/// Bloc « Sécurité » des paramètres : identifiant, mot de passe, empreinte digitale.
class SecuritySection extends ConsumerStatefulWidget {
  const SecuritySection({super.key});

  @override
  ConsumerState<SecuritySection> createState() => _SecuritySectionState();
}

class _SecuritySectionState extends ConsumerState<SecuritySection> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  String? _info;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    ref.read(securityServiceProvider).biometric.isAvailable().then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 500), () {
      _user.dispose();
      _pass.dispose();
      _confirm.dispose();
    });
    super.dispose();
  }

  Future<void> _activate() async {
    final err = SecurityService.checkNewCredentials(_user.text, _pass.text, _confirm.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    await ref.read(securityServiceProvider).setCredentials(_user.text, _pass.text);
    await ref.read(securityConfigProvider.notifier).refresh();
    _pass.clear();
    _confirm.clear();
    if (mounted) {
      setState(() {
        _error = null;
        _info = 'Protection activée. Elle sera demandée à la prochaine ouverture ou au verrouillage.';
      });
    }
  }

  /// Boîte de dialogue demandant un ou plusieurs mots de passe. Retourne les valeurs saisies.
  Future<List<String>?> _ask(String title, List<String> labels) async {
    final ctrls = [for (final _ in labels) TextEditingController()];
    final res = await showDialog<List<String>>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                  controller: ctrls[i],
                  obscureText: true,
                  autofocus: i == 0,
                  decoration: InputDecoration(labelText: labels[i])),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.of(d).pop([for (final c in ctrls) c.text]),
              child: const Text('Valider')),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 500), () {
      for (final c in ctrls) {
        c.dispose();
      }
    });
    return res;
  }

  Future<void> _change() async {
    final svc = ref.read(securityServiceProvider);
    final v = await _ask('Changer le mot de passe',
        ['Mot de passe actuel', 'Nouveau mot de passe', 'Confirmer le nouveau']);
    if (v == null) return;
    final cfg = ref.read(securityConfigProvider);
    if (!await svc.verifyPassword(v[0])) {
      setState(() => _error = 'Mot de passe actuel incorrect.');
      return;
    }
    final err = SecurityService.checkNewCredentials(cfg.username, v[1], v[2]);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    await svc.setCredentials(cfg.username, v[1]);
    setState(() {
      _error = null;
      _info = 'Mot de passe modifié.';
    });
  }

  Future<void> _disable() async {
    final svc = ref.read(securityServiceProvider);
    final v = await _ask('Désactiver la protection', ['Mot de passe']);
    if (v == null) return;
    if (!await svc.verifyPassword(v[0])) {
      setState(() => _error = 'Mot de passe incorrect.');
      return;
    }
    await svc.removeCredentials();
    await ref.read(securityConfigProvider.notifier).refresh();
    ref.read(lockProvider.notifier).unlock();
    setState(() {
      _error = null;
      _info = 'Protection désactivée.';
    });
  }

  Future<void> _toggleBio(bool on) async {
    final svc = ref.read(securityServiceProvider);
    if (on) {
      final ok = await svc.biometric.authenticate('Activer le verrou par empreinte');
      if (!ok) {
        setState(() => _error = 'Empreinte non reconnue : verrou non activé.');
        return;
      }
    }
    await svc.setBiometric(on);
    await ref.read(securityConfigProvider.notifier).refresh();
    setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cfg = ref.watch(securityConfigProvider);
    final msg = <Widget>[
      if (_error != null) Text(_error!, style: TextStyle(color: scheme.error, fontSize: 12.5)),
      if (_info != null) Text(_info!, style: TextStyle(color: scheme.primary, fontSize: 12.5)),
    ];
    if (!cfg.configured) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Choisissez votre identifiant et votre mot de passe pour protéger le logiciel.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 8),
        SizedBox(
          width: 320,
          child: Column(children: [
            TextField(
                key: const ValueKey('sec-user'),
                controller: _user,
                decoration: const InputDecoration(labelText: 'Identifiant')),
            const SizedBox(height: 8),
            TextField(
                key: const ValueKey('sec-pass'),
                controller: _pass,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe')),
            const SizedBox(height: 8),
            TextField(
                key: const ValueKey('sec-confirm'),
                controller: _confirm,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirmer le mot de passe')),
          ]),
        ),
        const SizedBox(height: 8),
        ...msg,
        const SizedBox(height: 8),
        FilledButton.icon(
            key: const ValueKey('sec-activate'),
            onPressed: _activate,
            icon: const Icon(Icons.shield_outlined, size: 16),
            label: const Text('Activer la protection')),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.verified_user_outlined, size: 18, color: scheme.primary),
        const SizedBox(width: 8),
        Text('Protégé · identifiant : ${cfg.username}'),
      ]),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Verrou par empreinte digitale'),
        subtitle: Text(_bioAvailable
            ? 'Empreinte ou Windows Hello, en plus du mot de passe.'
            : 'Aucune empreinte disponible sur cet appareil.'),
        value: cfg.biometric,
        onChanged: _bioAvailable || cfg.biometric ? _toggleBio : null,
      ),
      ...msg,
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton(onPressed: _change, child: const Text('Changer le mot de passe')),
        OutlinedButton(
            onPressed: () => ref.read(lockProvider.notifier).lock(),
            child: const Text('Verrouiller maintenant')),
        OutlinedButton(onPressed: _disable, child: const Text('Désactiver la protection')),
      ]),
    ]);
  }
}
