/// Starter set-ups so a new shop is not faced with an empty form.
///
/// Every commission rate starts at 0%: rates come from each shop's own
/// retailer or distributor terms and change often, so the app does not
/// guess one. The home screen nags until each product has a rate.
library;

import 'book.dart';
import 'money.dart';

int _units(int major) => major * Currency.minorUnitsPerMajor;

Book starterBook(Currency currency) {
  switch (currency) {
    case Currency.php:
      const eload = Wallet(id: 'w-eload', name: 'E-load wallet');
      const gcash = Wallet(id: 'w-gcash', name: 'GCash store account');
      final faces = [
        for (final p in [10, 15, 20, 30, 50, 100]) _units(p),
      ];
      return Book(
        currency: currency,
        wallets: const [eload, gcash],
        products: [
          for (final (id, name) in const [
            ('p-globe', 'Globe / TM'),
            ('p-smart', 'Smart / TNT'),
            ('p-dito', 'DITO'),
          ])
            Product(
              id: id,
              name: name,
              walletId: eload.id,
              denominations: faces,
            ),
          Product(
            id: 'p-cashin',
            name: 'GCash cash-in',
            walletId: gcash.id,
            category: ProductCategory.eWalletCashIn,
            denominations: [
              for (final p in [100, 500, 1000]) _units(p),
            ],
          ),
        ],
      );
    case Currency.inr:
      const app = Wallet(id: 'w-recharge', name: 'Recharge app wallet');
      // Plan prices change too often to preset; the sale screen learns the
      // ones this shop actually sells.
      return Book(
        currency: currency,
        wallets: const [app],
        products: [
          for (final (id, name) in const [
            ('p-jio', 'Jio'),
            ('p-airtel', 'Airtel'),
            ('p-vi', 'Vi'),
            ('p-bsnl', 'BSNL'),
          ])
            Product(id: id, name: name, walletId: app.id),
          Product(
            id: 'p-dth',
            name: 'DTH top-up',
            walletId: app.id,
            category: ProductCategory.dth,
          ),
        ],
      );
  }
}

/// Face values to offer as one-tap chips for [productId]: the product's own
/// list first, then the shop's most-sold amounts, at most [limit].
List<int> suggestedFaces(Book book, String productId, {int limit = 8}) {
  final product = book.productById(productId);
  final out = <int>[...?product?.denominations];
  final counts = <int, int>{};
  for (final s in book.sales) {
    if (s.productId == productId && !s.voided) {
      counts[s.faceMinor] = (counts[s.faceMinor] ?? 0) + 1;
    }
  }
  final byUse = counts.keys.toList()
    ..sort((a, b) {
      final c = counts[b]!.compareTo(counts[a]!);
      return c != 0 ? c : a.compareTo(b);
    });
  for (final f in byUse) {
    if (!out.contains(f)) out.add(f);
  }
  final picked = out.take(limit).toList()..sort();
  return picked;
}

/// Products whose commission rate is still unset.
List<Product> productsWithoutRate(Book book) => [
  for (final p in book.products)
    if (p.commissionBps == 0) p,
];
