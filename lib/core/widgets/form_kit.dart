import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Place les enfants sur deux colonnes dès que la fenêtre est assez large, sinon sur une.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.children, this.breakpoint = 640, this.gap = 16});

  final List<Widget> children;
  final double breakpoint;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < breakpoint || children.length < 2) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
      }
      final left = <Widget>[], right = <Widget>[];
      for (var i = 0; i < children.length; i++) {
        (i.isEven ? left : right).add(children[i]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
        SizedBox(width: gap),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
      ]);
    });
  }
}

/// Liste qui passe automatiquement sur deux colonnes quand la fenêtre est large.
class AdaptiveList extends StatelessWidget {
  const AdaptiveList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.itemHeight = 68,
    this.breakpoint = 760,
    this.gap = 8,
    this.padding = EdgeInsets.zero,
  });

  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final double itemHeight;
  final double breakpoint;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= breakpoint) {
        return GridView.builder(
          padding: padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisExtent: itemHeight, crossAxisSpacing: gap + 4, mainAxisSpacing: gap),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      }
      return ListView.separated(
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, __) => SizedBox(height: gap),
        itemBuilder: itemBuilder,
      );
    });
  }
}

IconData iconForField(String key) {
  final k = key.toLowerCase();
  if (k.contains('montant') || k.contains('prix') || k.contains('taux') || k.contains('salaire') || k.contains('loyer')) return Icons.payments_outlined;
  if (k.contains('date') || k.contains('echeance')) return Icons.calendar_today_outlined;
  if (k.contains('adresse') || k.contains('lieu')) return Icons.place_outlined;
  if (k.contains('telephone') || k.contains('tel')) return Icons.phone_outlined;
  if (k.contains('email') || k.contains('mail')) return Icons.mail_outline;
  if (k.contains('duree') || k.contains('delai') || k.contains('periode')) return Icons.timer_outlined;
  if (k.contains('partie') || k.contains('nom') || k.contains('signataire') || k.contains('client') || k.contains('entreprise')) return Icons.person_outline;
  if (k.contains('objet') || k.contains('description') || k.contains('motif')) return Icons.description_outlined;
  if (k.contains('compte') || k.contains('iban') || k.contains('banque') || k.contains('rib') || k.contains('bic')) return Icons.account_balance_outlined;
  if (k.contains('numero') || k.contains('reference') || k.contains('immatriculation')) return Icons.tag;
  return Icons.edit_note_outlined;
}

String formatDateFr(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Case à remplir avec une étiquette toujours visible. Trois présentations au choix
/// dans les paramètres : cartes (étiquette au-dessus), fiche (étiquette à gauche), compact.
class LabeledField extends ConsumerWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.help,
    this.icon,
    this.multi = false,
    this.keyboard,
    this.date = false,
    this.onChanged,
    this.suffixText,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? help;
  final IconData? icon;
  final bool multi;
  final TextInputType? keyboard;
  final bool date;
  final ValueChanged<String>? onChanged;
  final String? suffixText;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 30),
      lastDate: DateTime(now.year + 30),
      helpText: label,
      cancelText: 'Annuler',
      confirmText: 'Choisir',
    );
    if (d != null) {
      controller.text = formatDateFr(d);
      onChanged?.call(controller.text);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(settingsProvider.select((s) => s.formStyle));
    final scheme = Theme.of(context).colorScheme;
    final dateButton = date
        ? IconButton(
            tooltip: 'Choisir une date',
            icon: const Icon(Icons.calendar_month_outlined, size: 20),
            onPressed: () => _pickDate(context))
        : null;

    InputDecoration deco({bool outlined = false, bool underline = false}) => InputDecoration(
          hintText: hint,
          isDense: true,
          suffixText: suffixText,
          suffixIcon: dateButton,
          filled: !underline && !outlined,
          fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          contentPadding: EdgeInsets.symmetric(horizontal: underline ? 2 : 12, vertical: 11),
          border: outlined
              ? const OutlineInputBorder()
              : underline
                  ? const UnderlineInputBorder()
                  : OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          enabledBorder: outlined
              ? null
              : underline
                  ? UnderlineInputBorder(borderSide: BorderSide(color: scheme.outlineVariant))
                  : OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6))),
          focusedBorder: outlined
              ? null
              : underline
                  ? UnderlineInputBorder(borderSide: BorderSide(color: scheme.primary, width: 2))
                  : OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: scheme.primary, width: 1.6)),
          labelText: outlined ? label : null,
        );

    Widget field(InputDecoration d) => TextField(
          controller: controller,
          minLines: 1,
          maxLines: multi ? 4 : 1,
          keyboardType: keyboard ?? (multi ? TextInputType.multiline : null),
          onChanged: onChanged,
          decoration: d,
        );

    final helper = help == null
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(top: 3), child: Text(help!, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)));

    final labelRow = Row(children: [
      if (icon != null) ...[Icon(icon, size: 15, color: scheme.primary), const SizedBox(width: 6)],
      Flexible(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
    ]);

    return LayoutBuilder(builder: (context, c) {
      final narrow = c.maxWidth < 420;
      Widget child;
      switch (style) {
        case FormStyle.compact:
          child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [field(deco(outlined: true)), helper]);
        case FormStyle.fiche when !narrow:
          child = Column(children: [
            Row(crossAxisAlignment: multi ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
              SizedBox(width: (c.maxWidth * 0.36).clamp(110, 200).toDouble(), child: Padding(padding: const EdgeInsets.only(right: 10), child: labelRow)),
              Expanded(child: field(deco(underline: true))),
            ]),
            if (help != null) Align(alignment: Alignment.centerRight, child: helper),
          ]);
        default:
          child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            labelRow,
            const SizedBox(height: 5),
            field(deco()),
            helper,
          ]);
      }
      return Padding(padding: const EdgeInsets.only(bottom: 12), child: child);
    });
  }
}

/// Bloc d'un formulaire : titre, icône, compteur de cases remplies et contenu.
class FormCard extends ConsumerWidget {
  const FormCard({super.key, required this.title, required this.children, this.icon, this.help, this.filled, this.total});

  final String title;
  final IconData? icon;
  final String? help;
  final int? filled, total;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(settingsProvider.select((s) => s.formStyle));
    final scheme = Theme.of(context).colorScheme;
    final header = Row(children: [
      if (icon != null) ...[
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: scheme.primary),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(child: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700))),
      if (filled != null && total != null && total! > 0)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
              color: filled == total ? Colors.green.withValues(alpha: 0.15) : scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)),
          child: Text('$filled/$total', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
    ]);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      header,
      if (help != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(help!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))),
      const SizedBox(height: 12),
      ...children,
    ]);
    if (style == FormStyle.compact) {
      return Padding(padding: const EdgeInsets.only(bottom: 14), child: body);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: Padding(padding: const EdgeInsets.all(16), child: body),
      ),
    );
  }
}
