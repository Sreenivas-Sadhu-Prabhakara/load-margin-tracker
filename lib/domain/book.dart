/// The load book: what is sold through which wallet, and every peso or rupee
/// that went into or came out of each wallet.
///
/// Immutable values with `with…` methods; the store swaps the whole book on
/// every change. Pure Dart.
library;

import 'money.dart';

/// How a wallet pays the retailer for selling load. Set per wallet because
/// the loading platform, not the telco brand, decides it.
enum CommissionMode {
  /// The wallet is debited face value minus commission at the moment of sale.
  instant('instant', 'Taken off each sale'),

  /// The wallet is debited full face value; commission is credited later
  /// (daily, weekly, monthly) as a rebate.
  rebate('rebate', 'Credited later as a rebate'),

  /// The wallet is debited full face value; the margin came as a discount
  /// when the wallet was topped up (pay 960 cash, get 1,000 of float).
  topUpDiscount('topup', 'Discount when topping up');

  const CommissionMode(this.code, this.label);

  final String code;
  final String label;

  static CommissionMode fromCode(String? code) {
    for (final m in CommissionMode.values) {
      if (m.code == code) return m;
    }
    return CommissionMode.instant;
  }
}

/// What kind of thing a product sells. Labels and grouping only.
enum ProductCategory {
  mobileLoad('mobile', 'Mobile load / recharge'),
  dth('dth', 'DTH / cable top-up'),
  eWalletCashIn('cashin', 'E-wallet cash-in'),
  other('other', 'Other top-up');

  const ProductCategory(this.code, this.label);

  final String code;
  final String label;

  static ProductCategory fromCode(String? code) {
    for (final c in ProductCategory.values) {
      if (c.code == code) return c;
    }
    return ProductCategory.other;
  }
}

/// A loading wallet: a retailer SIM, a multi-network e-load app, a
/// distributor recharge portal or an e-money agent account.
class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    this.mode = CommissionMode.instant,
    this.lowAlertMinor = 0,
  });

  final String id;
  final String name;
  final CommissionMode mode;

  /// Warn when the computed balance falls below this. 0 = no warning.
  final int lowAlertMinor;

  Wallet copyWith({String? name, CommissionMode? mode, int? lowAlertMinor}) =>
      Wallet(
        id: id,
        name: name ?? this.name,
        mode: mode ?? this.mode,
        lowAlertMinor: lowAlertMinor ?? this.lowAlertMinor,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'mode': mode.code,
    'lowAlert': lowAlertMinor,
  };

  static Wallet fromJson(Map<String, Object?> j) => Wallet(
    id: _str(j['id']),
    name: _str(j['name']),
    mode: CommissionMode.fromCode(j['mode'] as String?),
    lowAlertMinor: _int(j['lowAlert']),
  );
}

/// One thing the shop sells: a telco or service, the wallet it is loaded
/// from, the commission rate the retailer terms give, and the flat markup
/// the shop adds on top of face value (0 if it sells at face).
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.walletId,
    this.category = ProductCategory.mobileLoad,
    this.commissionBps = 0,
    this.markupMinor = 0,
    this.denominations = const [],
  });

  final String id;
  final String name;
  final String walletId;
  final ProductCategory category;

  /// Commission on face value, in basis points. Comes from the shop's own
  /// retailer terms; the app never assumes one.
  final int commissionBps;

  /// Added to face value to get the default selling price.
  final int markupMinor;

  /// Quick-pick face values, in minor units.
  final List<int> denominations;

  Product copyWith({
    String? name,
    String? walletId,
    ProductCategory? category,
    int? commissionBps,
    int? markupMinor,
    List<int>? denominations,
  }) => Product(
    id: id,
    name: name ?? this.name,
    walletId: walletId ?? this.walletId,
    category: category ?? this.category,
    commissionBps: commissionBps ?? this.commissionBps,
    markupMinor: markupMinor ?? this.markupMinor,
    denominations: denominations ?? this.denominations,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'wallet': walletId,
    'category': category.code,
    'bps': commissionBps,
    'markup': markupMinor,
    'denoms': denominations,
  };

  static Product fromJson(Map<String, Object?> j) => Product(
    id: _str(j['id']),
    name: _str(j['name']),
    walletId: _str(j['wallet']),
    category: ProductCategory.fromCode(j['category'] as String?),
    commissionBps: _int(j['bps']),
    markupMinor: _int(j['markup']),
    denominations: [
      for (final d in (j['denoms'] as List<Object?>? ?? const []))
        if (d is int && d > 0) d,
    ],
  );
}

