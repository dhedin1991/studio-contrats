import 'dart:convert';

import '../core/ids.dart';
import 'elements.dart';

/// Modèle de document indépendant de l'interface : sert à l'éditeur, à la
/// mise en page, à l'aperçu et (plus tard) aux exports PDF et DOCX.

const kDefaultFont = 'Carlito';

const kFonts = <String, String>{
  'Carlito': 'Carlito (type Calibri)',
  'Caladea': 'Caladea (type Cambria)',
  'LiberationSans': 'Liberation Sans (type Arial)',
  'LiberationSerif': 'Liberation Serif (type Times)',
};

const kFontSizes = <double>[8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 36, 48, 72];

class CharStyle {
  const CharStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.size = 11,
    this.color = 0xFF000000,
    this.font = kDefaultFont,
  });

  final bool bold;
  final bool italic;
  final bool underline;
  final double size;
  final int color;
  final String font;

  CharStyle copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    double? size,
    int? color,
    String? font,
  }) =>
      CharStyle(
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        size: size ?? this.size,
        color: color ?? this.color,
        font: font ?? this.font,
      );

  Map<String, Object?> toJson() =>
      {'b': bold, 'i': italic, 'u': underline, 's': size, 'c': color, 'f': font};

  factory CharStyle.fromJson(Map<String, Object?> m) => CharStyle(
        bold: m['b'] == true,
        italic: m['i'] == true,
        underline: m['u'] == true,
        size: (m['s'] as num?)?.toDouble() ?? 11,
        color: (m['c'] as num?)?.toInt() ?? 0xFF000000,
        font: m['f'] as String? ?? kDefaultFont,
      );

  @override
  bool operator ==(Object other) =>
      other is CharStyle &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.size == size &&
      other.color == color &&
      other.font == font;

  @override
  int get hashCode => Object.hash(bold, italic, underline, size, color, font);
}

class TextRun {
  const TextRun(this.text, this.style);

  final String text;
  final CharStyle style;

  Map<String, Object?> toJson() => {'t': text, 'st': style.toJson()};

  factory TextRun.fromJson(Map<String, Object?> m) => TextRun(
        m['t'] as String? ?? '',
        CharStyle.fromJson((m['st'] as Map?)?.cast<String, Object?>() ?? const {}),
      );
}

List<TextRun> runsFromJson(Object? v) => [
      for (final r in (v as List? ?? const []))
        TextRun.fromJson((r as Map).cast<String, Object?>())
    ];

enum ParaAlign { left, center, right, justify }

enum ParaPreset { normal, title, heading1, heading2, heading3 }

extension ParaPresetInfo on ParaPreset {
  String get label => switch (this) {
        ParaPreset.normal => 'Texte normal',
        ParaPreset.title => 'Titre',
        ParaPreset.heading1 => 'Titre 1',
        ParaPreset.heading2 => 'Titre 2',
        ParaPreset.heading3 => 'Titre 3',
      };
}

enum ListKind { none, bullet, numbered }

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

abstract class Block {
  Block(this.id);

  final String id;

  Map<String, Object?> toJson();

  static Block fromJson(Map<String, Object?> m) {
    switch (m['k']) {
      case 'pagebreak':
        return PageBreakBlock(id: m['id'] as String? ?? newId());
      case 'table':
        return TableBlock.fromJson(m);
      default:
        return Paragraph.fromJson(m);
    }
  }
}

class Paragraph extends Block {
  Paragraph({
    String? id,
    List<TextRun>? runs,
    this.align = ParaAlign.left,
    this.preset = ParaPreset.normal,
    this.list = ListKind.none,
    this.spaceBefore = 0,
    this.spaceAfter = 6,
    this.lineHeight = 1.15,
    this.indent = 0,
  })  : runs = runs ?? [const TextRun('', CharStyle())],
        super(id ?? newId());

  List<TextRun> runs;
  ParaAlign align;
  ParaPreset preset;
  ListKind list;
  double spaceBefore;
  double spaceAfter;
  double lineHeight;
  double indent;

  String get text => runs.map((r) => r.text).join();

