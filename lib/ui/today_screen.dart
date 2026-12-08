import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/float.dart';
import '../domain/money.dart';
import '../domain/presets.dart';
import '../domain/report.dart';
import 'app_scope.dart';
import 'sale_sheet.dart';
import 'widgets.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final now = store.now();
    final cur = book.currency;
    final today = totalsFor(book, dayOf(now));
    final week = totalsFor(book, weekOf(now));
    final unrated = productsWithoutRate(book);
    final low = [
      for (final f in allFloat(book, now))
        if (f.isLow) f,
    ];
    final recent = [...book.sales]..sort((a, b) => b.at.compareTo(a.at));
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(book.shopName.isEmpty ? 'Load Margin' : book.shopName),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSaleSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Log a sale'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (!store.isPersistent)
            const Notice(
              'This phone gave the app no storage. Sales are counted but '
              'not kept.',
              icon: Icons.warning_amber,
            ),
          if (store.saveError != null)
            Notice(store.saveError!, icon: Icons.warning_amber),
          if (unrated.isNotEmpty)
            Notice(
              'No commission rate yet for ${unrated.map((p) => p.name).join(', ')}. '
              'Profit shows markup only until you set it in Setup.',
            ),
          for (final f in low)
            Notice(
              '${f.wallet.name} is low: ${formatMoney(f.balanceMinor, cur)} '
              'left. Top up in Float.',
              icon: Icons.battery_alert,
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profit from load today', style: t.bodyLarge),
                  ProfitText(today.profitMinor, cur, style: t.headlineMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    children: [
                      Stat(label: 'Loads sold', value: '${today.count}'),
                      Stat(
                        label: 'Load value',
                        value: formatMoney(today.faceMinor, cur),
                      ),
                      Stat(
                        label: 'Commission',
                        value: formatMoney(today.commissionMinor, cur),
                      ),
                      Stat(
                        label: 'Markup',
                        value: formatMoney(today.markupMinor, cur),
                      ),
                      Stat(
                        label: 'Margin on cash',
                        value: today.marginBps == null
                            ? '—'
                            : formatBps(today.marginBps!),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'This week (${week.count} load${week.count == 1 ? '' : 's'})',
                          style: t.bodyLarge,
                        ),
                      ),
                      ProfitText(week.profitMinor, cur),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SectionTitle('Recent sales'),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('No sales yet. Tap "Log a sale" after each load.'),
            ),
          for (final s in recent.take(40)) _SaleTile(sale: s, book: book),
        ],
      ),
    );
  }
}

class _SaleTile extends StatelessWidget {
  const _SaleTile({required this.sale, required this.book});

  final Sale sale;
  final Book book;

  @override
  Widget build(BuildContext context) {
    final cur = book.currency;
    final name = book.productById(sale.productId)?.name ?? 'Removed product';
    final when = '${shortDate(sale.at)} ${clock(sale.at)}';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(
        '$name ${formatMoney(sale.faceMinor, cur)}',
        style: sale.voided
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Text(
        sale.voided
            ? '$when · failed / reversed'
            : '$when · paid ${formatMoney(sale.priceMinor, cur)}'
                  '${sale.note.isEmpty ? '' : ' · ${sale.note}'}',
      ),
      trailing: sale.voided
          ? const Text('void')
          : ProfitText(sale.profitMinor, cur),
      onTap: () => _confirmVoid(context),
    );
  }

  Future<void> _confirmVoid(BuildContext context) async {
    final store = BookScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(sale.voided ? 'Restore this sale?' : 'Mark as failed?'),
        content: Text(
          sale.voided
              ? 'It will count again in profit and in the wallet float.'
              : 'Use this when the load did not go through and the wallet '
                    'was refunded. It stays in the list but counts nowhere.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(sale.voided ? 'Restore' : 'Mark failed'),
          ),
        ],
      ),
    );
    if (yes == true) await store.setVoided(sale.id, !sale.voided);
  }
}