/// One load sold. Commission, wallet debit and price are frozen at the time
/// of sale, so changing a rate later never rewrites last week's profit.
class Sale {
  const Sale({
    required this.id,
    required this.at,
    required this.productId,
    required this.walletId,
    required this.faceMinor,
    required this.priceMinor,
    required this.commissionMinor,
    required this.debitMinor,
    this.note = '',
    this.voided = false,
  });

  final String id;
  final DateTime at;
  final String productId;
  final String walletId;

  /// Load value the customer receives.
  final int faceMinor;

  /// Cash the customer paid.
  final int priceMinor;

  /// Commission earned on this sale (whenever it is paid out).
  final int commissionMinor;

  /// What came off the wallet at the moment of sale.
  final int debitMinor;

  /// Number, promo code, anything the shop wants to remember.
  final String note;

  /// A failed or reversed load: kept for the record, counted nowhere.
  final bool voided;

  /// price − face. Negative if the shop sold below face.
  int get markupMinor => priceMinor - faceMinor;

  /// What the load really cost the shop: face less commission.
  int get costMinor => faceMinor - commissionMinor;

  /// What the shop keeps: price − cost = markup + commission.
  int get profitMinor => priceMinor - costMinor;

  Sale copyWith({bool? voided}) => Sale(
    id: id,
    at: at,
    productId: productId,
    walletId: walletId,
    faceMinor: faceMinor,
    priceMinor: priceMinor,
    commissionMinor: commissionMinor,
    debitMinor: debitMinor,
    note: note,
    voided: voided ?? this.voided,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'product': productId,
    'wallet': walletId,
    'face': faceMinor,
    'price': priceMinor,
    'comm': commissionMinor,
    'debit': debitMinor,
    if (note.isNotEmpty) 'note': note,
    if (voided) 'void': true,
  };

  static Sale fromJson(Map<String, Object?> j) => Sale(
    id: _str(j['id']),
    at: DateTime.tryParse(_str(j['at'])) ?? DateTime(1970),
    productId: _str(j['product']),
    walletId: _str(j['wallet']),
    faceMinor: _int(j['face']),
    priceMinor: _int(j['price']),
    commissionMinor: _int(j['comm']),
    debitMinor: _int(j['debit']),
    note: _str(j['note']),
    voided: j['void'] == true,
  );
}

enum MoveKind {
  /// Float bought: [WalletMove.amountMinor] credited, [WalletMove.cashMinor]
  /// paid for it.
  topUp('topup', 'Top-up'),

  /// Commission credited to the wallet by the platform.
  rebate('rebate', 'Rebate received'),

  /// A correction so the book matches the wallet app (or an opening balance).
  adjustment('adjust', 'Correction');

  const MoveKind(this.code, this.label);

  final String code;
  final String label;

  static MoveKind fromCode(String? code) {
    for (final k in MoveKind.values) {
      if (k.code == code) return k;
    }
    return MoveKind.adjustment;
  }
}

/// Money into (or, for a negative correction, out of) a wallet that is not a
/// sale.
class WalletMove {
  const WalletMove({
    required this.id,
    required this.at,
    required this.walletId,
    required this.kind,
    required this.amountMinor,
    this.cashMinor = 0,
    this.note = '',
  });

  final String id;
  final DateTime at;
  final String walletId;
  final MoveKind kind;

  /// Change to the wallet balance. Only a correction may be negative.
  final int amountMinor;

  /// Cash paid out of the till for a top-up. 0 for other kinds.
  final int cashMinor;

  final String note;

  /// For a top-up: float received beyond the cash paid.
  int get discountMinor => kind == MoveKind.topUp ? amountMinor - cashMinor : 0;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'wallet': walletId,
    'kind': kind.code,
    'amount': amountMinor,
    if (cashMinor != 0) 'cash': cashMinor,
    if (note.isNotEmpty) 'note': note,
  };

  static WalletMove fromJson(Map<String, Object?> j) => WalletMove(
    id: _str(j['id']),
    at: DateTime.tryParse(_str(j['at'])) ?? DateTime(1970),
    walletId: _str(j['wallet']),
    kind: MoveKind.fromCode(j['kind'] as String?),
    amountMinor: _int(j['amount']),
    cashMinor: _int(j['cash']),
    note: _str(j['note']),
  );
}

