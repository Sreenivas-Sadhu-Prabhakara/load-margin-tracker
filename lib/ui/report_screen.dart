import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/report.dart';
import 'app_scope.dart';
import 'widgets.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  Period _period = Period.thisWeek;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final now = store.now();
    final cur = book.currency;
    final r = buildReport(book, _period.range(now));
    final tot = r.totals;
    final t = Theme.of(context).textTheme;
    String m(int v) => formatMoney(v, cur);
    final lastDay = addDays(r.range.end, -1);

    return Scaffold(
      appBar: AppBar(title: const Text('Does load pay?')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in Period.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: p == _period,
                  onSelected: (_) => setState(() => _period = p),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            r.range.start == lastDay
                ? shortDate(r.range.start)
                : '${shortDate(r.range.start)} – ${shortDate(lastDay)}',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profit from load', style: t.bodyLarge),
                  ProfitText(tot.profitMinor, cur, style: t.headlineMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    children: [
                      Stat(label: 'Loads sold', value: '${tot.count}'),
                      Stat(label: 'Load value', value: m(tot.faceMinor)),
                      Stat(
                        label: 'Cash collected',
                        value: m(tot.collectedMinor),
                      ),
                      Stat(label: 'Commission', value: m(tot.commissionMinor)),
                      Stat(label: 'Markup', value: m(tot.markupMinor)),
                      Stat(
                        label: 'Margin on cash',
                        value: tot.marginBps == null
                            ? '—'
                            : formatBps(tot.marginBps!),
                      ),
                      Stat(
                        label: 'Profit per load',
                        value: tot.profitPerSaleMinor == null
                            ? '—'
                            : m(tot.profitPerSaleMinor!),
                      ),
                    ],
                  ),
                  if (r.topUpDiscountMinor != 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Top-up discounts received in this period: '
                      '${m(r.topUpDiscountMinor)} (for wallets paid by '
                      'discount; already counted in commission above).',
                    ),
                  ],
                  if (r.voidedCount > 0) ...[
                    const SizedBox(height: 8),
                    Text('${r.voidedCount} failed load(s) not counted.'),
                  ],
                ],
              ),
            ),
          ),
          const SectionTitle('By network'),
          if (r.byProduct.isEmpty) const Text('No sales in this period.'),
          for (final l in r.byProduct) _LineTile(line: l, currency: cur),
          const SectionTitle('By denomination'),
          Text(
            'Which load amounts actually earn. Small loads often move the '
            'most and earn the least.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 4),
          if (r.byDenomination.isEmpty) const Text('No sales in this period.'),
          for (final l in r.byDenomination) _LineTile(line: l, currency: cur),
          const SectionTitle('Last 7 days'),
          Bars(
            currency: cur,
            values: [
              for (final (d, v) in dailyProfit(book, now, 7)) (shortDay(d), v),
            ],
          ),
          const SectionTitle('Last 8 weeks'),
          Bars(
            currency: cur,
            values: [
              for (final (d, v) in weeklyProfit(book, now, 8))
                (shortDate(d), v),
            ],
          ),
          const SizedBox(height: 8),
          Text('Weeks start on Monday.', style: t.bodySmall),
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.line, required this.currency});

  final Line line;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final tot = line.totals;
    final per = tot.profitPerSaleMinor;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(line.label),
      subtitle: Text(
        '${tot.count} sold · ${formatMoney(tot.faceMinor, currency)} value'
        '${per == null ? '' : ' · ${formatMoney(per, currency)} per load'}'
        '${tot.marginBps == null ? '' : ' · ${formatBps(tot.marginBps!)}'}',
      ),
      trailing: ProfitText(tot.profitMinor, currency),
    );
  }
}
