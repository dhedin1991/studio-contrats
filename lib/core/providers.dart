import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/documents/document_repository.dart';
import 'db/app_database.dart';

/// Remplacé dans main() par la base ouverte.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider doit être surchargé');
});

final documentRepositoryProvider = Provider<DocumentRepository>(
    (ref) => DocumentRepository(ref.watch(databaseProvider).db));

/// Incrémenté après chaque modification pour rafraîchir les listes.
final documentsRevisionProvider = StateProvider<int>((ref) => 0);

typedef DocFilter = ({String query, bool favorites, String categories});

final documentsProvider =
    FutureProvider.autoDispose.family<List<DocumentRecord>, DocFilter>((ref, f) {
  ref.watch(documentsRevisionProvider);
  return ref.watch(documentRepositoryProvider).list(
        query: f.query,
        favoritesOnly: f.favorites,
        categories: f.categories.isEmpty ? const [] : f.categories.split(','),
      );
});

final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.dark);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(initialThemeModeProvider);

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(databaseProvider).setSetting('theme', mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

ThemeMode parseThemeMode(String? s) => ThemeMode.values
    .firstWhere((m) => m.name == s, orElse: () => ThemeMode.dark);
