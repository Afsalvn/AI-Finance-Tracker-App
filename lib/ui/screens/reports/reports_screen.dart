import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/providers.dart';
import '../../../data/services/reporting_service.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  MonthlyReport? _report;
  bool _isLoading = true;
  late int _month, _year;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = now.month;
    _year = now.year;
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final r = await ref.read(reportingServiceProvider).getMonthlyReport(month: _month, year: _year);
    setState(() { _report = r; _isLoading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final monthName = DateFormat.MMMM().format(DateTime(_year, _month));
    final f = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: _isLoading ? const Center(child: CircularProgressIndicator())
          : _report == null ? const Center(child: Text('No data'))
          : ListView(padding: const EdgeInsets.all(AppTheme.spacingMd), children: [
        // Month nav
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () {
            setState(() { if (_month == 1) { _month = 12; _year--; } else _month--; }); _load();
          }),
          Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: AppTheme.glassDecoration(opacity: 0.08),
            child: Text('$monthName $_year', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary))),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () {
            setState(() { if (_month == 12) { _month = 1; _year++; } else _month++; }); _load();
          }),
        ]),
        const SizedBox(height: AppTheme.spacingLg),

        // Summary cards
        Row(children: [
          Expanded(child: _sumCard('Income', f.format(_report!.totalIncome), AppTheme.incomeGreen, Icons.trending_up)),
          const SizedBox(width: 12),
          Expanded(child: _sumCard('Expenses', f.format(_report!.totalExpense), AppTheme.expenseRed, Icons.trending_down)),
        ]).animate().fadeIn(duration: 400.ms),
        const SizedBox(height: 12),
        _sumCard('Net Savings', f.format(_report!.netSavings),
            _report!.netSavings >= 0 ? AppTheme.accentGreen : AppTheme.expenseRed,
            _report!.netSavings >= 0 ? Icons.savings : Icons.warning_amber)
            .animate().fadeIn(delay: 100.ms, duration: 400.ms),
        const SizedBox(height: AppTheme.spacingLg),

        // Category pie chart
        if (_report!.categoryBreakdown.isNotEmpty) ...[
          const Text('Spending by Category', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          const SizedBox(height: 16),
          SizedBox(height: 200, child: PieChart(PieChartData(
            sections: _report!.categoryBreakdown.take(6).map((c) {
              final pct = _report!.totalExpense > 0 ? (c.totalAmount / _report!.totalExpense * 100) : 0;
              return PieChartSectionData(
                value: c.totalAmount, title: '${pct.toStringAsFixed(0)}%',
                color: _hex(c.categoryColor), radius: 60, titleStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white));
            }).toList(),
            sectionsSpace: 2, centerSpaceRadius: 40,
          ))).animate().fadeIn(delay: 200.ms, duration: 400.ms),
          const SizedBox(height: 16),
          // Legend
          ..._report!.categoryBreakdown.take(6).map((c) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: _hex(c.categoryColor), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 10),
              Expanded(child: Text(c.categoryName, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary))),
              Text(f.format(c.totalAmount), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            ]),
          )),
          const SizedBox(height: AppTheme.spacingLg),
        ],

        // Weekly breakdown
        if (_report!.weeklyBreakdown.isNotEmpty) ...[
          const Text('Weekly Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          const SizedBox(height: 16),
          SizedBox(height: 180, child: BarChart(BarChartData(
            barGroups: _report!.weeklyBreakdown.entries.map((e) =>
              BarChartGroupData(x: e.key, barRods: [
                BarChartRodData(toY: e.value, color: AppTheme.primaryColor, width: 28,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)))
              ])).toList(),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true,
                getTitlesWidget: (v, _) => Text('W${v.toInt()}', style: const TextStyle(fontSize: 11, color: AppTheme.textMuted))))),
            borderData: FlBorderData(show: false), gridData: const FlGridData(show: false),
          ))).animate().fadeIn(delay: 300.ms, duration: 400.ms),
          const SizedBox(height: AppTheme.spacingLg),
        ],

        // Top merchants
        if (_report!.topMerchants.isNotEmpty) ...[
          const Text('Top Merchants', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
          const SizedBox(height: 12),
          ..._report!.topMerchants.asMap().entries.map((e) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.glassDecoration(opacity: 0.06),
            child: Row(children: [
              Text('${e.key + 1}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.primaryColor)),
              const SizedBox(width: 14),
              Expanded(child: Text(e.value.key, style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary))),
              Text(f.format(e.value.value), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.expenseRed)),
            ]),
          )),
        ],
        const SizedBox(height: 80),
      ]),
    );
  }

  Widget _sumCard(String label, String value, Color color, IconData icon) {
    return Container(padding: const EdgeInsets.all(AppTheme.spacingMd),
      decoration: AppTheme.glassDecoration(color: color, opacity: 0.08),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
      ]));
  }

  Color _hex(String h) { h = h.replaceFirst('#', ''); if (h.length == 6) h = 'FF$h'; return Color(int.parse(h, radix: 16)); }
}
