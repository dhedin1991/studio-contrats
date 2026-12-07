import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Paramètres',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        const Text('Thème', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, label: Text('Clair')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Sombre')),
            ButtonSegment(value: ThemeMode.system, label: Text('Système')),
          ],
          selected: {mode},
          onSelectionChanged: (s) =>
              ref.read(themeModeProvider.notifier).set(s.first),
        ),
        const SizedBox(height: 26),
        const Text('Espace de travail', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text(
          "• Chaque document s'ouvre dans un onglet.\n"
          "• Menu ⋮ d'un onglet : nouvelle colonne ou fenêtre flottante.\n"
          '• Glisser un onglet sur une autre colonne pour le déplacer.',
        ),
      ],
    );
  }
}