  /// Applique un style prédéfini (titre, sous-titre…) : taille, gras, espacements.
  void applyPreset(ParaPreset p) {
    preset = p;
    final (size, bold, before, after) = switch (p) {
      ParaPreset.normal => (11.0, false, 0.0, 6.0),
      ParaPreset.title => (24.0, true, 0.0, 12.0),
      ParaPreset.heading1 => (18.0, true, 12.0, 6.0),
      ParaPreset.heading2 => (14.0, true, 10.0, 4.0),
      ParaPreset.heading3 => (12.0, true, 8.0, 3.0),
    };
    runs = [for (final r in runs) TextRun(r.text, r.style.copyWith(size: size, bold: bold))];
    spaceBefore = before;
    spaceAfter = after;
  }

  Paragraph copyEmpty() => Paragraph(
        runs: [TextRun('', runs.isEmpty ? const CharStyle() : runs.last.style)],
        align: align,
        preset: preset,
        list: list,
        spaceBefore: spaceBefore,
        spaceAfter: spaceAfter,
        lineHeight: lineHeight,
        indent: indent,
      );

  @override
  Map<String, Object?> toJson() => {
        'k': 'p',
        'id': id,
        'runs': [for (final r in runs) r.toJson()],
        'align': align.name,
        'preset': preset.name,
        'list': list.name,
        'sb': spaceBefore,
        'sa': spaceAfter,
        'lh': lineHeight,
        'ind': indent,
      };

  factory Paragraph.fromJson(Map<String, Object?> m) {
    final runs = runsFromJson(m['runs']);
    return Paragraph(
      id: m['id'] as String?,
      runs: runs.isEmpty ? null : runs,
      align: _enumByName(ParaAlign.values, m['align'], ParaAlign.left),
      preset: _enumByName(ParaPreset.values, m['preset'], ParaPreset.normal),
      list: _enumByName(ListKind.values, m['list'], ListKind.none),
      spaceBefore: (m['sb'] as num?)?.toDouble() ?? 0,
      spaceAfter: (m['sa'] as num?)?.toDouble() ?? 6,
      lineHeight: (m['lh'] as num?)?.toDouble() ?? 1.15,
      indent: (m['ind'] as num?)?.toDouble() ?? 0,
    );
  }
}

class PageBreakBlock extends Block {
  PageBreakBlock({String? id}) : super(id ?? newId());

  @override
  Map<String, Object?> toJson() => {'k': 'pagebreak', 'id': id};
}

class TableBlock extends Block {
  TableBlock({String? id, required this.cells, this.borders = true})
      : super(id ?? newId());

  /// lignes → colonnes → texte de la cellule
  List<List<List<TextRun>>> cells;
  bool borders;

  static const cellStyle = CharStyle(size: 10.5);

  factory TableBlock.empty(int rows, int cols) => TableBlock(cells: [
        for (var r = 0; r < rows; r++)
          [for (var c = 0; c < cols; c++) [const TextRun('', cellStyle)]]
      ]);

  int get rowCount => cells.length;
  int get colCount => cells.isEmpty ? 0 : cells.first.length;

  void addRow([int? at]) {
    final row = [for (var c = 0; c < colCount; c++) [const TextRun('', cellStyle)]];
    cells.insert(at ?? cells.length, row);
  }

  void addColumn([int? at]) {
    for (final row in cells) {
      row.insert(at ?? row.length, [const TextRun('', cellStyle)]);
    }
  }

  void removeRow(int i) {
    if (cells.length > 1 && i >= 0 && i < cells.length) cells.removeAt(i);
  }

  void removeColumn(int j) {
    if (colCount > 1 && j >= 0 && j < colCount) {
      for (final row in cells) {
        row.removeAt(j);
      }
    }
  }

  @override
  Map<String, Object?> toJson() => {
        'k': 'table',
        'id': id,
        'borders': borders,
        'cells': [
          for (final row in cells)
            [
              for (final cell in row) [for (final r in cell) r.toJson()]
            ]
        ],
      };

