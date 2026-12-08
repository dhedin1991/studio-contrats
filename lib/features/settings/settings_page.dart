import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/palettes.dart';
import '../../core/widgets/app_logo.dart';
import '../security/security_section.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final st = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    Widget h(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Paramètres', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        h('Thème (${kPalettes.length} au choix)'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in kPalettes)
              InkWell(
                key: ValueKey('theme-${p.id}'),
                onTap: () => st.setTheme(p.id),
                child: Container(
                  width: 112,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: p.panel,
                    border: Border.all(
                        color: p.id == s.themeId ? scheme.primary : scheme.outline,
                        width: p.id == s.themeId ? 2 : 1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        for (final c in [p.bg, p.primary, p.accent, p.text])
                          Container(
                              width: 18,
                              height: 18,
                              margin: const EdgeInsets.only(right: 3),
                              decoration: BoxDecoration(
                                  color: c,
                                  border: Border.all(color: p.border),
                                  borderRadius: BorderRadius.circular(2))),
                      ]),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(
                            child: Text(p.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: p.text))),
                        if (p.id == s.themeId) Icon(Icons.check, size: 14, color: p.primary),
                      ]),
                    ],
                  ),
                ),
              ),
          ],
        ),
        h('Logo'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final id in kLogoIds)
            InkWell(
              key: ValueKey('logo-$id'),
              onTap: () => st.setLogo(id),
              child: Container(
                width: 92,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  border: Border.all(
                      color: id == s.logo ? scheme.primary : scheme.outline,
                      width: id == s.logo ? 2 : 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(children: [
                  LogoMark(id: id, size: 40),
                  const SizedBox(height: 4),
                  Text('$id · ${kLogoNames[id]}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11)),
                ]),
              ),
            ),
        ]),
        h('Zoom de l’interface : ${(s.zoom * 100).round()} %'),
        Slider(
          value: kZoomSteps.indexOf(kZoomSteps.reduce(
                  (a, b) => (a - s.zoom).abs() <= (b - s.zoom).abs() ? a : b))
              .toDouble(),
          min: 0,
          max: (kZoomSteps.length - 1).toDouble(),
          divisions: kZoomSteps.length - 1,
          label: '${(s.zoom * 100).round()} %',
          onChanged: (v) => st.setZoom(kZoomSteps[v.round()]),
        ),
        Text('De 70 % à 300 %. Raccourcis : Ctrl + / Ctrl − / Ctrl 0.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
        h('Fenêtres'),
        SegmentedButton<WindowMode>(
          segments: [
            for (final m in WindowMode.values)
              ButtonSegment(value: m, label: Text(m.label), icon: Icon(m.icon, size: 15)),
          ],
          selected: {s.windowMode},
          onSelectionChanged: (v) => ref.read(workspaceProvider.notifier).setMode(v.first),
        ),
        const SizedBox(height: 6),
        Text(
            'Onglets : comme un navigateur. Cascade : fenêtres flottantes décalées. '
            'Colonnes : côte à côte (4 max). Mosaïque : grille (6 max).',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
        h('Densité de l’affichage'),
        SegmentedButton<Density>(
          segments: [for (final d in Density.values) ButtonSegment(value: d, label: Text(d.label))],
          selected: {s.density},
          onSelectionChanged: (v) => st.setDensity(v.first),
        ),
        const SizedBox(height: 6),
        Text('Compact : le plus d’informations. Normal : équilibré. Aéré : plus d’espace.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
        h('Panneaux'),
        SwitchListTile(
          dense: true,
          title: const Text('Navigateur (arbre à gauche)'),
          value: s.showNavigator,
          onChanged: st.setShowNavigator,
        ),
        SwitchListTile(
          dense: true,
          title: const Text('Panneau Historique (en bas)'),
          value: s.showHistory,
          onChanged: st.setShowHistory,
        ),
        h('Sécurité'),
        const SecuritySection(),
      ],
    );
  }
}
