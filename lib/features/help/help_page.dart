import 'package:flutter/material.dart';

import 'help_content.dart';

/// Mode d'emploi intégré : liste des chapitres, recherche, texte détaillé.
class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  int _index = 0;
  String _query = '';
  bool _showContent = false;

  List<HelpChapter> get _chapters {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return kHelpChapters;
    return kHelpChapters
        .where((c) =>
            c.title.toLowerCase().contains(q) ||
            c.paragraphs.any((p) => p.toLowerCase().contains(q)))
        .toList();
  }

  List<Widget> _entries(List<HelpChapter> items) {
    final out = <Widget>[];
    final grouped = _query.trim().isEmpty;
    String? lastGroup;
    for (var i = 0; i < items.length; i++) {
      if (grouped) {
        final g = helpGroupOf(items[i].title);
        if (g != null && g != lastGroup) {
          lastGroup = g;
          out.add(Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(g.toUpperCase(),
                  style: TextStyle(fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary))));
        }
      }
      out.add(ListTile(
        key: ValueKey('help-chapter-$i'),
        dense: true,
        selected: i == _index,
        title: Text(items[i].title),
        onTap: () => setState(() {
          _index = i;
          _showContent = true;
        }),
      ));
    }
    return out;
  }

  Widget _list(List<HelpChapter> items) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: TextField(
          onChanged: (v) => setState(() {
            _query = v;
            _index = 0;
          }),
          decoration: const InputDecoration(
              hintText: 'Chercher dans le mode d’emploi',
              prefixIcon: Icon(Icons.search, size: 18)),
        ),
      ),
      Expanded(
        child: items.isEmpty
            ? const Center(child: Text('Aucun résultat.'))
            : ListView(children: _entries(items)),
      ),
    ]);
  }

  Widget _content(List<HelpChapter> items, bool narrow) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = items[_index.clamp(0, items.length - 1)];
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (narrow)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: () => setState(() => _showContent = false),
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Chapitres')),
          ),
        Text(c.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        for (final p in c.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 16, child: Text(RegExp(r'^\d+\. ').hasMatch(p) ? '' : '•')),
                Expanded(child: Text(p, style: const TextStyle(height: 1.4))),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _chapters;
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 560) {
        return _showContent ? _content(items, true) : _list(items);
      }
      return Row(children: [
        SizedBox(width: 230, child: _list(items)),
        const VerticalDivider(width: 1),
        Expanded(child: _content(items, false)),
      ]);
    });
  }
}
