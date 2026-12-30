import 'dart:typed_data';
import '../sync/backup_service.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show VisualDensity;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/assets/asset_repository.dart';
import '../features/documents/document_repository.dart';
import '../features/notes/notes_repository.dart';
import '../features/contacts/contact_repository.dart';
import '../features/templates/template_repository.dart';
import '../features/workspace/workspace_models.dart';
import 'db/app_database.dart';
import 'theme/palettes.dart';

/// Remplacé dans main() par la base ouverte.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider doit être surchargé');
});

final documentRepositoryProvider = Provider<DocumentRepository>(
    (ref) => DocumentRepository(ref.watch(databaseProvider).db));

final assetRepositoryProvider =
    Provider<AssetRepository>((ref) => AssetRepository(ref.watch(databaseProvider).db));

final templateRepositoryProvider =
    Provider<TemplateRepository>((ref) => TemplateRepository(ref.watch(databaseProvider).db));

final contactRepositoryProvider =
    Provider<ContactRepository>((ref) => ContactRepository(ref.watch(databaseProvider).db));

final contactsRevisionProvider = StateProvider<int>((ref) => 0);

final backupServiceProvider = Provider<BackupService>((ref) => BackupService(ref.watch(databaseProvider)));

final templatesRevisionProvider = StateProvider<int>((ref) => 0);

final userTemplatesProvider = FutureProvider.autoDispose<List<UserTemplate>>((ref) {
  ref.watch(templatesRevisionProvider);
  return ref.watch(templateRepositoryProvider).list();
});

final assetsRevisionProvider = StateProvider<int>((ref) => 0);

final assetsProvider =
    FutureProvider.autoDispose.family<List<AssetRecord>, String?>((ref, kind) {
  ref.watch(assetsRevisionProvider);
  return ref.watch(assetRepositoryProvider).list(kind: kind);
});

final headerPresetsProvider = FutureProvider.autoDispose<List<HeaderPreset>>((ref) {
  ref.watch(assetsRevisionProvider);
  return ref.watch(assetRepositoryProvider).headerPresets();
});

/// Image décodée prête à être dessinée (null si l'élément n'existe plus).
final assetImageProvider = FutureProvider.family<ui.Image?, String>((ref, id) async {
  final Uint8List? bytes = await ref.watch(assetRepositoryProvider).loadBytes(id);
  if (bytes == null) return null;
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
});

final notesRepositoryProvider =
    Provider<NotesRepository>((ref) => NotesRepository(ref.watch(databaseProvider).db));

/// Incrémenté après chaque modification pour rafraîchir les listes.
final documentsRevisionProvider = StateProvider<int>((ref) => 0);

final notesRevisionProvider = StateProvider<int>((ref) => 0);

typedef DocFilter = ({
  String query,
  bool favorites,
  String categories,
  String status,
  bool trash,
});

DocFilter docFilter({
  String query = '',
  bool favorites = false,
  String categories = '',
  String status = '',
  bool trash = false,
}) =>
    (query: query, favorites: favorites, categories: categories, status: status, trash: trash);

final documentsProvider =
    FutureProvider.autoDispose.family<List<DocumentRecord>, DocFilter>((ref, f) {
  ref.watch(documentsRevisionProvider);
  return ref.watch(documentRepositoryProvider).list(
        query: f.query,
        favoritesOnly: f.favorites,
        categories: f.categories.isEmpty ? const [] : f.categories.split(','),
        status: f.status.isEmpty ? null : f.status,
        trash: f.trash,
      );
});

final trashCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(documentsRevisionProvider);
  return ref.watch(documentRepositoryProvider).trashCount();
});

final statsProvider = FutureProvider.autoDispose<DocStats>((ref) {
  ref.watch(documentsRevisionProvider);
  return ref.watch(documentRepositoryProvider).stats();
});

final activityProvider = FutureProvider.autoDispose<List<ActivityEntry>>((ref) {
  ref.watch(documentsRevisionProvider);
  return ref.watch(documentRepositoryProvider).recentActivity(limit: 60);
});

final notesListProvider = FutureProvider.autoDispose<List<Note>>((ref) {
  ref.watch(notesRevisionProvider);
  return ref.watch(notesRepositoryProvider).list();
});

