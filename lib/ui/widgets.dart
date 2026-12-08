import 'package:flutter/material.dart';

import '../domain/money.dart';
import 'theme.dart';

/// A label over a big number.
class Stat extends StatelessWidget {
  const Stat({
    required this.label,
    required this.value,
    this.color,
    this.big = false,
    super.key,
  });

  final String label;
  final String value;
  final Color? color;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: t.bodyMedium),
        Text(
          value,
          style: (big ? t.headlineMedium : t.titleMedium)?.copyWith(
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// A money amount coloured by sign.
class ProfitText extends StatelessWidget {
  const ProfitText(this.minor, this.currency, {this.style, super.key});

  final int minor;
  final Currency currency;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Text(
    formatMoney(minor, currency),
    style: (style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(
      color: AppTheme.profitInk(minor, Theme.of(context).colorScheme),
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// A warning strip that cannot be missed.
class Notice extends StatelessWidget {
  const Notice(this.text, {this.icon = Icons.info_outline, super.key});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: s.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: s.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: s.onTertiaryContainer)),
          ),
        ],
      ),
    );
  }
}

/// A plain text field for an amount. Reading the value is the caller's job
/// ([parseMoney]), so the field never rounds anything.
class MoneyField extends StatelessWidget {
  const MoneyField({
    required this.controller,
    required this.label,
    required this.currency,
    this.onChanged,
    this.helper,
    this.allowNegative = false,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final Currency currency;
  final ValueChanged<String>? onChanged;
  final String? helper;
  final bool allowNegative;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: TextInputType.numberWithOptions(
      decimal: true,
      signed: allowNegative,
    ),
    decoration: InputDecoration(
      labelText: label,
      prefixText: '${currency.symbol} ',
      helperText: helper,
    ),
  );
}

/// Simple bar chart: one labelled bar per value, scaled to the largest.
/// Negative values draw in the loss colour from the same baseline.
class Bars extends StatelessWidget {
  const Bars({required this.values, required this.currency, super.key});

  final List<(String, int)> values;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var peak = 0;
    for (final (_, v) in values) {
      if (v.abs() > peak) peak = v.abs();
    }
    return Column(
      children: [
        for (final (label, v) in values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 72, child: Text(label)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 18,
                        width: peak == 0
                            ? 0
                            : c.maxWidth * (v.abs() / peak).clamp(0.0, 1.0),
                        decoration: BoxDecoration(
                          color: v < 0 ? AppTheme.lossInk : scheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text(
                    formatMoney(v, currency),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String shortDay(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day}';
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

String clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
