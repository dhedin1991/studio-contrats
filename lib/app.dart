import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/palettes.dart';
import 'features/security/lock_screen.dart';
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

class StudioApp extends ConsumerWidget {
  const StudioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final st = ref.read(settingsProvider.notifier);
    return MaterialApp(
      title: 'Studio Contrats',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(paletteById(settings.themeId), density: settings.density.visual),
      builder: (context, child) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.equal, control: true): st.zoomIn,
          const SingleActivator(LogicalKeyboardKey.add, control: true): st.zoomIn,
          const SingleActivator(LogicalKeyboardKey.numpadAdd, control: true): st.zoomIn,
          const SingleActivator(LogicalKeyboardKey.minus, control: true): st.zoomOut,
          const SingleActivator(LogicalKeyboardKey.numpadSubtract, control: true): st.zoomOut,
          const SingleActivator(LogicalKeyboardKey.digit0, control: true): st.resetZoom,
          const SingleActivator(LogicalKeyboardKey.numpad0, control: true): st.resetZoom,
        },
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
