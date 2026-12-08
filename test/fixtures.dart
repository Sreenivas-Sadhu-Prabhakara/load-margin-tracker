import 'package:load_margin/domain/book.dart';
import 'package:load_margin/domain/margin.dart';
import 'package:load_margin/domain/money.dart';

/// Wednesday 10 June 2026, mid-morning.
final DateTime wed = DateTime(2026, 6, 10, 10, 30);

const Wallet eload = Wallet(id: 'w1', name: 'E-load', lowAlertMinor: 50000);
const Wallet rebateWallet = Wallet(
  id: 'w2',
  name: 'Portal',
  mode: CommissionMode.rebate,
);
const Wallet discountWallet = Wallet(
  id: 'w3',
  name: 'Distributor',
  mode: CommissionMode.topUpDiscount,
);

/// 5% commission, ₱1 markup.
const Product globe = Product(
  id: 'p1',
  name: 'Globe',
  walletId: 'w1',
  commissionBps: 500,
  markupMinor: 100,
  denominations: [1000, 1500, 5000],
);

/// 3% commission, sold at face.
const Product jio = Product(
  id: 'p2',
  name: 'Jio',
  walletId: 'w2',
  commissionBps: 300,
);

const Product dth = Product(
  id: 'p3',
  name: 'DTH',
  walletId: 'w3',
  category: ProductCategory.dth,
  commissionBps: 400,
);

int _seq = 0;

Sale sale(
  Product p,
  Wallet w,
  int face, {
  required DateTime at,
  int? price,
  bool voided = false,
}) {
  final q = quoteSale(
    product: p,
    wallet: w,
    faceMinor: face,
    priceMinor: price,
  );
  _seq++;
  return Sale(
    id: 's$_seq',
    at: at,
    productId: p.id,
    walletId: w.id,
    faceMinor: q.faceMinor,
    priceMinor: q.priceMinor,
    commissionMinor: q.commissionMinor,
    debitMinor: q.debitMinor,
    voided: voided,
  );
}

WalletMove move(
  Wallet w,
  MoveKind kind,
  int amount, {
  required DateTime at,
  int cash = 0,
}) {
  _seq++;
  return WalletMove(
    id: 'm$_seq',
    at: at,
    walletId: w.id,
    kind: kind,
    amountMinor: amount,
    cashMinor: cash,
  );
}

Book baseBook() => const Book(
  currency: Currency.php,
  wallets: [eload, rebateWallet, discountWallet],
  products: [globe, jio, dth],
);
