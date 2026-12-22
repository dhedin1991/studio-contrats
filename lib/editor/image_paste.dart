import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pasteboard/pasteboard.dart';

import '../core/providers.dart';
import '../engine/elements.dart';
import '../features/assets/asset_import.dart';
import 'doc_controller.dart';

/// Enregistre l'image dans la bibliothèque puis la place au centre de la page.
Future<bool> insertImageBytes(BuildContext context, WidgetRef ref, DocController doc, Uint8List bytes, String name) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final rec = await importImageBytes(ref.read(assetRepositoryProvider), kind: 'image', name: name, bytes: bytes);
    ref.read(assetsRevisionProvider.notifier).state++;
    doc.addImage(rec.id, rec.aspect, slot: Slot.center, width: 220, name: rec.name);
    return true;
  } on FormatException catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('Insertion impossible : $e')));
  }
  return false;
}

/// Colle l'image du presse-papiers (capture d'écran, image copiée…).
Future<void> pasteClipboardImage(BuildContext context, WidgetRef ref, DocController doc) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  Uint8List? bytes;
  try {
    bytes = await Pasteboard.image;
  } catch (_) {
    bytes = null;
  }
  if (bytes == null || bytes.isEmpty) {
    messenger?.showSnackBar(const SnackBar(content: Text('Aucune image dans le presse-papiers. Copiez d’abord une image.')));
    return;
  }
  if (!context.mounted) return;
  await insertImageBytes(context, ref, doc, bytes, 'Image collée');
}
