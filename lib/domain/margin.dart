/// The arithmetic of one load sale.
///
/// cost       = face − commission
/// profit     = price − cost  (= markup + commission)
/// wallet hit = face − commission  when the wallet pays commission instantly
///            = face               otherwise (rebate later / top-up discount)
library;

import 'book.dart';
import 'money.dart';

class SaleQuote {
  const SaleQuote({
    required this.faceMinor,
    required this.priceMinor,
    required this.commissionMinor,
    required this.debitMinor,
  });

  final int faceMinor;
  final int priceMinor;
  final int commissionMinor;
  final int debitMinor;

  int get markupMinor => priceMinor - faceMinor;
  int get costMinor => faceMinor - commissionMinor;
  int get profitMinor => priceMinor - costMinor;

  /// Profit as a share of the cash collected; null for a free sale.
  int? get marginBps => ratioBps(profitMinor, priceMinor);
}

/// The default selling price: face value plus the product's markup.
int defaultPrice(Product product, int faceMinor) =>
    faceMinor + product.markupMinor;

/// Prices one sale. [priceMinor] defaults to [defaultPrice].
SaleQuote quoteSale({
  required Product product,
  required Wallet wallet,
  required int faceMinor,
  int? priceMinor,
}) {
  final commission = applyRate(faceMinor, product.commissionBps);
  return SaleQuote(
    faceMinor: faceMinor,
    priceMinor: priceMinor ?? defaultPrice(product, faceMinor),
    commissionMinor: commission,
    debitMinor: wallet.mode == CommissionMode.instant
        ? faceMinor - commission
        : faceMinor,
  );
}

/// Why a sale cannot be saved, or null when it can.
String? checkSale({
  required Product? product,
  required Wallet? wallet,
  required int? faceMinor,
  required int? priceMinor,
}) {
  if (product == null) return 'Pick what was sold.';
  if (wallet == null) return 'This product has no wallet. Fix it in Setup.';
  if (faceMinor == null) return 'Enter the load amount.';
  if (faceMinor <= 0) return 'The load amount must be more than zero.';
  if (faceMinor > maxAmountMinor) return 'That load amount is too large.';
  if (priceMinor == null) return 'Enter what the customer paid.';
  if (priceMinor < 0 || priceMinor > maxAmountMinor) {
    return 'That price is not valid.';
  }
  return null;
}