  factory TableBlock.fromJson(Map<String, Object?> m) {
    final rows = <List<List<TextRun>>>[];
    for (final row in (m['cells'] as List? ?? const [])) {
      rows.add([for (final cell in (row as List)) runsFromJson(cell)]);
    }
    if (rows.isEmpty || rows.first.isEmpty) return TableBlock.empty(2, 2);
    return TableBlock(
        id: m['id'] as String?, cells: rows, borders: m['borders'] != false);
  }
}

const double kA4Width = 595.28;
const double kA4Height = 841.89;

class PageSetup {
  PageSetup({
    this.landscape = false,
    this.marginTop = 56.7,
    this.marginBottom = 56.7,
    this.marginLeft = 70.9,
    this.marginRight = 70.9,
    this.showPageNumbers = true,
  });

  bool landscape;
  double marginTop;
  double marginBottom;
  double marginLeft;
  double marginRight;
  bool showPageNumbers;

  double get pageWidth => landscape ? kA4Height : kA4Width;
  double get pageHeight => landscape ? kA4Width : kA4Height;
  double get contentWidth => pageWidth - marginLeft - marginRight;
  double get contentHeight => pageHeight - marginTop - marginBottom;

  Map<String, Object?> toJson() => {
        'landscape': landscape,
        'mt': marginTop,
        'mb': marginBottom,
        'ml': marginLeft,
        'mr': marginRight,
        'pn': showPageNumbers,
      };

  factory PageSetup.fromJson(Map<String, Object?> m) => PageSetup(
        landscape: m['landscape'] == true,
        marginTop: (m['mt'] as num?)?.toDouble() ?? 56.7,
        marginBottom: (m['mb'] as num?)?.toDouble() ?? 56.7,
        marginLeft: (m['ml'] as num?)?.toDouble() ?? 70.9,
        marginRight: (m['mr'] as num?)?.toDouble() ?? 70.9,
        showPageNumbers: m['pn'] != false,
      );
}

class DocModel {
  DocModel({
    PageSetup? setup,
    List<Block>? blocks,
    List<DocElement>? elements,
    HeaderConfig? header,
    FooterConfig? footer,
  })  : setup = setup ?? PageSetup(),
        blocks = blocks ?? [Paragraph()],
        elements = elements ?? [],
        header = header ?? HeaderConfig(),
        footer = footer ?? FooterConfig();

  static const formatVersion = 2;

  PageSetup setup;
  List<Block> blocks;

  /// Images, arrière-plans et filigranes (l'ordre de la liste = ordre des calques).
  List<DocElement> elements;
  HeaderConfig header;
  FooterConfig footer;

  String toJsonString() => jsonEncode({
        'v': formatVersion,
        'setup': setup.toJson(),
        'blocks': [for (final b in blocks) b.toJson()],
        'els': [for (final e in elements) e.toJson()],
        'hdr': header.toJson(),
        'ftr': footer.toJson(),
      });

  /// Tolérant : un contenu vide ou invalide donne un document vierge.
  factory DocModel.fromJsonString(String? s) {
    if (s == null || s.trim().isEmpty) return DocModel();
    try {
      final m = (jsonDecode(s) as Map).cast<String, Object?>();
      final blocks = [
        for (final b in (m['blocks'] as List? ?? const []))
          Block.fromJson((b as Map).cast<String, Object?>())
      ];
      return DocModel(
        setup: PageSetup.fromJson((m['setup'] as Map?)?.cast<String, Object?>() ?? const {}),
        blocks: blocks.isEmpty ? null : blocks,
        elements: [
          for (final e in (m['els'] as List? ?? const []))
            DocElement.fromJson((e as Map).cast<String, Object?>())
        ],
        header: HeaderConfig.fromJson((m['hdr'] as Map?)?.cast<String, Object?>() ?? const {}),
        footer: FooterConfig.fromJson((m['ftr'] as Map?)?.cast<String, Object?>() ?? const {}),
      );
    } catch (_) {
      return DocModel();
    }
  }

  String get plainText => [
        for (final b in blocks)
          if (b is Paragraph) b.text
      ].join('\n');
}
