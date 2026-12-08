/// Wallet float: what each loading wallet should hold right now, worked out
/// from the book, and how long it will last.
library;

import 'book.dart';
import 'report.dart';

class FloatStatus {
  const FloatStatus({
    required this.wallet,
    required this.balanceMinor,
    required this.pendingRebateMinor,
    required this.avgDailyDebitMinor,
  });

  final Wallet wallet;

  /// Credits (top-ups, rebates, corrections) minus debits of live sales.
  final int balanceMinor;

  /// Rebate-mode wallets: commission earned but not yet credited. 0 otherwise.
  final int pendingRebateMinor;

  /// Average float used per day over the last 7 days, today included.
  final int avgDailyDebitMinor;

  bool get isLow =>
      wallet.lowAlertMinor > 0 && balanceMinor < wallet.lowAlertMinor;

  /// Whole days the balance lasts at the recent pace; null when nothing was
  /// sold through this wallet in the last week.
  int? get daysLeft {
    if (avgDailyDebitMinor <= 0) return null;
    if (balanceMinor <= 0) return 0;
    return balanceMinor ~/ avgDailyDebitMinor;
  }
}

/// The balance the book says [walletId] holds.
int walletBalance(Book book, String walletId) {
  var balance = 0;
  for (final m in book.moves) {
    if (m.walletId == walletId) balance += m.amountMinor;
  }
  for (final s in book.sales) {
    if (s.walletId == walletId && !s.voided) balance -= s.debitMinor;
  }
  return balance;
}

/// Commission earned through a rebate-mode wallet that has not yet arrived.
int pendingRebate(Book book, String walletId) {
  final wallet = book.walletById(walletId);
  if (wallet == null || wallet.mode != CommissionMode.rebate) return 0;
  var pending = 0;
  for (final s in book.sales) {
    if (s.walletId == walletId && !s.voided) pending += s.commissionMinor;
  }
  for (final m in book.moves) {
    if (m.walletId == walletId && m.kind == MoveKind.rebate) {
      pending -= m.amountMinor;
    }
  }
  return pending;
}

FloatStatus floatStatus(Book book, Wallet wallet, DateTime now) {
  final range = lastNDays(now, 7);
  var used = 0;
  for (final s in book.sales) {
    if (s.walletId == wallet.id && !s.voided && range.contains(s.at)) {
      used += s.debitMinor;
    }
  }
  return FloatStatus(
    wallet: wallet,
    balanceMinor: walletBalance(book, wallet.id),
    pendingRebateMinor: pendingRebate(book, wallet.id),
    avgDailyDebitMinor: used ~/ 7,
  );
}

List<FloatStatus> allFloat(Book book, DateTime now) => [
  for (final w in book.wallets) floatStatus(book, w, now),
];

/// The correction that makes the book agree with the balance the wallet app
/// actually shows. 0 means they already agree.
int reconcileAdjustment(Book book, String walletId, int actualMinor) =>
    actualMinor - walletBalance(book, walletId);
