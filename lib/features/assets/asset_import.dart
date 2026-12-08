import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'asset_repository.dart';

const kMaxImageBytes = 20 * 1024 * 1024;

/// Décode l'image (pour connaître sa taille) puis l'enregistre dans la bibliothèque.
/// Lève une [FormatException] si le fichier n'est pas une image lisible.
Future<AssetRecord> importImageBytes(
  AssetRepository repo, {
  required String kind,
  required String name,
  required Uint8List bytes,
}) async {
  if (bytes.isEmpty) throw const FormatException('Fichier vide.');
  if (bytes.length > kMaxImageBytes) {
    throw const FormatException('Image trop lourde (20 Mo maximum).');
  }
  final ui.Codec codec;
  try {
    codec = await ui.instantiateImageCodec(bytes);
  } catch (_) {
    throw const FormatException('Format d’image non reconnu.');
  }
  final frame = await codec.getNextFrame();
  final w = frame.image.width, h = frame.image.height;
  frame.image.dispose();
  codec.dispose();
  return repo.add(kind: kind, name: name, bytes: bytes, width: w, height: h);
}

String _baseName(String file) {
  final n = file.split(RegExp(r'[\\/]')).last;
  final i = n.lastIndexOf('.');
  return i > 0 ? n.substring(0, i) : n;
}

/// Ouvre le sélecteur de fichiers (galerie sur téléphone, dossiers sur ordinateur)
/// et importe les images choisies. Retourne celles qui ont été ajoutées.
Future<List<AssetRecord>> importImages(BuildContext context, WidgetRef ref,
    {required String kind}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final repo = ref.read(assetRepositoryProvider);
  final added = <AssetRecord>[];
  final errors = <String>[];
  try {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
      allowMultiple: true,
      withData: true,
    );
    if (res == null) return added;
    for (final f in res.files) {
      try {
        Uint8List? bytes = f.bytes;
        if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
        if (bytes == null) throw const FormatException('Lecture impossible.');
        added.add(await importImageBytes(repo, kind: kind, name: _baseName(f.name), bytes: bytes));
      } on FormatException catch (e) {
        errors.add('${f.name} : ${e.message}');
      }
    }
  } catch (e) {
    errors.add('Import impossible : $e');
  }
  ref.read(assetsRevisionProvider.notifier).state++;
  if (errors.isNotEmpty) {
    messenger?.showSnackBar(SnackBar(content: Text(errors.join('\n'))));
  }
  return added;
}

/// Octets d'une image de la bibliothèque (mis en cache).
final assetBytesProvider = FutureProvider.family<Uint8List?, String>(
    (ref, id) => ref.watch(assetRepositoryProvider).loadBytes(id));

/// Miniature d'une image de la bibliothèque.
class AssetThumb extends ConsumerWidget {
  const AssetThumb({super.key, required this.id, this.fit = BoxFit.contain, this.cacheWidth = 260});

  final String id;
  final BoxFit fit;
  final int cacheWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(assetBytesProvider(id)).valueOrNull;
    if (bytes == null) return const SizedBox.shrink();
    return Image.memory(bytes, fit: fit, cacheWidth: cacheWidth, gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined));
  }
}
