/// Plain CSV of every sale and wallet movement, for a spreadsheet or an
/// accountant. Amounts as `123.45` decimals.
library;

import 'book.dart';
import 'money.dart';

/// A free-text cell. A leading = + - @ would make a spreadsheet run it as a
/// formula, so it gets a quote mark first. Numbers skip this.
String _text(String v) {
  if (v.isNotEmpty && '=+-@'.contains(v[0])) v = "'$v";
  if (v.contains(RegExp('[",\n\r]'))) return '"${v.replaceAll('"', '""')}"';
  return v;
}

String _row(List<String> cells) => cells.join(',');

String _stamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

/// Sales, oldest first.
String salesCsv(Book book) {
  final sales = [...book.sales]..sort((a, b) => a.at.compareTo(b.at));
  final lines = <String>[
    _row([
      'date',
      'product',
      'wallet',
      'face',
      'price',
      'commission',
      'markup',
      'profit',
      'wallet_debit',
      'status',
      'note',
    ]),
    for (final s in sales)
      _row([
        _stamp(s.at),
        _text(book.productById(s.productId)?.name ?? s.productId),
        _text(book.walletById(s.walletId)?.name ?? s.walletId),
        minorToDecimalString(s.faceMinor),
        minorToDecimalString(s.priceMinor),
        minorToDecimalString(s.commissionMinor),
        minorToDecimalString(s.markupMinor),
        minorToDecimalString(s.profitMinor),
        minorToDecimalString(s.debitMinor),
        s.voided ? 'void' : 'ok',
        _text(s.note),
      ]),
  ];
  return '${lines.join('\n')}\n';
}

/// Top-ups, rebates and corrections, oldest first.
String movesCsv(Book book) {
  final moves = [...book.moves]..sort((a, b) => a.at.compareTo(b.at));
  final lines = <String>[
    _row(['date', 'wallet', 'kind', 'amount', 'cash_paid', 'note']),
    for (final m in moves)
      _row([
        _stamp(m.at),
        _text(book.walletById(m.walletId)?.name ?? m.walletId),
        _text(m.kind.label),
        minorToDecimalString(m.amountMinor),
        minorToDecimalString(m.cashMinor),
        _text(m.note),
      ]),
  ];
  return '${lines.join('\n')}\n';
}
