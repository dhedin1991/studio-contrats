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
  'Lora': 'Lora (élégante, textes)',
  'EBGaramond': 'EB Garamond (classique, prestige)',
  'PlayfairDisplay': 'Playfair Display (titres)',
  'Montserrat': 'Montserrat (moderne)',
  'OpenSans': 'Open Sans (lisible)',
  'LibreBaskerville': 'Libre Baskerville (sérieuse)',
  'Gelasio': 'Gelasio (équivalent Georgia)',
  'Cousine': 'Cousine (équivalent Courier New)',
  'Roboto': 'Roboto (moderne)',
  'NotoSans': 'Noto Sans (type Verdana)',
  'NotoSerif': 'Noto Serif (classique)',
  'SourceSans3': 'Source Sans 3 (sobre)',
  'SourceSerif4': 'Source Serif 4 (livre)',
  'FiraSans': 'Fira Sans (type Trebuchet)',
  'LibreFranklin': 'Libre Franklin (type Franklin Gothic)',
  'Poppins': 'Poppins (type Century Gothic)',
  'Raleway': 'Raleway (élégante)',
  'Nunito': 'Nunito (arrondie)',
  'PTSerif': 'PT Serif (lisible)',
  'Merriweather': 'Merriweather (confort de lecture)',
  'CrimsonPro': 'Crimson Pro (type Garamond)',
  'LibreBodoni': 'Libre Bodoni (type Bodoni)',
  'Cinzel': 'Cinzel (capitales classiques, sans italique)',
  'DancingScript': 'Dancing Script (écriture manuscrite, sans italique)',
  'ComicNeue': 'Comic Neue (type Comic Sans)',
  'Anton': 'Anton (type Impact, sans gras ni italique)',
};

/// Regroupement des polices dans le menu de l'éditeur (chaque police figure dans un seul groupe).
const kFontGroups = <String, List<String>>{
  'Équivalents des polices Word': [
    'Carlito', 'Caladea', 'LiberationSans', 'LiberationSerif', 'Gelasio', 'Cousine', 'Poppins', 'ComicNeue', 'FiraSans', 'LibreFranklin', 'NotoSans',
  ],
  'Contrats et textes sérieux': [
    'LibreBaskerville', 'EBGaramond', 'CrimsonPro', 'Lora', 'PTSerif', 'SourceSerif4', 'NotoSerif', 'Merriweather',
  ],
  'Modernes': ['Montserrat', 'OpenSans', 'Roboto', 'SourceSans3', 'Raleway', 'Nunito'],
  'Titres et fantaisie': ['PlayfairDisplay', 'LibreBodoni', 'Cinzel', 'DancingScript', 'Anton'],
};

const kFontSizes = <double>[8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 32, 36, 48, 72];

class CharStyle {
  const CharStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.highlight = 0,
    this.link,
    this.size = 11,
    this.color = 0xFF000000,
    this.font = kDefaultFont,
  });

  final bool bold;
  final bool italic;
  final bool underline;

  /// Texte barré.
  final bool strike;

  /// Couleur de surlignage (ARGB), 0 = aucun.
  final int highlight;

  /// Adresse web ou e-mail du lien (https://… ou mailto:…), null = pas de lien.
  final String? link;
  final double size;
  final int color;
  final String font;

  CharStyle copyWith({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    int? highlight,
    String? link,
    bool clearLink = false,
    double? size,
    int? color,
    String? font,
  }) =>
      CharStyle(
        bold: bold ?? this.bold,
        italic: italic ?? this.italic,
        underline: underline ?? this.underline,
        strike: strike ?? this.strike,
        highlight: highlight ?? this.highlight,
        link: clearLink ? null : (link ?? this.link),
        size: size ?? this.size,
        color: color ?? this.color,
        font: font ?? this.font,
      );

  Map<String, Object?> toJson() =>
      {'b': bold, 'i': italic, 'u': underline, 's': size, 'c': color, 'f': font, if (strike) 'x': true, if (highlight != 0) 'h': highlight, if (link != null) 'l': link};

  factory CharStyle.fromJson(Map<String, Object?> m) => CharStyle(
        bold: m['b'] == true,
        italic: m['i'] == true,
        underline: m['u'] == true,
        strike: m['x'] == true,
        highlight: (m['h'] as num?)?.toInt() ?? 0,
        link: m['l'] as String?,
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
      other.strike == strike &&
      other.highlight == highlight &&
      other.link == link &&
      other.size == size &&
      other.color == color &&
      other.font == font;

  @override
  int get hashCode => Object.hash(bold, italic, underline, strike, highlight, link, size, color, font);
}

