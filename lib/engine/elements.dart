import 'dart:math' as math;

import 'package:flutter/painting.dart' show Rect;

import 'model.dart';

enum ElementKind { image, watermark }

/// Sur quelles pages l'élément apparaît.
enum PageScope { all, first, custom }

/// Emplacements prédéfinis.
enum Slot {
  topLeft,
  topCenter,
  topRight,
  center,
  bottomLeft,
  bottomCenter,
  bottomRight,
  background,
}

extension SlotInfo on Slot {
  String get label => switch (this) {
        Slot.topLeft => 'Haut à gauche',
        Slot.topCenter => 'Haut (centre)',
        Slot.topRight => 'Haut à droite',
        Slot.center => 'Centre',
        Slot.bottomLeft => 'Bas à gauche',
        Slot.bottomCenter => 'Bas (centre)',
        Slot.bottomRight => 'Bas à droite',
        Slot.background => 'Arrière-plan',
      };
}

const kSlotMargin = 28.0;

/// Position (x, y) d'un élément de taille [w] × [h] dans un emplacement prédéfini.
({double x, double y}) slotPosition(Slot slot, PageSetup s, double w, double h) {
  final right = s.pageWidth - kSlotMargin - w;
  final bottom = s.pageHeight - kSlotMargin - h;
  final cx = (s.pageWidth - w) / 2;
  final cy = (s.pageHeight - h) / 2;
  return switch (slot) {
    Slot.topLeft => (x: kSlotMargin, y: kSlotMargin),
    Slot.topCenter => (x: cx, y: kSlotMargin),
    Slot.topRight => (x: right, y: kSlotMargin),
    Slot.center => (x: cx, y: cy),
    Slot.bottomLeft => (x: kSlotMargin, y: bottom),
    Slot.bottomCenter => (x: cx, y: bottom),
    Slot.bottomRight => (x: right, y: bottom),
    Slot.background => (x: 0, y: 0),
  };
}

/// Image, logo, arrière-plan ou filigrane texte posé sur la page (coordonnées en points).
class DocElement {
  DocElement({
    required this.id,
    required this.kind,
    this.assetId,
    this.text = '',
    this.name = '',
    this.x = 0,
    this.y = 0,
    this.w = 120,
    this.h = 120,
    this.rotation = 0,
    this.opacity = 1,
    this.front = false,
    this.locked = false,
    this.scope = PageScope.all,
    List<int>? pages,
    this.colorValue = 0xFF808080,
    this.fontSize = 64,
    this.fullPage = false,
  }) : pages = pages ?? [];

  final String id;
  final ElementKind kind;
  String? assetId;
  String text;
  String name;
  double x, y, w, h;
  double rotation; // degrés
  double opacity; // 0..1
  bool front; // true : devant le texte ; false : derrière
  bool locked;
  PageScope scope;
  List<int> pages; // numéros de page (0 = première), pour PageScope.custom
  int colorValue;
  double fontSize;
  bool fullPage; // arrière-plan couvrant toute la page

  bool appliesTo(int pageIndex) => switch (scope) {
        PageScope.all => true,
        PageScope.first => pageIndex == 0,
        PageScope.custom => pages.contains(pageIndex),
      };

  Rect get rect => Rect.fromLTWH(x, y, w, h);

  DocElement copy(String newId) => DocElement(
        id: newId,
        kind: kind,
        assetId: assetId,
        text: text,
        name: name,
        x: x,
        y: y,
        w: w,
        h: h,
        rotation: rotation,
        opacity: opacity,
        front: front,
        locked: locked,
        scope: scope,
        pages: [...pages],
        colorValue: colorValue,
        fontSize: fontSize,
        fullPage: fullPage,
      );

  /// Le point (en coordonnées page) touche-t-il l'élément, rotation comprise ?
  bool hit(double px, double py, PageSetup s) {
    final r = fullPage ? Rect.fromLTWH(0, 0, s.pageWidth, s.pageHeight) : rect;
    final c = r.center;
    final a = -rotation * math.pi / 180;
    final dx = px - c.dx, dy = py - c.dy;
    final lx = dx * math.cos(a) - dy * math.sin(a);
    final ly = dx * math.sin(a) + dy * math.cos(a);
    return lx.abs() <= r.width / 2 && ly.abs() <= r.height / 2;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'k': kind.name,
        if (assetId != null) 'a': assetId,
        'tx': text,
        'nm': name,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'r': rotation,
        'o': opacity,
        'f': front,
        'l': locked,
        'sc': scope.name,
        'pg': pages,
        'c': colorValue,
        'fs': fontSize,
        'fp': fullPage,
      };

  factory DocElement.fromJson(Map<String, Object?> m) => DocElement(
        id: m['id'] as String,
        kind: ElementKind.values
            .firstWhere((k) => k.name == m['k'], orElse: () => ElementKind.image),
        assetId: m['a'] as String?,
        text: (m['tx'] as String?) ?? '',
        name: (m['nm'] as String?) ?? '',
        x: (m['x'] as num?)?.toDouble() ?? 0,
        y: (m['y'] as num?)?.toDouble() ?? 0,
        w: (m['w'] as num?)?.toDouble() ?? 120,
        h: (m['h'] as num?)?.toDouble() ?? 120,
        rotation: (m['r'] as num?)?.toDouble() ?? 0,
        opacity: ((m['o'] as num?)?.toDouble() ?? 1).clamp(0.0, 1.0),
        front: m['f'] == true,
        locked: m['l'] == true,
        scope: PageScope.values
            .firstWhere((k) => k.name == m['sc'], orElse: () => PageScope.all),
        pages: [for (final p in (m['pg'] as List? ?? const [])) (p as num).toInt()],
        colorValue: (m['c'] as num?)?.toInt() ?? 0xFF808080,
        fontSize: (m['fs'] as num?)?.toDouble() ?? 64,
        fullPage: m['fp'] == true,
      );
}