// ------------------------------------------------------------------ réglages

/// Paliers du zoom global de l'interface : de 70 % à 300 %.
const kZoomSteps = <double>[0.7, 0.75, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0];

/// Présentation des formulaires : cartes (étiquettes au-dessus), fiche (étiquette à gauche) ou compact.
enum FormStyle { cartes, fiche, compact }

FormStyle parseFormStyle(String? s) =>
    FormStyle.values.firstWhere((m) => m.name == s, orElse: () => FormStyle.cartes);

/// Présentation des listes : liste ou colonnes (grille).
enum ViewMode { list, grid }

ViewMode parseViewMode(String? s) =>
    ViewMode.values.firstWhere((m) => m.name == s, orElse: () => ViewMode.list);

/// Densité de l'affichage : compact, normal ou aéré.
enum Density { compact, normal, airy }

extension DensityInfo on Density {
  String get label => switch (this) {
        Density.compact => 'Compact',
        Density.normal => 'Normal',
        Density.airy => 'Aéré',
      };

  /// Échelle du texte appliquée à toute l'interface.
  double get textScale => switch (this) {
        Density.compact => 0.92,
        Density.normal => 1.0,
        Density.airy => 1.1,
      };

  VisualDensity get visual => switch (this) {
        Density.compact => VisualDensity.compact,
        Density.normal => const VisualDensity(horizontal: -1, vertical: -1),
        Density.airy => VisualDensity.standard,
      };
}

Density parseDensity(String? s) =>
    Density.values.firstWhere((d) => d.name == s, orElse: () => Density.compact);

/// Apparence générale : sombre par défaut (confort), ou suit le système, ou clair.
enum Appearance { sombre, systeme, clair }

Appearance parseAppearance(String? s) => Appearance.values.firstWhere((a) => a.name == s, orElse: () => Appearance.sombre);

/// Papier de rédaction : automatique (suit l'apparence), toujours sombre, ou toujours blanc.
/// Affichage seulement : les exports gardent toujours les couleurs réelles du document.
enum PaperMode { auto, sombre, blanc }

PaperMode parsePaperMode(String? s) => PaperMode.values.firstWhere((a) => a.name == s, orElse: () => PaperMode.auto);

const kDefaultLightThemeId = 'classique';

class AppSettings {
  const AppSettings({
    this.themeId = kDefaultThemeId,
    this.lightThemeId = kDefaultLightThemeId,
    this.appearance = Appearance.sombre,
    this.paper = PaperMode.auto,
    this.zoom = 1.0,
    this.windowMode = WindowMode.tabs,
    this.showHistory = true,
    this.showNavigator = true,
    this.density = Density.compact,
    this.logo = 'D',
    this.viewMode = ViewMode.list,
    this.formStyle = FormStyle.cartes,
  });

  /// Thème sombre choisi.
  final String themeId;

  /// Thème clair choisi (utilisé seulement si l'apparence est « clair » ou « système » en mode clair).
  final String lightThemeId;
  final Appearance appearance;
  final PaperMode paper;
  final double zoom;
  final WindowMode windowMode;
  final bool showHistory;
  final bool showNavigator;
  final Density density;
  final String logo;
  final ViewMode viewMode;
  final FormStyle formStyle;

  AppSettings copyWith({
    String? themeId,
    String? lightThemeId,
    Appearance? appearance,
    PaperMode? paper,
    double? zoom,
    WindowMode? windowMode,
    bool? showHistory,
    bool? showNavigator,
    Density? density,
    String? logo,
    ViewMode? viewMode,
    FormStyle? formStyle,
  }) =>
      AppSettings(
        themeId: themeId ?? this.themeId,
        lightThemeId: lightThemeId ?? this.lightThemeId,
        appearance: appearance ?? this.appearance,
        paper: paper ?? this.paper,
        zoom: zoom ?? this.zoom,
        windowMode: windowMode ?? this.windowMode,
        showHistory: showHistory ?? this.showHistory,
        showNavigator: showNavigator ?? this.showNavigator,
        density: density ?? this.density,
        logo: logo ?? this.logo,
        viewMode: viewMode ?? this.viewMode,
        formStyle: formStyle ?? this.formStyle,
      );

