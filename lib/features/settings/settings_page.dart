import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/shortcuts.dart';
import '../../core/theme/palettes.dart';
import '../../core/widgets/app_logo.dart';
import '../security/security_section.dart';
import '../workspace/workspace_controller.dart';
import '../workspace/workspace_models.dart';

/// Paramètres : toujours sur deux colonnes.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final st = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12);

    Widget h(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)));

    Widget chips<T>(List<T> values, T selected, String Function(T) label, void Function(T) pick) =>
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final v in values)
            ChoiceChip(
              label: Text(label(v), style: const TextStyle(fontSize: 12)),
              selected: v == selected,
              onSelected: (_) => pick(v),
            ),
        ]);

    Widget themeGrid(List<AppPalette> ps, String selectedId) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in ps)
            InkWell(
              key: ValueKey('theme-${p.id}'),
              onTap: () => st.setTheme(p.id),
              child: Container(
                width: 98,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: p.panel,
                  border: Border.all(
                      color: selectedId == p.id ? scheme.primary : scheme.outline,
                      width: selectedId == p.id ? 2 : 1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      for (final c in [p.bg, p.primary, p.accent, p.text])
                        Container(
                            width: 15,
                            height: 15,
                            margin: const EdgeInsets.only(right: 2),
                            decoration: BoxDecoration(
                                color: c,
                                border: Border.all(color: p.border),
                                borderRadius: BorderRadius.circular(2))),
                    ]),
                    const SizedBox(height: 4),
                    Row(children: [
                      Expanded(
                          child: Text(p.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: p.text))),
                      if (selectedId == p.id) Icon(Icons.check, size: 13, color: p.primary),
                    ]),
                  ],
                ),
              ),
            ),
        ],
      );

    final left = <Widget>[
      h('Apparence'),
      chips<Appearance>(Appearance.values, s.appearance,
          (a) => switch (a) { Appearance.sombre => 'Toujours sombre', Appearance.systeme => 'Suivre le système', Appearance.clair => 'Toujours clair' }, st.setAppearance),
      const SizedBox(height: 4),
      Text('Sombre par défaut pour ménager les yeux. « Suivre le système » passe en clair ou en sombre comme votre appareil.', style: muted),
      h('Papier de rédaction'),
      chips<PaperMode>(PaperMode.values, s.paper,
          (m) => switch (m) { PaperMode.auto => 'Automatique', PaperMode.sombre => 'Sombre', PaperMode.blanc => 'Blanc' }, st.setPaper),
      const SizedBox(height: 4),
      Text('Le papier sombre ne change que l’affichage de la rédaction et de l’aperçu. Le PDF, le Word et l’impression gardent exactement les couleurs du document, sur papier blanc.', style: muted),
      h('Thème sombre (${kPalettes.where((p) => p.dark).length} au choix)'),
      themeGrid(kPalettes.where((p) => p.dark).toList(), s.themeId),
      h('Thème clair (${kPalettes.where((p) => !p.dark).length} au choix)'),
      themeGrid(kPalettes.where((p) => !p.dark).toList(), s.lightThemeId),
      h('Logo'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final id in kLogoIds)
          InkWell(
            key: ValueKey('logo-$id'),
            onTap: () => st.setLogo(id),
            child: Container(
              width: 76,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                border: Border.all(
                    color: id == s.logo ? scheme.primary : scheme.outline,
                    width: id == s.logo ? 2 : 1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(children: [
                LogoMark(id: id, size: 34),
                const SizedBox(height: 3),
                Text('$id · ${kLogoNames[id]}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5)),
              ]),
            ),
          ),
      ]),
      h('Sécurité'),
      const SecuritySection(),
    ];

    final right = <Widget>[
      h('Zoom de l’interface : ${(s.zoom * 100).round()} %'),
      Slider(
        value: kZoomSteps
            .indexOf(kZoomSteps.reduce((a, b) => (a - s.zoom).abs() <= (b - s.zoom).abs() ? a : b))
            .toDouble(),
        min: 0,
        max: (kZoomSteps.length - 1).toDouble(),
        divisions: kZoomSteps.length - 1,
        label: '${(s.zoom * 100).round()} %',
        onChanged: (v) => st.setZoom(kZoomSteps[v.round()]),
      ),
      Text('De 70 % à 300 %. Ctrl + / Ctrl − / Ctrl 0.', style: muted),
      h('Densité de l’affichage'),
      chips<Density>(Density.values, s.density, (d) => d.label, st.setDensity),
      const SizedBox(height: 4),
      Text('Compact : le plus d’informations. Normal : équilibré. Aéré : plus d’espace.',
          style: muted),
      h('Fenêtres'),
      chips<WindowMode>(WindowMode.values, s.windowMode, (m) => m.label,
          (m) => ref.read(workspaceProvider.notifier).setMode(m)),
      const SizedBox(height: 4),
      Text('Onglets : comme un navigateur. Cascade : fenêtres flottantes. '
          'Colonnes : côte à côte (4 max). Mosaïque : grille (6 max).',
          style: muted),
      h('Style des formulaires (création de documents)'),
      chips<FormStyle>(FormStyle.values, s.formStyle,
          (f) => switch (f) { FormStyle.cartes => 'Cartes', FormStyle.fiche => 'Fiche', FormStyle.compact => 'Compact' }, st.setFormStyle),
      Text('Cartes : étiquette au-dessus de chaque case. Fiche : étiquette à gauche, comme un formulaire papier. Compact : petites cases pour aller vite.', style: muted),
      h('Présentation des listes'),
      chips<ViewMode>(ViewMode.values, s.viewMode,
          (m) => m == ViewMode.list ? 'Liste' : 'Colonnes', st.setViewMode),
      const SizedBox(height: 4),
      Text('S’applique aux documents, à la corbeille et aux bibliothèques. '
          'Vous pouvez aussi basculer avec Ctrl + Maj + V.',
          style: muted),
      h('Panneaux'),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Navigateur (arbre à gauche)'),
        value: s.showNavigator,
        onChanged: st.setShowNavigator,
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Panneau Historique (en bas)'),
        value: s.showHistory,
        onChanged: st.setShowHistory,
      ),
      h('Raccourcis clavier'),
      for (final sc in [...kGlobalShortcuts.where((e) => !e.id.endsWith('2')), ...kEditorShortcuts])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(sc.label, style: const TextStyle(fontSize: 12))),
            Text(sc.keys,
                style: TextStyle(
                    fontSize: 11.5, fontWeight: FontWeight.w600, color: scheme.primary)),
          ]),
        ),
    ];

    Widget column(List<Widget> items) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: items,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text('Paramètres', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: column(left)),
              VerticalDivider(width: 1, color: scheme.outlineVariant),
              Expanded(child: column(right)),
            ],
          ),
        ),
      ],
    );
  }
}
