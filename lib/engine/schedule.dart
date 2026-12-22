import 'billing.dart';
import 'model.dart';

/// Tableau de remboursement d'un prêt (échéances mensuelles constantes, ou capital constant).
enum RepaymentMode { constantPayment, constantPrincipal }

class ScheduleRow {
  const ScheduleRow(this.n, this.date, this.payment, this.interest, this.principal, this.balance);
  final int n;
  final DateTime date;
  final double payment, interest, principal, balance;
}

double _r2(double v) => (v * 100).roundToDouble() / 100;

DateTime addMonths(DateTime d, int months) {
  final y = d.year + (d.month - 1 + months) ~/ 12;
  final m = (d.month - 1 + months) % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > last ? last : d.day);
}

List<ScheduleRow> buildSchedule({
  required double principal,
  required double annualRatePercent,
  required int months,
  required DateTime firstDate,
  RepaymentMode mode = RepaymentMode.constantPayment,
}) {
  if (principal <= 0 || months <= 0) return const [];
  final i = annualRatePercent / 100 / 12;
  final rows = <ScheduleRow>[];
  var balance = _r2(principal);
  final fixed = mode == RepaymentMode.constantPayment
      ? (i == 0 ? principal / months : principal * i / (1 - _pow(1 + i, -months)))
      : 0.0;
  final fixedPrincipal = principal / months;
  for (var n = 1; n <= months; n++) {
    final interest = _r2(balance * i);
    var cap = mode == RepaymentMode.constantPayment ? _r2(fixed) - interest : _r2(fixedPrincipal);
    if (n == months || cap > balance) cap = balance; // la dernière échéance solde exactement le prêt
    final pay = _r2(cap + interest);
    balance = _r2(balance - cap);
    rows.add(ScheduleRow(n, addMonths(firstDate, n - 1), pay, interest, cap, balance));
  }
  return rows;
}

double _pow(double b, int e) {
  var r = 1.0;
  final neg = e < 0;
  for (var k = 0; k < e.abs(); k++) {
    r *= b;
  }
  return neg ? 1 / r : r;
}

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Blocs prêts à insérer : titre, tableau (en-tête répété) et total des intérêts.
List<Block> scheduleBlocks(List<ScheduleRow> rows, Currency cur, {String title = 'Tableau de remboursement'}) {
  if (rows.isEmpty) return const [];
  const head = CharStyle(size: 9.5, bold: true);
  const body = CharStyle(size: 9.5);
  final t = TableBlock.empty(rows.length + 1, 6)
    ..headerRow = true
    ..weights = [0.07, 0.16, 0.19, 0.19, 0.19, 0.20];
  final heads = ['N°', 'Date', 'Échéance', 'Intérêts', 'Capital', 'Reste dû'];
  for (var c = 0; c < 6; c++) {
    t.cells[0][c] = [TextRun(heads[c], head)];
  }
  for (var r = 0; r < rows.length; r++) {
    final x = rows[r];
    final vals = ['${x.n}', _d(x.date), formatMoney(x.payment, cur), formatMoney(x.interest, cur), formatMoney(x.principal, cur), formatMoney(x.balance, cur)];
    for (var c = 0; c < 6; c++) {
      t.cells[r + 1][c] = [TextRun(vals[c], body)];
    }
  }
  final totalInterest = rows.fold<double>(0, (s, r) => s + r.interest);
  final totalPaid = rows.fold<double>(0, (s, r) => s + r.payment);
  return [
    Paragraph(runs: [TextRun(title, const CharStyle(size: 13, bold: true))], spaceBefore: 10, spaceAfter: 6, preset: ParaPreset.heading3),
    t,
    Paragraph(
        runs: [TextRun('Total remboursé : ${formatMoney(totalPaid, cur)} dont ${formatMoney(totalInterest, cur)} d’intérêts.', const CharStyle(size: 10, italic: true))],
        spaceBefore: 6,
        spaceAfter: 6),
  ];
}
