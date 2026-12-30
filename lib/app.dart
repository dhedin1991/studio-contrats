import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/palettes.dart';
import 'features/security/lock_screen.dart';
import 'features/workspace/app_actions.dart';
import 'features/workspace/workspace_shell.dart';

/// Applique le zoom global : l'interface est dessinée dans une zone (taille / zoom)
/// puis agrandie, ce qui garde une mise en page cohérente de 70 % à 300 %.
class ZoomShell extends StatelessWidget {
  const ZoomShell({super.key, required this.zoom, required this.child});

  final double zoom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if ((zoom - 1.0).abs() < 0.001) return child;
    final mq = MediaQuery.of(context);
    final vw = mq.size.width / zoom;
    final vh = mq.size.height / zoom;
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: vw,
        maxWidth: vw,
        minHeight: vh,
        maxHeight: vh,
        child: Transform.scale(
          scale: zoom,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: vw,
            height: vh,
            child: MediaQuery(
              data: mq.copyWith(
                size: Size(vw, vh),
                padding: mq.padding / zoom,
                viewPadding: mq.viewPadding / zoom,
                viewInsets: mq.viewInsets / zoom,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

final _navKey = GlobalKey<NavigatorState>();

class StudioApp extends ConsumerWidget {
  const StudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Studio Contrats',
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      debugShowCheckedModeBanner: false,
      theme: buildTheme(paletteById(settings.lightThemeId), density: settings.density.visual),
      darkTheme: buildTheme(paletteById(settings.themeId), density: settings.density.visual),
      themeMode: switch (settings.appearance) {
        Appearance.sombre => ThemeMode.dark,
        Appearance.systeme => ThemeMode.system,
        Appearance.clair => ThemeMode.light,
      },
      navigatorKey: _navKey,
      builder: (context, child) => CallbackShortcuts(
        bindings: globalBindings(ref, _navKey),
        child: Focus(
          autofocus: true,
          child: ZoomShell(
            zoom: settings.zoom,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(settings.density.textScale)),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
      home: const SecurityGate(child: WorkspacePage()),
    );
  }
}