/// Couleur et soulignement donnés à un texte qui porte un lien.
const int kLinkColor = 0xFF1F5FD6;

/// Rend une adresse saisie utilisable : ajoute https:// ou mailto: si besoin. Null si elle n'est pas valide.
String? normalizeLink(String input) {
  final s = input.trim();
  if (s.isEmpty || s.contains(RegExp(r'\s'))) return null;
  if (RegExp(r'^(https?://|mailto:)\S+', caseSensitive: false).hasMatch(s)) return s;
  if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(s)) return 'mailto:$s';
  if (RegExp(r'^[\w\-]+(\.[\w\-]+)+(/\S*)?$').hasMatch(s)) return 'https://$s';
  return null;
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
    this.columns = 1,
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

  /// Nombre de colonnes de texte (1 à 3). Les paragraphes consécutifs ayant le même nombre
  /// forment une zone en colonnes où le texte coule d'une colonne à l'autre.
  int columns;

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
        columns: columns,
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
        if (columns > 1) 'cl': columns,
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
      columns: ((m['cl'] as num?)?.toInt() ?? 1).clamp(1, 3),
    );
  }
}

class PageBreakBlock extends Block {
  PageBreakBlock({String? id}) : super(id ?? newId());

  @override
  Map<String, Object?> toJson() => {'k': 'pagebreak', 'id': id};
}

class TableBlock extends Block {
  TableBlock({String? id, required this.cells, this.borders = true, this.weights, this.headerRow = false, Map<String, int>? fills, Map<String, int>? spans})
      : fills = fills ?? {},
        spans = spans ?? {},
        super(id ?? newId());

  /// Première ligne = en-tête : grisée et répétée en haut de chaque page quand le tableau se poursuit.
  bool headerRow;

  /// Couleurs de fond des cellules, clés « ligne:colonne ».
  Map<String, int> fills;

  /// Cellules fusionnées côte à côte : clé « ligne:colonne » de la cellule de gauche → nombre de colonnes (2 ou plus).
  /// Les cellules recouvertes sont masquées ; leur contenu est ramené dans la cellule de gauche à la fusion.
  Map<String, int> spans;

  int spanAt(int r, int c) {
    final s = spans['$r:$c'] ?? 1;
    return s < 2 ? 1 : (c + s > colCount ? colCount - c : s);
  }

  /// Vrai si la cellule est masquée par la fusion d'une cellule située à sa gauche.
  bool isCovered(int r, int c) {
    for (var k = 0; k < c; k++) {
      if (k + spanAt(r, k) > c) return true;
    }
    return false;
  }

  /// Fusionne la cellule (r, c) avec la cellule visible à sa droite. Faux s'il n'y en a pas.
  bool mergeRight(int r, int c) {
    final next = c + spanAt(r, c);
    if (r < 0 || r >= rowCount || c < 0 || next >= colCount) return false;
    final extra = spanAt(r, next);
    final moved = cells[r][next];
    if (moved.any((x) => x.text.trim().isNotEmpty)) {
      final here = cells[r][c];
      final sep = here.any((x) => x.text.trim().isNotEmpty) ? [const TextRun(' ', cellStyle)] : <TextRun>[];
      cells[r][c] = [...here.where((x) => x.text.isNotEmpty), ...sep, ...moved.where((x) => x.text.isNotEmpty)];
    }
    for (var k = next; k < next + extra; k++) {
      cells[r][k] = [const TextRun('', cellStyle)];
      spans.remove('$r:$k');
    }
    spans['$r:$c'] = spanAt(r, c) + extra;
    return true;
  }

