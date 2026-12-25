import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../../data/export_service.dart';
import '../../domain/category.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/swipe_actions.dart';

/// Professional Reports (v2.8.0): date-range filter (presets + custom),
/// animated 3D summary cards, donut + category bars, income-vs-expense
/// bars, daily trend line, top expenses, wallet split, insights and
/// PDF/CSV export — all theme-aware.
class ReportsScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback? onMenu;
  const ReportsScreen({super.key, required this.state, this.onMenu});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateRangeSelection _range = DateRangeSelection.month;
  AppState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    final now = state.now;
    final txns =
        state.txns.where((t) => _range.contains(t.date, now)).toList();
    final income = Calculations.totalIncome(txns);
    final expense = Calculations.totalExpense(txns);
    final saved = income - expense;
    final byCategory = Calculations.expenseByCategory(txns);
    final sortedCats = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topExpenses = txns.where((t) => t.type == TxnType.expense).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));
    final range = _range.range(now);
    final days = range == null
        ? 30
        : range.end.difference(range.start).inDays + 1;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: MenuButton(onPressed: widget.onMenu),
        title: Text(state.t('reports')),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
            onPressed: () async {
              try {
                await ExportService.sharePdf(
                    txns, _range.label(now), state.currency.symbol);
              } catch (e) {
                if (context.mounted) showErrorSnackBar(context, e);
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Export CSV',
            onPressed: () async {
              try {
                await ExportService.shareCsv(txns);
              } catch (e) {
                if (context.mounted) showErrorSnackBar(context, e);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, bottomClearance(context, tabBar: true)),
        children: [
          DateRangeFilter(
            value: _range,
            now: now,
            onChanged: (v) => setState(() => _range = v),
          ),
          const SizedBox(height: 16),
          if (txns.isEmpty)
            const EmptyState(
                icon: Icons.bar_chart,
                title: 'No data in this range',
                subtitle: 'Try another date range or add transactions.')
          else ...[
            Appear(child: _heroCard(context, income, expense, saved)),
            const SizedBox(height: 12),
            Appear(
              index: 1,
              child: Row(children: [
                _stat(context, Icons.arrow_downward, 'Income',
                    state.money(income), Colors.green),
                const SizedBox(width: 10),
                _stat(context, Icons.arrow_upward, 'Expense',
                    state.money(expense), scheme.error),
                const SizedBox(width: 10),
                _stat(
                    context,
                    Icons.savings_outlined,
                    'Saved',
                    state.money(saved),
                    saved >= 0 ? scheme.primary : scheme.error),
              ]),
            ),
            const SizedBox(height: 12),
            Appear(
              index: 2,
              child: Row(children: [
                _stat(context, Icons.calendar_today_outlined, 'Avg / day',
                    state.money(days == 0 ? 0 : expense / days),
                    scheme.secondary),
                const SizedBox(width: 10),
                _stat(
                    context,
                    Icons.percent,
                    'Savings rate',
                    income == 0
                        ? '—'
                        : '${(saved / income * 100).toStringAsFixed(0)}%',
                    scheme.tertiary),
                const SizedBox(width: 10),
                _stat(context, Icons.receipt_long_outlined, 'Entries',
                    '${txns.length}', scheme.primary),
              ]),
            ),
            if (sortedCats.isNotEmpty) ...[
              const SizedBox(height: 20),
              _title(context, 'Expense by category'),
              Appear(index: 3, child: _donutCard(context, sortedCats, expense)),
              const SizedBox(height: 12),
              Appear(
                  index: 4, child: _categoryBars(context, sortedCats, expense)),
            ],
            const SizedBox(height: 20),
            _title(context, 'Income vs expense — last 6 months'),
            Appear(index: 5, child: _incomeExpenseBars(context)),
            const SizedBox(height: 20),
            _title(context, 'Daily expense trend'),
            Appear(index: 6, child: _trendCard(context, txns, range, now)),
            if (topExpenses.isNotEmpty) ...[
              const SizedBox(height: 20),
              _title(context, 'Top expenses'),
              Appear(
                index: 7,
                child: Card(
                  child: Column(children: [
                    for (final t in topExpenses.take(5))
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              categoryInfo(t.category).color.withValues(alpha: .15),
                          child: Icon(categoryInfo(t.category).icon,
                              color: categoryInfo(t.category).color),
                        ),
                        title: Text(t.payee.isEmpty ? t.category : t.payee),
                        subtitle: Text(
                            '${DateFormat('dd MMM yyyy').format(t.date)} • ${t.wallet}'),
                        trailing: Text('-${state.money(t.amount)}',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: scheme.error)),
                      ),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 20),
            _title(context, 'Wallet split'),
            Appear(index: 8, child: _walletCard(context, txns)),
            const SizedBox(height: 20),
            _title(context, 'Insights'),
            Appear(
                index: 9,
                child: _insights(context, sortedCats, expense, income, saved,
                    topExpenses)),
          ],
        ],
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _heroCard(
      BuildContext context, double income, double expense, double saved) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.secondary],
        ),
        boxShadow: [
          BoxShadow(
              color: scheme.primary.withValues(alpha: .45),
              blurRadius: 26,
              offset: const Offset(0, 14)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_range.label(state.now),
            style: TextStyle(color: scheme.onPrimary.withValues(alpha: .85))),
        const SizedBox(height: 6),
        Text(saved >= 0 ? 'You saved' : 'You overspent',
            style: TextStyle(color: scheme.onPrimary)),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: saved),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (c, v, _) => Text(state.money(v),
              style: Theme.of(c).textTheme.headlineMedium?.copyWith(
                  color: scheme.onPrimary, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: TweenAnimationBuilder<double>(
            tween: Tween(
                begin: 0,
                end: income + expense == 0
                    ? 0
                    : expense / (income + expense)),
            duration: const Duration(milliseconds: 900),
            builder: (c, v, _) => LinearProgressIndicator(
              value: v.clamp(0, 1),
              minHeight: 10,
              backgroundColor: scheme.onPrimary.withValues(alpha: .30),
              color: scheme.onPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
            'Expense is ${income + expense == 0 ? 0 : (expense / (income + expense) * 100).toStringAsFixed(0)}% of money flow',
            style: TextStyle(
                color: scheme.onPrimary.withValues(alpha: .85), fontSize: 12)),
      ]),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String label,
      String value, Color color) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
                color: color.withValues(alpha: .18),
                blurRadius: 14,
                offset: const Offset(0, 6)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }

  Widget _donutCard(BuildContext context,
      List<MapEntry<String, double>> cats, double total) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 230,
          child: Stack(alignment: Alignment.center, children: [
            PieChart(PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 62,
              startDegreeOffset: -90,
              sections: [
                for (final e in cats)
                  PieChartSectionData(
                    value: e.value,
                    title:
                        '${total == 0 ? 0 : (e.value / total * 100).toStringAsFixed(0)}%',
                    radius: 66,
                    color: categoryInfo(e.key).color,
                    titleStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
              ],
            )),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Total expense',
                  style: Theme.of(context).textTheme.bodySmall),
              Text(state.money(total),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _categoryBars(BuildContext context,
      List<MapEntry<String, double>> cats, double total) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          for (var i = 0; i < cats.length; i++) ...[
            Row(children: [
              Icon(categoryInfo(cats[i].key).icon,
                  color: categoryInfo(cats[i].key).color, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(cats[i].key)),
              Text(state.money(cats[i].value),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              Text(
                  '${total == 0 ? 0 : (cats[i].value / total * 100).toStringAsFixed(0)}%',
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                    begin: 0,
                    end: total == 0 ? 0 : cats[i].value / total),
                duration: Duration(milliseconds: 600 + i * 90),
                curve: Curves.easeOutCubic,
                builder: (c, v, _) => LinearProgressIndicator(
                  value: v.clamp(0, 1),
                  minHeight: 9,
                  color: categoryInfo(cats[i].key).color,
                  backgroundColor:
                      categoryInfo(cats[i].key).color.withValues(alpha: .15),
                ),
              ),
            ),
            if (i != cats.length - 1) const SizedBox(height: 14),
          ],
        ]),
      ),
    );
  }

  Widget _incomeExpenseBars(BuildContext context) {
    final now = state.now;
    final months = List.generate(
        6, (i) => DateTime(now.year, now.month - (5 - i)));
    final incomes = [
      for (final m in months)
        Calculations.totalIncome(
            Calculations.inMonth(state.txns, m.year, m.month))
    ];
    final expenses = [
      for (final m in months)
        Calculations.totalExpense(
            Calculations.inMonth(state.txns, m.year, m.month))
    ];
    final maxY = [...incomes, ...expenses].fold(0.0, math.max);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 16, 12),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _legend(Colors.green, 'Income'),
            const SizedBox(width: 20),
            _legend(scheme.error, 'Expense'),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            height: 200,
            child: BarChart(BarChartData(
              maxY: maxY == 0 ? 100 : maxY * 1.2,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(
                    color: scheme.outlineVariant.withValues(alpha: .5),
                    strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child:
                          Text(DateFormat('MMM').format(months[value.toInt()])),
                    ),
                  ),
                ),
              ),
              barGroups: List.generate(
                6,
                (i) => BarChartGroupData(x: i, barsSpace: 4, barRods: [
                  BarChartRodData(
                      toY: incomes[i],
                      width: 11,
                      borderRadius: BorderRadius.circular(5),
                      color: Colors.green),
                  BarChartRodData(
                      toY: expenses[i],
                      width: 11,
                      borderRadius: BorderRadius.circular(5),
                      color: scheme.error),
                ]),
              ),
            )),
          ),
        ]),
      ),
    );
  }

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label),
        ],
      );

  Widget _trendCard(BuildContext context, List<Txn> txns,
      DateTimeRange? range, DateTime now) {
    final start = range?.start ??
        (txns.isEmpty
            ? now
            : txns.map((t) => t.date).reduce((a, b) => a.isBefore(b) ? a : b));
    final end = range?.end ?? now;
    final totalDays = math.max(1, end.difference(start).inDays + 1);
    // Bucket into at most 14 points so the line stays readable.
    final bucketDays = (totalDays / 14).ceil();
    final points = <FlSpot>[];
    for (var i = 0; i * bucketDays < totalDays; i++) {
      final from = start.add(Duration(days: i * bucketDays));
      final to = from.add(Duration(days: bucketDays));
      final sum = txns
          .where((t) =>
              t.type == TxnType.expense &&
              !t.date.isBefore(from) &&
              t.date.isBefore(to))
          .fold(0.0, (s, t) => s + t.amount);
      points.add(FlSpot(i.toDouble(), sum));
    }
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 20, 16, 12),
        child: SizedBox(
          height: 190,
          child: LineChart(LineChartData(
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(
                  color: scheme.outlineVariant.withValues(alpha: .5),
                  strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: math.max(1, points.length / 4).toDouble(),
                  getTitlesWidget: (value, meta) {
                    final d =
                        start.add(Duration(days: value.toInt() * bucketDays));
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(DateFormat('dd MMM').format(d),
                          style: const TextStyle(fontSize: 10)),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: points,
                isCurved: true,
                curveSmoothness: 0.35,
                barWidth: 3.5,
                color: scheme.primary,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      scheme.primary.withValues(alpha: .38),
                      scheme.primary.withValues(alpha: .02),
                    ],
                  ),
                ),
              ),
            ],
          )),
        ),
      ),
    );
  }

  Widget _walletCard(BuildContext context, List<Txn> txns) {
    final byWallet = <String, double>{};
    for (final t in txns.where((t) => t.type == TxnType.expense)) {
      byWallet[t.wallet] = (byWallet[t.wallet] ?? 0) + t.amount;
    }
    if (byWallet.isEmpty) {
      return const Card(
          child: ListTile(title: Text('No wallet expenses in this range.')));
    }
    final entries = byWallet.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Card(
      child: Column(children: [
        for (final e in entries)
          ListTile(
            leading: Icon(Icons.account_balance_wallet_outlined,
                color: Theme.of(context).colorScheme.primary),
            title: Text(e.key),
            trailing: Text(state.money(e.value),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
      ]),
    );
  }

  Widget _insights(
      BuildContext context,
      List<MapEntry<String, double>> cats,
      double expense,
      double income,
      double saved,
      List<Txn> topExpenses) {
    final scheme = Theme.of(context).colorScheme;
    final lines = <(IconData, String)>[
      if (cats.isNotEmpty)
        (
          Icons.pie_chart_outline,
          'Biggest category: ${cats.first.key} — ${state.money(cats.first.value)} (${expense == 0 ? 0 : (cats.first.value / expense * 100).toStringAsFixed(0)}% of expense)'
        ),
      if (topExpenses.isNotEmpty)
        (
          Icons.arrow_upward,
          'Biggest single expense: ${state.money(topExpenses.first.amount)} (${topExpenses.first.category})'
        ),
      (
        saved >= 0 ? Icons.trending_up : Icons.trending_down,
        saved >= 0
            ? 'You saved ${state.money(saved)} in this range. Keep it up!'
            : 'Expense is ${state.money(-saved)} more than income in this range.'
      ),
      if (income > 0)
        (
          Icons.percent,
          'Savings rate ${(saved / income * 100).toStringAsFixed(0)}% of income'
        ),
    ];
    return Card(
      child: Column(children: [
        for (final line in lines)
          ListTile(
            leading: Icon(line.$1, color: scheme.primary),
            title: Text(line.$2),
          ),
      ]),
    );
  }
}