class Book {
  const Book({
    this.currency = Currency.php,
    this.shopName = '',
    this.wallets = const [],
    this.products = const [],
    this.sales = const [],
    this.moves = const [],
  });

  static const Book empty = Book();

  final Currency currency;
  final String shopName;
  final List<Wallet> wallets;
  final List<Product> products;
  final List<Sale> sales;
  final List<WalletMove> moves;

  bool get isSetUp => wallets.isNotEmpty && products.isNotEmpty;

  Wallet? walletById(String id) => _find(wallets, (w) => w.id == id);
  Product? productById(String id) => _find(products, (p) => p.id == id);

  Book copyWith({
    Currency? currency,
    String? shopName,
    List<Wallet>? wallets,
    List<Product>? products,
    List<Sale>? sales,
    List<WalletMove>? moves,
  }) => Book(
    currency: currency ?? this.currency,
    shopName: shopName ?? this.shopName,
    wallets: wallets ?? this.wallets,
    products: products ?? this.products,
    sales: sales ?? this.sales,
    moves: moves ?? this.moves,
  );

  Book withWallet(Wallet w) => copyWith(wallets: _upsert(wallets, w, w.id));
  Book withProduct(Product p) => copyWith(products: _upsert(products, p, p.id));
  Book withSale(Sale s) => copyWith(sales: _upsert(sales, s, s.id));
  Book withMove(WalletMove m) => copyWith(moves: _upsert(moves, m, m.id));

  Book withoutMove(String id) => copyWith(
    moves: [
      for (final m in moves)
        if (m.id != id) m,
    ],
  );

  /// A product with sales on record cannot be removed — the report would
  /// lose its name. Returns null in that case.
  Book? withoutProduct(String id) {
    if (sales.any((s) => s.productId == id)) return null;
    return copyWith(
      products: [
        for (final p in products)
          if (p.id != id) p,
      ],
    );
  }

  /// A wallet still used by a product, a sale or a move cannot be removed.
  Book? withoutWallet(String id) {
    if (products.any((p) => p.walletId == id) ||
        sales.any((s) => s.walletId == id) ||
        moves.any((m) => m.walletId == id)) {
      return null;
    }
    return copyWith(
      wallets: [
        for (final w in wallets)
          if (w.id != id) w,
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'currency': currency.code,
    'shop': shopName,
    'wallets': [for (final w in wallets) w.toJson()],
    'products': [for (final p in products) p.toJson()],
    'sales': [for (final s in sales) s.toJson()],
    'moves': [for (final m in moves) m.toJson()],
  };

  /// Throws [FormatException] for anything that is not a book.
  static Book fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('not a load book');
    }
    List<T> list<T>(String key, T Function(Map<String, Object?>) read) => [
      for (final e in (json[key] as List<Object?>? ?? const []))
        if (e is Map<String, Object?>) read(e),
    ];
    try {
      return Book(
        currency: Currency.fromCode(json['currency'] as String?),
        shopName: _str(json['shop']),
        wallets: list('wallets', Wallet.fromJson),
        products: list('products', Product.fromJson),
        sales: list('sales', Sale.fromJson),
        moves: list('moves', WalletMove.fromJson),
      );
    } on TypeError {
      throw const FormatException('not a load book');
    }
  }
}

T? _find<T>(List<T> items, bool Function(T) test) {
  for (final i in items) {
    if (test(i)) return i;
  }
  return null;
}

List<T> _upsert<T>(List<T> items, T item, String id) {
  final out = <T>[];
  var replaced = false;
  for (final i in items) {
    if (_idOf(i) == id) {
      out.add(item);
      replaced = true;
    } else {
      out.add(i);
    }
  }
  if (!replaced) out.add(item);
  return out;
}

String _idOf(Object? o) => switch (o) {
  Wallet w => w.id,
  Product p => p.id,
  Sale s => s.id,
  WalletMove m => m.id,
  _ => '',
};

String _str(Object? v) => v is String ? v : '';
int _int(Object? v) => v is int ? v : 0;
