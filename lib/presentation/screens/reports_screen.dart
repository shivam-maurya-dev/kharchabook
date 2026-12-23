import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../../data/export_service.dart';
import '../../domain/category.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class ReportsScreen extends StatelessWidget {
  final AppState state;
  const ReportsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final byCategory = Calculations.expenseByCategory(state.thisMonth);
    final monthly = Calculations.monthlyExpenses(state.txns, state.now);
    final maxMonthly = monthly.fold(0.0, (m, v) => v > m ? v : m);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
            onPressed: () => ExportService.sharePdf(
                state.thisMonth,
                DateFormat('MMMM yyyy').format(state.now),
                state.currency.symbol),
          ),
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Export CSV',
            onPressed: () => ExportService.shareCsv(state.txns),
          ),
        ],
      ),
      body: state.txns.isEmpty
          ? const EmptyState(
              icon: Icons.bar_chart,
              title: 'No data yet',
              subtitle: 'Add transactions to see charts and reports.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('This month by category',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              if (byCategory.isEmpty)
                const Text('No expenses this month.')
              else ...[
                SizedBox(
                  height: 220,
                  child: PieChart(PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 48,
                    sections: byCategory.entries.map((e) {
                      final total = byCategory.values.fold(0.0, (s, v) => s + v);
                      final pct = total == 0 ? 0 : e.value / total * 100;
                      return PieChartSectionData(
                        value: e.value,
                        title: '${pct.toStringAsFixed(0)}%',
                        radius: 72,
                        color: categoryInfo(e.key).color,
                        titleStyle: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      );
                    }).toList(),
                  )),
                ),
                const SizedBox(height: 16),
                ...byCategory.entries.map((e) => ListTile(
                      leading: Icon(categoryInfo(e.key).icon,
                          color: categoryInfo(e.key).color),
                      title: Text(e.key),
                      trailing: Text(state.money(e.value),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    )),
              ],
              const SizedBox(height: 32),
              Text('Last 6 months expense',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              SizedBox(
                height: 220,
                child: BarChart(BarChartData(
                  maxY: maxMonthly == 0 ? 100 : maxMonthly * 1.2,
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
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
                        getTitlesWidget: (value, meta) {
                          final d = DateTime(state.now.year,
                              state.now.month - (5 - value.toInt()));
                          return Text(DateFormat('MMM').format(d));
                        },
                      ),
                    ),
                  ),
                  barGroups: List.generate(
                    monthly.length,
                    (i) => BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: monthly[i],
                        width: 22,
                        borderRadius: BorderRadius.circular(6),
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ]),
                  ),
                )),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    _row('Income (this month)', state.money(state.monthIncome)),
                    _row('Expense (this month)', state.money(state.monthExpense)),
                    const Divider(),
                    _row('Saved (this month)', state.money(state.monthBalance),
                        bold: true),
                  ]),
                ),
              ),
            ]),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label),
          Text(value,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ]),
      );
}