/// En-tête de document : modèle de présentation + informations de l'entreprise.
class HeaderConfig {
  HeaderConfig({
    this.enabled = false,
    this.firstPageOnly = false,
    this.template = 0,
    this.company = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.refs = '',
    this.logoAssetId,
    this.logoSize = 44,
    this.colorValue = 0xFF14283F,
    this.fontSize = 10,
    this.showRule = true,
    this.topOffset = 24,
  });

  bool enabled;
  bool firstPageOnly;

  /// Distance entre le haut de la page et l'en-tête (plus grande quand le design a un cadre).
  double topOffset;

  /// 0 Classique (logo à gauche, texte à droite) · 1 Centré · 2 Bandeau · 3 Sobre (tout à gauche).
  int template;
  String company, address, phone, email, refs;
  String? logoAssetId;
  double logoSize;
  int colorValue;
  double fontSize;
  bool showRule;

  static const templateNames = ['Classique', 'Centré', 'Bandeau', 'Sobre'];

  /// Lignes de texte à afficher (les champs vides sont ignorés).
  List<String> get lines => [
        if (company.trim().isNotEmpty) company.trim(),
        if (address.trim().isNotEmpty) address.trim(),
        [if (phone.trim().isNotEmpty) phone.trim(), if (email.trim().isNotEmpty) email.trim()]
            .join('  ·  '),
        if (refs.trim().isNotEmpty) refs.trim(),
      ].where((l) => l.isNotEmpty).toList();

  bool get hasContent => lines.isNotEmpty || logoAssetId != null;

  bool showsOn(int pageIndex) => enabled && hasContent && (pageIndex == 0 || !firstPageOnly);

  static const top = 24.0;

  double get textHeight => lines.length * fontSize * 1.3 + (company.trim().isNotEmpty ? 3 : 0);

  /// Hauteur occupée par l'en-tête (de son bord haut jusqu'à son bord bas, règle comprise).
  double get height {
    final logoH = logoAssetId != null ? logoSize : 0.0;
    final h = switch (template) {
      1 => logoH + (logoH > 0 && lines.isNotEmpty ? 4 : 0) + textHeight,
      2 => math.max(logoH, textHeight) + 20,
      3 => logoH + (logoH > 0 && lines.isNotEmpty ? 4 : 0) + textHeight,
      _ => math.max(logoH, textHeight),
    };
    return h + (showRule && template != 2 ? 8 : 0);
  }

  /// Ordonnée à partir de laquelle le texte du document peut commencer.
  double get bottom => topOffset + height + 10;

  Map<String, Object?> toJson() => {
        'en': enabled,
        'fo': firstPageOnly,
        'tp': template,
        'co': company,
        'ad': address,
        'ph': phone,
        'em': email,
        'rf': refs,
        if (logoAssetId != null) 'lg': logoAssetId,
        'ls': logoSize,
        'c': colorValue,
        'fs': fontSize,
        'ru': showRule,
        if (topOffset != 24) 'to': topOffset,
      };

  factory HeaderConfig.fromJson(Map<String, Object?> m) => HeaderConfig(
        enabled: m['en'] == true,
        firstPageOnly: m['fo'] == true,
        template: ((m['tp'] as num?)?.toInt() ?? 0).clamp(0, 3),
        company: (m['co'] as String?) ?? '',
        address: (m['ad'] as String?) ?? '',
        phone: (m['ph'] as String?) ?? '',
        email: (m['em'] as String?) ?? '',
        refs: (m['rf'] as String?) ?? '',
        logoAssetId: m['lg'] as String?,
        logoSize: (m['ls'] as num?)?.toDouble() ?? 44,
        colorValue: (m['c'] as num?)?.toInt() ?? 0xFF14283F,
        fontSize: (m['fs'] as num?)?.toDouble() ?? 10,
        showRule: m['ru'] != false,
        topOffset: (m['to'] as num?)?.toDouble() ?? 24,
      );

  HeaderConfig copy() => HeaderConfig.fromJson(toJson());
}

/// Pied de page : texte libre aligné ; le numéro de page reste géré par la mise en page.
class FooterConfig {
  FooterConfig({
    this.enabled = false,
    this.text = '',
    this.align = 1,
    this.firstPage = true,
    this.colorValue = 0xFF555555,
    this.fontSize = 9,
    this.showRule = true,
  });

  bool enabled;
  String text;

  /// 0 gauche · 1 centre · 2 droite.
  int align;
  bool firstPage;
  int colorValue;
  double fontSize;
  bool showRule;

  List<String> get lines =>
      text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

  bool showsOn(int pageIndex) =>
      enabled && lines.isNotEmpty && (pageIndex > 0 || firstPage);

  /// Espace à réserver en bas de page (au-dessus du numéro de page).
  double get reserve => lines.length * fontSize * 1.3 + 54;

  Map<String, Object?> toJson() => {
        'en': enabled,
        'tx': text,
        'al': align,
        'fp': firstPage,
        'c': colorValue,
        'fs': fontSize,
        'ru': showRule,
      };

  factory FooterConfig.fromJson(Map<String, Object?> m) => FooterConfig(
        enabled: m['en'] == true,
        text: (m['tx'] as String?) ?? '',
        align: ((m['al'] as num?)?.toInt() ?? 1).clamp(0, 2),
        firstPage: m['fp'] != false,
        colorValue: (m['c'] as num?)?.toInt() ?? 0xFF555555,
        fontSize: (m['fs'] as num?)?.toDouble() ?? 9,
        showRule: m['ru'] != false,
      );

  FooterConfig copy() => FooterConfig.fromJson(toJson());
}