  /// Annule la fusion de la cellule (r, c).
  bool unmerge(int r, int c) => spans.remove('$r:$c') != null;

  static const headerFill = 0xFFE4EAF2;

  /// Couleur de fond effective d'une cellule (null = transparent).
  int? fillAt(int r, int c) => fills['$r:$c'] ?? (headerRow && r == 0 ? headerFill : null);

  void setFill(int r, int c, int? color) {
    if (color == null) {
      fills.remove('$r:$c');
    } else {
      fills['$r:$c'] = color;
    }
  }

  void setRowFill(int r, int? color) {
    for (var c = 0; c < colCount; c++) {
      setFill(r, c, color);
    }
  }

  void _remap({required bool rows, required int index, required int delta}) {
    fills = _remapKeys(fills, rows: rows, index: index, delta: delta);
    if (rows) {
      spans = _remapKeys(spans, rows: rows, index: index, delta: delta);
    } else {
      spans.clear(); // les fusions ne suivent pas les ajouts ou suppressions de colonnes
    }
  }

  Map<String, int> _remapKeys(Map<String, int> source, {required bool rows, required int index, required int delta}) {
    final out = <String, int>{};
    source.forEach((k, v) {
      final p = k.split(':');
      var r = int.parse(p[0]), c = int.parse(p[1]);
      final x = rows ? r : c;
      var nx = x;
      if (delta > 0 && x >= index) nx = x + 1;
      if (delta < 0) {
        if (x == index) return;
        if (x > index) nx = x - 1;
      }
      if (rows) {
        r = nx;
      } else {
        c = nx;
      }
      out['$r:$c'] = v;
    });
    return out;
  }

  /// Largeurs relatives des colonnes (null = colonnes égales).
  List<double>? weights;

  /// Parts de largeur de chaque colonne, dont la somme vaut 1.
  List<double> get fractions {
    final n = colCount;
    final w = weights;
    if (w == null || w.length != n || w.any((x) => x <= 0)) return List.filled(n, 1 / n);
    final s = w.fold<double>(0, (a, b) => a + b);
    return [for (final x in w) x / s];
  }

  /// Largeurs des colonnes en pourcentages (une valeur par colonne). Ignorées si elles ne sont pas valides.
  bool setWidthPercents(List<double> p) {
    if (p.length != colCount || p.any((x) => x < 3)) return false;
    weights = [for (final x in p) x / 100];
    return true;
  }

