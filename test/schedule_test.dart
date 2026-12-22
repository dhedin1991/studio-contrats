import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contrats/engine/billing.dart';
import 'package:studio_contrats/engine/model.dart';
import 'package:studio_contrats/engine/schedule.dart';

void main() {
  test('échéance constante : 10 000 € à 6 % sur 12 mois = 860,66 € par mois, prêt soldé', () {
    final rows = buildSchedule(principal: 10000, annualRatePercent: 6, months: 12, firstDate: DateTime(2027, 1, 31));
    expect(rows.length, 12);
    expect(rows.first.payment, closeTo(860.66, 0.01));
    expect(rows.first.interest, closeTo(50.00, 0.001));
    expect(rows.last.balance, 0);
    expect(rows.fold<double>(0, (s, r) => s + r.principal), closeTo(10000, 0.001));
    // fin de mois respectée
    expect(rows[1].date, DateTime(2027, 2, 28));
    expect(rows[2].date, DateTime(2027, 3, 31));
  });

  test('sans intérêts et à capital constant', () {
    final z = buildSchedule(principal: 1200, annualRatePercent: 0, months: 12, firstDate: DateTime(2027, 1, 1));
    expect(z.every((r) => r.payment == 100 && r.interest == 0), isTrue);
    final c = buildSchedule(principal: 1200, annualRatePercent: 12, months: 12, firstDate: DateTime(2027, 1, 1), mode: RepaymentMode.constantPrincipal);
    expect(c.first.principal, 100);
    expect(c.first.interest, 12);
    expect(c.last.balance, 0);
    expect(c.first.payment, greaterThan(c.last.payment));
  });

  test('entrées invalides et blocs insérés', () {
    expect(buildSchedule(principal: 0, annualRatePercent: 5, months: 12, firstDate: DateTime(2027)), isEmpty);
    expect(buildSchedule(principal: 100, annualRatePercent: 5, months: 0, firstDate: DateTime(2027)), isEmpty);
    final rows = buildSchedule(principal: 5000, annualRatePercent: 4, months: 6, firstDate: DateTime(2027, 3, 5));
    final b = scheduleBlocks(rows, currencyByCode('EUR'));
    final t = b.whereType<TableBlock>().single;
    expect(t.rowCount, 7);
    expect(t.headerRow, isTrue);
    expect(t.cells[1][1].first.text, '05/03/2027');
    expect((b.last as Paragraph).text, contains('intérêts'));
  });
}
