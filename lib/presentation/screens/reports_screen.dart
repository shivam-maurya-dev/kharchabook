import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/calculations.dart';
import '../../data/export_service.dart';
import '../../domain/category.dart';
import '../state/app_state.dart';
import '../widgets/app_drawer.dart';
import '../widgets/common.dart';
import '../widgets/liquid_glass_tab_bar.dart';

class ReportsScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback? onMenu;
  const ReportsScreen({super.key, required this.state, this.onMenu});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late DateTime _month = DateTime(widget.state.now.year, widget.state.now.month);
  AppState get state => widget.state;

  void _shift(int delta) => setState(
      () => _month = DateTime(_month.year, _month.month + delta));

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2000),
      lastDate: DateTime(state.now.year + 1, 12),
      helpText: 'Pick any day in the month',
    );
    if (picked != null) {
      setState(() => _month = DateTime(picked.year, picked.month));
    }
  }

  @override
  Widget build(BuildContext context) {
    final monthTxns =
        Calculations.inMonth(state.txns, _month.year, _month.month);
    final byCategory = Calculations.expenseByCategory(monthTxns);
    final monthly = Calculations.monthlyExpenses(state.txns,
        DateTime(_month.year, _month.month, 15));
    final maxMonthly = monthly.fold(0.0, (m, v) => v > m ? v : m);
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
                    monthTxns,
                    DateFormat('MMMM yyyy').format(_month),
                    state.currency.symbol);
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
                await ExportService.shareCsv(state.txns);
              } catch (e) {
                if (context.mounted) showErrorSnackBar(context, e);
              }
            },
          ),
        ],
      ),
      body: state.txns.isEmpty
          ? const EmptyState(
              icon: Icons.bar_chart,
              title: 'No data yet',
              subtitle: 'Add transactions to see charts and reports.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                  16, 16, 16, kLiquidGlassBarClearance + 16),
              children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Previous month',
                      onPressed: () => _shift(-1)),
                  TextButton.icon(
                    onPressed: _pickMonth,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(DateFormat('MMMM yyyy').format(_month),
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  IconButton(
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Next month',
                      onPressed: () => _shift(1)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                  '${DateFormat('MMM yyyy').format(_month)} ${state.t('thisMonthByCategory')}',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              if (byCategory.isEmpty)
                Text('No expenses in ${DateFormat('MMMM yyyy').format(_month)}.')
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
              Text(state.t('last6Months'),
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
                          final d = DateTime(_month.year,
                              _month.month - (5 - value.toInt()));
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
                    _row('${state.t('income')} (${DateFormat('MMM yyyy').format(_month)})',
                        state.money(Calculations.totalIncome(monthTxns))),
                    _row('${state.t('expense')} (${DateFormat('MMM yyyy').format(_month)})',
                        state.money(Calculations.totalExpense(monthTxns))),
                    const Divider(),
                    _row('${state.t('saved')} (${DateFormat('MMM yyyy').format(_month)})',
                        state.money(Calculations.balance(monthTxns)),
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
