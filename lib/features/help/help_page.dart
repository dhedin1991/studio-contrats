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
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => ListTile(
                  dense: true,
                  selected: i == _index,
                  title: Text(items[i].title),
                  onTap: () => setState(() {
                    _index = i;
                    _showContent = true;
                  }),
                ),
              ),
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
                const Padding(padding: EdgeInsets.only(top: 1, right: 8), child: Text('•')),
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
