import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/float.dart';
import '../domain/margin.dart';
import '../domain/money.dart';
import '../domain/presets.dart';
import 'book_repository.dart';

/// Holds the book on screen and writes every change straight to the phone.
///
/// All arithmetic lives in `lib/domain`; this class decides when to save,
/// stamps the time and hands out ids.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _book = _repository.load();

  final BookRepository _repository;
  final DateTime Function() _clock;

  Book _book;
  Book get book => _book;

  DateTime now() => _clock();

  bool get isPersistent => _repository.isPersistent;

  String? _saveError;

  /// Set when the last write could not be stored.
  String? get saveError => _saveError;

  int _sequence = 0;

  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  /// First run: a starter list of wallets and products for the market.
  Future<void> startWith(Currency currency) =>
      _commit(starterBook(currency).copyWith(shopName: _book.shopName));

  Future<void> setCurrency(Currency c) => _commit(_book.copyWith(currency: c));

  Future<void> setShopName(String name) =>
      _commit(_book.copyWith(shopName: name.trim()));

  /// Adds a wallet when [id] is null, else updates it.
  Future<Wallet?> saveWallet({
    String? id,
    required String name,
    required CommissionMode mode,
    required int lowAlertMinor,
  }) async {
    if (name.trim().isEmpty || lowAlertMinor < 0) return null;
    final wallet = Wallet(
      id: id ?? _newId('w'),
      name: name.trim(),
      mode: mode,
      lowAlertMinor: lowAlertMinor,
    );
    await _commit(_book.withWallet(wallet));
    return wallet;
  }

  /// False when the wallet is still in use.
  Future<bool> deleteWallet(String id) async {
    final next = _book.withoutWallet(id);
    if (next == null) return false;
    await _commit(next);
    return true;
  }

  Future<Product?> saveProduct({
    String? id,
    required String name,
    required String walletId,
    required ProductCategory category,
    required int commissionBps,
    required int markupMinor,
    required List<int> denominations,
  }) async {
    if (name.trim().isEmpty || _book.walletById(walletId) == null) return null;
    if (commissionBps < 0 || commissionBps > fullRateBps) return null;
    final product = Product(
      id: id ?? _newId('p'),
      name: name.trim(),
      walletId: walletId,
      category: category,
      commissionBps: commissionBps,
      markupMinor: markupMinor,
      denominations: denominations,
    );
    await _commit(_book.withProduct(product));
    return product;
  }

  /// False when the product already has sales.
  Future<bool> deleteProduct(String id) async {
    final next = _book.withoutProduct(id);
    if (next == null) return false;
    await _commit(next);
    return true;
  }

  /// Records one sale at today's rate. Returns null if [checkSale] refuses.
  Future<Sale?> logSale({
    required String productId,
    required int? faceMinor,
    required int? priceMinor,
    String note = '',
  }) async {
    final product = _book.productById(productId);
    final wallet = product == null ? null : _book.walletById(product.walletId);
    final problem = checkSale(
      product: product,
      wallet: wallet,
      faceMinor: faceMinor,
      priceMinor: priceMinor,
    );
    if (problem != null) return null;
    final q = quoteSale(
      product: product!,
      wallet: wallet!,
      faceMinor: faceMinor!,
      priceMinor: priceMinor,
    );
    final sale = Sale(
      id: _newId('s'),
      at: now(),
      productId: product.id,
      walletId: wallet.id,
      faceMinor: q.faceMinor,
      priceMinor: q.priceMinor,
      commissionMinor: q.commissionMinor,
      debitMinor: q.debitMinor,
      note: note.trim(),
    );
    await _commit(_book.withSale(sale));
    return sale;
  }

  /// Marks a failed or reversed load, or restores it.
  Future<void> setVoided(String saleId, bool voided) async {
    for (final s in _book.sales) {
      if (s.id == saleId) {
        await _commit(_book.withSale(s.copyWith(voided: voided)));
        return;
      }
    }
  }

  /// Top-up, rebate or correction. Only a correction may be negative. Cash
  /// paid is kept for top-ups only; it may exceed the float bought when the
  /// platform charges a fee.
  Future<WalletMove?> addMove({
    required String walletId,
    required MoveKind kind,
    required int amountMinor,
    int cashMinor = 0,
    String note = '',
  }) async {
    if (_book.walletById(walletId) == null) return null;
    if (amountMinor == 0 || amountMinor.abs() > maxAmountMinor) return null;
    if (kind != MoveKind.adjustment && amountMinor < 0) return null;
    if (cashMinor < 0 || cashMinor > maxAmountMinor) return null;
    final move = WalletMove(
      id: _newId('m'),
      at: now(),
      walletId: walletId,
      kind: kind,
      amountMinor: amountMinor,
      cashMinor: kind == MoveKind.topUp ? cashMinor : 0,
      note: note.trim(),
    );
    await _commit(_book.withMove(move));
    return move;
  }

  /// Makes the book agree with what the wallet app shows. Returns the
  /// correction booked (0 when they already agreed).
  Future<int> reconcile(String walletId, int actualMinor) async {
    final diff = reconcileAdjustment(_book, walletId, actualMinor);
    if (diff == 0) return 0;
    final move = await addMove(
      walletId: walletId,
      kind: MoveKind.adjustment,
      amountMinor: diff,
      note:
          'Matched to wallet app: ${formatMoney(actualMinor, _book.currency)}',
    );
    return move == null ? 0 : diff;
  }

  Future<void> deleteMove(String id) => _commit(_book.withoutMove(id));

  /// Empties the book. There is no other copy; the caller confirms first.
  Future<void> deleteEverything() async {
    await _repository.clear();
    _book = Book.empty;
    notifyListeners();
  }
}
