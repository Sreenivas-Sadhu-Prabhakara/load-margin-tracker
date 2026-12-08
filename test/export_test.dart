import 'package:flutter_test/flutter_test.dart';
import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/export.dart';

import 'fixtures.dart';

void main() {
  test('sales CSV: header, oldest first, decimals, status', () {
    final b = baseBook()
        .withSale(sale(globe, eload, 1500, at: wed))
        .withSale(
          sale(
            jio,
            rebateWallet,
            19900,
            at: DateTime(2026, 6, 9, 8, 5),
            voided: true,
          ),
        );
    final lines = salesCsv(b).trim().split('\n');
    expect(
      lines.first,
      'date,product,wallet,face,price,commission,markup,profit,wallet_debit,status,note',
    );
    expect(
      lines[1],
      '2026-06-09 08:05,Jio,Portal,199.00,199.00,5.97,0.00,5.97,199.00,void,',
    );
    expect(
      lines[2],
      '2026-06-10 10:30,Globe,E-load,15.00,16.00,0.75,1.00,1.75,14.25,ok,',
    );
  });

  test('text is quoted and formula-proofed; numbers keep their minus', () {
    final weird = globe.copyWith(name: '=HYPERLINK("x")');
    final b = baseBook()
        .withProduct(weird)
        .withSale(sale(weird, eload, 1000, at: wed, price: 900));
    final row = salesCsv(b).trim().split('\n')[1];
    expect(row, contains('"\'=HYPERLINK(""x"")"'));
    expect(row, contains(',-1.00,')); // markup below face
  });

  test('wallet CSV', () {
    final b = baseBook()
        .withMove(
          move(discountWallet, MoveKind.topUp, 100000, at: wed, cash: 96000),
        )
        .withMove(move(eload, MoveKind.adjustment, -500, at: wed));
    final lines = movesCsv(b).trim().split('\n');
    expect(lines.first, 'date,wallet,kind,amount,cash_paid,note');
    expect(lines[1], '2026-06-10 10:30,Distributor,Top-up,1000.00,960.00,');
    expect(lines[2], '2026-06-10 10:30,E-load,Correction,-5.00,0.00,');
  });
}
