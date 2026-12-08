import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/float.dart';
import '../domain/margin.dart';
import '../domain/money.dart';
import '../domain/presets.dart';
import 'app_scope.dart';
import 'widgets.dart';

Future<void> showSaleSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const SaleSheet(),
);

/// Log one load: what, how much, what the customer paid. The profit and the
/// wallet balance after the sale update as you type.
class SaleSheet extends StatefulWidget {
  const SaleSheet({super.key});

  @override
  State<SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends State<SaleSheet> {
  final _face = TextEditingController();
  final _price = TextEditingController();
  final _note = TextEditingController();
  String? _productId;

  /// Once the shopkeeper types a price, stop overwriting it from face value.
  bool _priceEdited = false;
  bool _saving = false;

  @override
  void dispose() {
    _face.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  void _syncPrice(Product? product) {
    if (_priceEdited || product == null) return;
    final face = parseMoney(_face.text);
    _price.text = face == null
        ? ''
        : minorToInputString(defaultPrice(product, face));
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final cur = book.currency;
    _productId ??= book.products.isEmpty ? null : book.products.first.id;
    final product = _productId == null ? null : book.productById(_productId!);
    final wallet = product == null ? null : book.walletById(product.walletId);
    final face = parseMoney(_face.text);
    final price = parseMoney(_price.text);
    final problem = checkSale(
      product: product,
      wallet: wallet,
      faceMinor: face,
      priceMinor: price,
    );
    final quote = problem == null
        ? quoteSale(
            product: product!,
            wallet: wallet!,
            faceMinor: face!,
            priceMinor: price,
          )
        : null;
    final t = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text('Log a sale', style: t.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in book.products)
                ChoiceChip(
                  label: Text(p.name),
                  selected: p.id == _productId,
                  onSelected: (_) => setState(() {
                    _productId = p.id;
                    _syncPrice(p);
                  }),
                ),
            ],
          ),
          if (product != null) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in suggestedFaces(book, product.id))
                  ActionChip(
                    label: Text(formatMoney(f, cur)),
                    onPressed: () => setState(() {
                      _face.text = minorToInputString(f);
                      _syncPrice(product);
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          MoneyField(
            key: const Key('face'),
            controller: _face,
            label: 'Load amount (face value)',
            currency: cur,
            onChanged: (_) => setState(() => _syncPrice(product)),
          ),
          const SizedBox(height: 12),
          MoneyField(
            key: const Key('price'),
            controller: _price,
            label: 'Customer paid',
            currency: cur,
            helper: product == null || product.markupMinor == 0
                ? null
                : 'Face value + ${formatMoney(product.markupMinor, cur)} markup',
            onChanged: (_) => setState(() => _priceEdited = true),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
              labelText: 'Note (optional) — number, promo',
            ),
          ),
          const SizedBox(height: 16),
          if (quote != null)
            _QuoteView(
              quote: quote,
              currency: cur,
              walletName: wallet!.name,
              balanceAfter: walletBalance(book, wallet.id) - quote.debitMinor,
              mode: wallet.mode,
            )
          else if (_face.text.isNotEmpty || _price.text.isNotEmpty)
            Text(
              problem!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: quote == null || _saving
                ? null
                : () async {
                    setState(() => _saving = true);
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    final sale = await store.logSale(
                      productId: product!.id,
                      faceMinor: face,
                      priceMinor: price,
                      note: _note.text,
                    );
                    navigator.pop();
                    if (sale != null) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Saved. Profit ${formatMoney(sale.profitMinor, cur)}',
                          ),
                        ),
                      );
                    }
                  },
            child: const Text('Save sale'),
          ),
        ],
      ),
    );
  }
}

class _QuoteView extends StatelessWidget {
  const _QuoteView({
    required this.quote,
    required this.currency,
    required this.walletName,
    required this.balanceAfter,
    required this.mode,
  });

  final SaleQuote quote;
  final Currency currency;
  final String walletName;
  final int balanceAfter;
  final CommissionMode mode;

  @override
  Widget build(BuildContext context) {
    String m(int v) => formatMoney(v, currency);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Profit on this load')),
              ProfitText(quote.profitMinor, currency),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Commission ${m(quote.commissionMinor)} + markup '
            '${m(quote.markupMinor)}'
            '${quote.marginBps == null ? '' : ' · ${formatBps(quote.marginBps!)} of cash'}',
          ),
          Text(
            '$walletName: −${m(quote.debitMinor)} → ${m(balanceAfter)} left'
            '${mode == CommissionMode.rebate ? ' (commission credited later)' : ''}',
            style: balanceAfter < 0 ? TextStyle(color: scheme.error) : null,
          ),
        ],
      ),
    );
  }
}