  /// Largeurs actuelles des colonnes en pourcentages.
  List<double> get widthPercents => [for (final f in fractions) f * 100];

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
    final idx = at ?? cells.length;
    _remap(rows: true, index: idx, delta: 1);
    cells.insert(idx, row);
  }

  void addColumn([int? at]) {
    weights = null;
    _remap(rows: false, index: at ?? colCount, delta: 1);
    for (final row in cells) {
      row.insert(at ?? row.length, [const TextRun('', cellStyle)]);
    }
  }

  void removeRow(int i) {
    if (cells.length > 1 && i >= 0 && i < cells.length) {
      _remap(rows: true, index: i, delta: -1);
      cells.removeAt(i);
    }
  }

  void removeColumn(int j) {
    weights = null;
    if (colCount > 1 && j >= 0 && j < colCount) {
      _remap(rows: false, index: j, delta: -1);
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
        if (weights != null) 'w': weights,
        if (headerRow) 'hr': true,
        if (fills.isNotEmpty) 'fills': fills,
        if (spans.isNotEmpty) 'spans': spans,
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
        id: m['id'] as String?,
        cells: rows,
        borders: m['borders'] != false,
        weights: (m['w'] as List?)?.map((e) => (e as num).toDouble()).toList(),
        headerRow: m['hr'] == true,
        fills: {for (final e in ((m['fills'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
        spans: {for (final e in ((m['spans'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()});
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
    Map<String, String>? fields,
    this.designId = 'aucun',
    this.designPalette = 'marine',
  })  : setup = setup ?? PageSetup(),
        fields = fields ?? {},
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

  /// Champs automatiques : {{clef}} dans le texte est remplacé par la valeur à l'aperçu et à l'export.
  Map<String, String> fields;

  /// Design de page (cadre, bandeaux…) et palette de couleurs : voir design.dart.
  String designId;
  String designPalette;

  static final fieldPattern = RegExp(r'\{\{\s*([^{}]+?)\s*\}\}');

  static String fieldKey(String raw) => raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  /// Remplace les champs renseignés ; ceux qui ne le sont pas restent visibles ({{clef}}).
  String substitute(String s) => s.replaceAllMapped(fieldPattern, (m) {
        final v = fields[fieldKey(m.group(1)!)];
        return (v == null || v.isEmpty) ? m.group(0)! : v;
      });

  /// Clefs de champs présentes dans le texte, dans l'ordre d'apparition.
  List<String> get fieldKeys {
    final out = <String>[];
    void scan(String s) {
      for (final m in fieldPattern.allMatches(s)) {
        final k = fieldKey(m.group(1)!);
        if (!out.contains(k)) out.add(k);
      }
    }

    for (final b in blocks) {
      if (b is Paragraph) {
        scan(b.text);
      } else if (b is TableBlock) {
        for (final row in b.cells) {
          for (final cell in row) {
            scan(cell.map((r) => r.text).join());
          }
        }
      }
    }
    return out;
  }

  /// Copie dont les champs sont remplacés (le modèle d'origine n'est pas modifié).
  DocModel resolved() {
    if (fields.isEmpty || fields.values.every((v) => v.isEmpty)) return this;
    List<TextRun> sub(List<TextRun> runs) => [for (final r in runs) TextRun(substitute(r.text), r.style)];
    final nb = <Block>[
      for (final b in blocks)
        if (b is Paragraph)
          Paragraph(
              id: b.id,
              runs: sub(b.runs),
              align: b.align,
              preset: b.preset,
              list: b.list,
              spaceBefore: b.spaceBefore,
              spaceAfter: b.spaceAfter,
              lineHeight: b.lineHeight,
              indent: b.indent,
              columns: b.columns)
        else if (b is TableBlock)
          TableBlock(id: b.id, borders: b.borders, weights: b.weights, headerRow: b.headerRow, fills: Map.of(b.fills), spans: Map.of(b.spans), cells: [
            for (final row in b.cells) [for (final cell in row) sub(cell)]
          ])
        else
          b
    ];
    final f = FooterConfig.fromJson(footer.toJson())..text = substitute(footer.text);
    return DocModel(
        setup: setup,
        blocks: nb,
        elements: elements,
        header: header,
        footer: f,
        fields: fields,
        designId: designId,
        designPalette: designPalette);
  }

  String toJsonString() => jsonEncode({
        'v': formatVersion,
        'setup': setup.toJson(),
        'blocks': [for (final b in blocks) b.toJson()],
        'els': [for (final e in elements) e.toJson()],
        'hdr': header.toJson(),
        'ftr': footer.toJson(),
        if (fields.isNotEmpty) 'flds': fields,
        if (designId != 'aucun') 'dsg': [designId, designPalette],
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
        fields: {
          for (final e in ((m['flds'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString()
        },
        designId: ((m['dsg'] as List?)?.firstOrNull ?? 'aucun').toString(),
        designPalette: (((m['dsg'] as List?)?.length ?? 0) > 1 ? (m['dsg'] as List)[1] : 'marine').toString(),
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