  static Future<AppSettings> load(AppDatabase db) async {
    // Anciennes versions : un seul thème, clair ou sombre. Un thème clair déjà choisi reste le thème clair.
    final stored = paletteById(await db.getSetting('theme'));
    final lightStored = await db.getSetting('lightTheme');
    final lightPal = paletteById(lightStored);
    final lightId = stored.dark ? (lightPal.dark ? kDefaultLightThemeId : lightPal.id) : stored.id;
    final darkId = stored.dark ? stored.id : kDefaultThemeId;
    final appearance = (await db.getSetting('appearance')) == null
        ? (stored.dark ? Appearance.sombre : Appearance.clair)
        : parseAppearance(await db.getSetting('appearance'));
    final zoom = double.tryParse(await db.getSetting('zoom') ?? '') ?? 1.0;
    return AppSettings(
      themeId: darkId,
      lightThemeId: lightId,
      appearance: appearance,
      paper: parsePaperMode(await db.getSetting('paper')),
      zoom: zoom.clamp(kZoomSteps.first, kZoomSteps.last).toDouble(),
      windowMode: parseWindowMode(await db.getSetting('windowMode')),
      showHistory: (await db.getSetting('showHistory')) != '0',
      showNavigator: (await db.getSetting('showNavigator')) != '0',
      density: parseDensity(await db.getSetting('density')),
      viewMode: parseViewMode(await db.getSetting('viewMode')),
      formStyle: parseFormStyle(await db.getSetting('formStyle')),
      logo: const ['A', 'B', 'C', 'D', 'E', 'F'].contains(await db.getSetting('logo'))
          ? (await db.getSetting('logo'))!
          : 'D',
    );
  }
}

/// Remplacé dans main() par les réglages enregistrés.
final initialSettingsProvider = Provider<AppSettings>((ref) => const AppSettings());

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> _save(String key, String value) async {
    try {
      await ref.read(databaseProvider).setSetting(key, value);
    } catch (_) {
      // Les réglages restent appliqués pour la session même si l'écriture échoue.
    }
  }

  /// Choisit un thème : un thème sombre remplace le thème sombre, un thème clair le thème clair.
  void setTheme(String id) {
    final p = paletteById(id);
    if (p.dark) {
      state = state.copyWith(themeId: p.id);
      _save('theme', p.id);
    } else {
      state = state.copyWith(lightThemeId: p.id);
      _save('lightTheme', p.id);
    }
  }

  void setAppearance(Appearance a) {
    state = state.copyWith(appearance: a);
    _save('appearance', a.name);
  }

  void setPaper(PaperMode m) {
    state = state.copyWith(paper: m);
    _save('paper', m.name);
  }

  void setZoom(double z) {
    final v = z.clamp(kZoomSteps.first, kZoomSteps.last).toDouble();
    state = state.copyWith(zoom: v);
    _save('zoom', v.toString());
  }

  void zoomIn() {
    for (final s in kZoomSteps) {
      if (s > state.zoom + 0.001) return setZoom(s);
    }
  }

  void zoomOut() {
    for (final s in kZoomSteps.reversed) {
      if (s < state.zoom - 0.001) return setZoom(s);
    }
  }

  void resetZoom() => setZoom(1.0);

  void setWindowMode(WindowMode m) {
    state = state.copyWith(windowMode: m);
    _save('windowMode', m.name);
  }

  void setShowHistory(bool v) {
    state = state.copyWith(showHistory: v);
    _save('showHistory', v ? '1' : '0');
  }

  void setViewMode(ViewMode m) {
    state = state.copyWith(viewMode: m);
    _save('viewMode', m.name);
  }

  void setFormStyle(FormStyle f) {
    state = state.copyWith(formStyle: f);
    _save('formStyle', f.name);
  }

  void setLogo(String id) {
    state = state.copyWith(logo: id);
    _save('logo', id);
  }

  void setDensity(Density d) {
    state = state.copyWith(density: d);
    _save('density', d.name);
  }

  void setShowNavigator(bool v) {
    state = state.copyWith(showNavigator: v);
    _save('showNavigator', v ? '1' : '0');
  }
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
