import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/form_kit.dart';
import '../../export/export_service.dart' show saveExportFile;
import '../../sync/snapshot.dart';

/// Sauvegarde, restauration et synchronisation. Tout fonctionne hors connexion.
class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  bool _busy = false;
  String? _message;
  bool _error = false;
  String _lastSync = '';
  String _lastReport = '';
  String _folder = '';
  int _autoCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final svc = ref.read(backupServiceProvider);
    final db = ref.read(databaseProvider);
    final last = await svc.lastSync();
    final autos = await svc.listAutoBackups();
    if (!mounted) return;
    setState(() {
      _lastSync = last == 0 ? 'Jamais' : _fmt(DateTime.fromMillisecondsSinceEpoch(last));
      _lastReport = '';
      _autoCount = autos.length;
    });
    final rep = await db.getSetting('sync_report');
    final fol = await db.getSetting('sync_folder');
    if (!mounted) return;
    setState(() {
      _lastReport = rep ?? '';
      _folder = fol ?? '';
    });
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} à ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  void _refreshApp() {
    ref.read(documentsRevisionProvider.notifier).state++;
    ref.read(notesRevisionProvider.notifier).state++;
    ref.read(assetsRevisionProvider.notifier).state++;
    ref.read(templatesRevisionProvider.notifier).state++;
    ref.invalidate(assetImageProvider);
  }

  Future<void> _run(Future<String> Function() job) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final m = await job();
      if (!mounted) return;
      setState(() {
        _message = m;
        _error = false;
      });
    } on BackupFormatException catch (e) {
      if (mounted) setState(() {
        _message = e.message;
        _error = true;
      });
    } catch (e) {
      if (mounted) setState(() {
        _message = 'Opération impossible : $e';
        _error = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
      _refreshApp();
      await _load();
    }
  }

  String _name(String prefix) {
    final n = DateTime.now();
    String t(int v) => v.toString().padLeft(2, '0');
    return '$prefix-${n.year}${t(n.month)}${t(n.day)}-${t(n.hour)}${t(n.minute)}.$kBackupExtension';
  }

  Future<Uint8List?> _pickFile() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    if (r == null || r.files.isEmpty) return null;
    final f = r.files.first;
    if (f.bytes != null) return f.bytes;
    if (f.path != null) return File(f.path!).readAsBytes();
    return null;
  }

  Future<void> _backup() => _run(() async {
        final bytes = await ref.read(backupServiceProvider).createBackup();
        final path = await saveExportFile(bytes, _name('StudioContrats'));
        return path == null ? 'Sauvegarde annulée.' : 'Sauvegarde enregistrée : $path';
      });

  Future<void> _restore() async {
    final data = await _pickFile();
    if (data == null) return;
    final svc = ref.read(backupServiceProvider);
    final Snapshot s;
    try {
      s = svc.inspect(data);
    } on BackupFormatException catch (e) {
      setState(() {
        _message = e.message;
        _error = true;
      });
      return;
    }
    if (!mounted) return;
    final mode = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Restaurer cette sauvegarde'),
        content: Text(
            'Contenu : ${s.documentCount} document${s.documentCount > 1 ? 's' : ''}, ${s.assetCount} image${s.assetCount > 1 ? 's' : ''}, cachets et signatures.\n\n'
            '• Fusionner (recommandé) : ajoute ce qui manque et garde la version la plus récente de chaque document. Rien n\'est perdu.\n\n'
            '• Tout remplacer : votre contenu actuel est remplacé par celui de la sauvegarde. Une copie de sécurité de l\'état actuel est faite avant.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annuler')),
          OutlinedButton(onPressed: () => Navigator.pop(d, 'replace'), child: const Text('Tout remplacer')),
          FilledButton(onPressed: () => Navigator.pop(d, 'merge'), child: const Text('Fusionner')),
        ],
      ),
    );
    if (mode == null) return;
    if (mode == 'replace') {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Tout remplacer ?'),
          content: const Text('Vos documents actuels seront remplacés par ceux de la sauvegarde. Une copie de sécurité est faite avant.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remplacer')),
          ],
        ),
      );
      if (ok != true) return;
      await _run(() async {
        await svc.restoreReplace(data);
        return 'Sauvegarde restaurée : ${s.documentCount} document${s.documentCount > 1 ? 's' : ''}.';
      });
    } else {
      await _run(() async => 'Fusion terminée : ${(await svc.restoreMerge(data)).summary}.');
    }
  }

  Future<void> _sendSync() => _run(() async {
        final bytes = await ref.read(backupServiceProvider).createBackup();
        final path = await saveExportFile(bytes, _name('Synchro'));
        return path == null ? 'Envoi annulé.' : 'Fichier de synchronisation enregistré : $path';
      });

  Future<void> _receiveSync() async {
    final data = await _pickFile();
    if (data == null) return;
    await _run(() async => 'Synchronisation terminée : ${(await ref.read(backupServiceProvider).syncFromFile(data)).summary}.');
  }

  Future<void> _syncFolder({String? known}) async {
    final path = known ?? await FilePicker.platform.getDirectoryPath(dialogTitle: 'Dossier de synchronisation');
    if (path == null) return;
    await _run(() async {
      final r = await ref.read(backupServiceProvider).syncWithFolder(Directory(path));
      final extra = r.notes.isEmpty ? '' : '\n${r.notes.join('\n')}';
      return 'Synchronisation avec « $path » terminée : ${r.summary}.$extra';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget card(String title, IconData icon, List<Widget> children) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              ]),
              const SizedBox(height: 8),
              ...children,
            ]),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_message != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (_error ? scheme.errorContainer : scheme.primaryContainer),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(_message!, key: const ValueKey('backup-message')),
          ),
        TwoColumns(breakpoint: 760, children: [
        card('État', Icons.info_outline, [
          Text('Dernière synchronisation : $_lastSync'),
          if (_lastReport.isNotEmpty) Text('Résultat : $_lastReport'),
          if (_folder.isNotEmpty) Text('Dossier de synchronisation : $_folder'),
          Text('Sauvegardes automatiques gardées sur cet appareil : $_autoCount'),
          const SizedBox(height: 4),
          const Text('Aucun service cloud n\'est activé : rien n\'est envoyé sur Internet.',
              style: TextStyle(fontWeight: FontWeight.w600)),
        ]),
        card('Sauvegarde', Icons.save_alt, [
          const Text('Un seul fichier .studiobackup contient tous vos documents, versions, images, cachets, signatures, en-têtes et modèles. '
              'Vos identifiants et votre empreinte ne sont jamais inclus. Une sauvegarde automatique est aussi faite chaque jour sur cet appareil.'),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
                key: const ValueKey('btn-backup'),
                onPressed: _busy ? null : _backup,
                icon: const Icon(Icons.download),
                label: const Text('Créer une sauvegarde')),
            OutlinedButton.icon(
                key: const ValueKey('btn-restore'),
                onPressed: _busy ? null : _restore,
                icon: const Icon(Icons.restore),
                label: const Text('Restaurer une sauvegarde')),
          ]),
        ]),
        card('Synchroniser Android et Windows', Icons.sync, [
          const Text('Méthode 1 — par fichier (fonctionne partout). Sur l\'appareil A : « Envoyer ». Transférez le fichier (WhatsApp, e-mail, clé USB, Drive…). '
              'Sur l\'appareil B : « Recevoir ». Les documents sont fusionnés ; si les deux appareils ont modifié le même document, '
              'les deux versions sont gardées (une copie « conflit » est créée). Faites l\'inverse ensuite pour que A reçoive aussi les changements de B.'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
                key: const ValueKey('btn-sync-send'),
                onPressed: _busy ? null : _sendSync,
                icon: const Icon(Icons.upload_file),
                label: const Text('Envoyer vers l\'autre appareil')),
            OutlinedButton.icon(
                key: const ValueKey('btn-sync-receive'),
                onPressed: _busy ? null : _receiveSync,
                icon: const Icon(Icons.download_for_offline_outlined),
                label: const Text('Recevoir de l\'autre appareil')),
          ]),
          const Divider(height: 24),
          const Text('Méthode 2 — par dossier partagé (automatique ensuite). Choisissez un dossier synchronisé par OneDrive, Google Drive, '
              'Dropbox ou Syncthing, le même sur les deux appareils. Chaque appareil y dépose son fichier et fusionne celui des autres. '
              'Sur Android, certains dossiers ne sont pas accessibles : utilisez alors la méthode 1.'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
                key: const ValueKey('btn-sync-folder'),
                onPressed: _busy ? null : () => _syncFolder(),
                icon: const Icon(Icons.folder_shared_outlined),
                label: const Text('Choisir le dossier et synchroniser')),
            if (_folder.isNotEmpty)
              OutlinedButton.icon(
                  onPressed: _busy ? null : () => _syncFolder(known: _folder),
                  icon: const Icon(Icons.sync),
                  label: const Text('Synchroniser maintenant')),
          ]),
        ]),
        card('Cloud (non activé)', Icons.cloud_outlined, [
          const Text('Un service cloud propre à l\'application (envoi automatique sans dossier à choisir) n\'est pas encore activé. '
              'Il ne le sera qu\'avec votre accord, après vous avoir présenté le fournisseur et ses coûts. '
              'Vos documents restent toujours exportables, avec ou sans cloud.'),
        ]),
        ]),
      ],
    );
  }
}
