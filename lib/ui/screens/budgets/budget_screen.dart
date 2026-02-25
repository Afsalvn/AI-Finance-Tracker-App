import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/providers.dart';
import '../../../data/database/daos/budget_dao.dart';

class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key});
  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  late int _month, _year;
  List<BudgetStatus> _statuses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = now.month;
    _year = now.year;
    _loadBudgets();
  }

  Future<void> _loadBudgets() async {
    setState(() => _isLoading = true);
    final s = await ref.read(budgetServiceProvider)
        .getMonthlyBudgetStatuses(month: _month, year: _year);
    setState(() { _statuses = s; _isLoading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final monthName = DateFormat.MMMM().format(DateTime(_year, _month));
    return Scaffold(
      appBar: AppBar(title: const Text('Budgets'), actions: [
        TextButton.icon(icon: const Icon(Icons.add, size: 18),
            label: const Text('Add'), onPressed: () => _showAddDialog(context)),
      ]),
      body: Column(children: [
        // Month selector
        Padding(padding: const EdgeInsets.all(AppTheme.spacingMd), child: Row(
          mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: () {
              setState(() { if (_month == 1) { _month = 12; _year--; } else _month--; });
              _loadBudgets();
            }),
            Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: AppTheme.glassDecoration(opacity: 0.08),
              child: Text('$monthName $_year', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary))),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: () {
              setState(() { if (_month == 12) { _month = 1; _year++; } else _month++; });
              _loadBudgets();
            }),
          ],
        )),
        Expanded(child: _isLoading ? const Center(child: CircularProgressIndicator())
            : _statuses.isEmpty ? _emptyState()
            : ListView.builder(padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMd),
            itemCount: _statuses.length, itemBuilder: (c, i) => _budgetCard(_statuses[i], i))),
      ]),
    );
  }

  Widget _budgetCard(BudgetStatus s, int i) {
    final color = _hex(s.categoryColor);
    final pc = s.isOverBudget ? AppTheme.expenseRed : s.percentUsed >= 80 ? AppTheme.warningOrange : AppTheme.accentGreen;
    final f = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    return Container(margin: const EdgeInsets.only(bottom: AppTheme.spacingMd),
      padding: const EdgeInsets.all(AppTheme.spacingMd), decoration: AppTheme.glassDecoration(opacity: 0.06),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppTheme.radiusSm)),
            child: Icon(_icon(s.categoryIcon), color: color, size: 20)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.categoryName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            Text('${f.format(s.spentAmount)} of ${f.format(s.limitAmount)}', style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: pc.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(AppTheme.radiusRound)),
            child: Text('${s.percentUsed.toStringAsFixed(0)}%', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: pc))),
        ]),
        const SizedBox(height: 14),
        ClipRRect(borderRadius: BorderRadius.circular(AppTheme.radiusRound),
          child: LinearProgressIndicator(value: (s.percentUsed / 100).clamp(0, 1),
            backgroundColor: Colors.white.withValues(alpha: 0.06), valueColor: AlwaysStoppedAnimation(pc), minHeight: 6)),
        if (s.isOverBudget) ...[const SizedBox(height: 8),
          Text('⚠️ Over by ${f.format(s.spentAmount - s.limitAmount)}', style: const TextStyle(fontSize: 12, color: AppTheme.expenseRed, fontWeight: FontWeight.w500))],
      ]),
    ).animate(delay: (80 * i).ms).fadeIn(duration: 400.ms).slideX(begin: 0.05);
  }

  Widget _emptyState() => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.pie_chart_outline, size: 64, color: AppTheme.textMuted.withValues(alpha: 0.4)),
    const SizedBox(height: 16),
    const Text('No budgets set', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
    const SizedBox(height: 8),
    const Text('Tap "Add" to set a monthly spending limit', style: TextStyle(fontSize: 13, color: AppTheme.textMuted)),
  ]));

  void _showAddDialog(BuildContext ctx) async {
    final db = ref.read(databaseProvider);
    final cats = await db.select(db.categories).get();
    final ac = TextEditingController();
    int? cid;
    if (!ctx.mounted) return;
    showModalBottomSheet(context: ctx, backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, ss) => Padding(
        padding: EdgeInsets.fromLTRB(AppTheme.spacingMd, AppTheme.spacingLg, AppTheme.spacingMd, MediaQuery.of(ctx).viewInsets.bottom + AppTheme.spacingMd),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Set Budget', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          const SizedBox(height: 20),
          DropdownButtonFormField<int>(value: cid, decoration: const InputDecoration(labelText: 'Category'),
            dropdownColor: AppTheme.cardDarkElevated,
            items: cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
            onChanged: (v) => ss(() => cid = v)),
          const SizedBox(height: 16),
          TextFormField(controller: ac, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Monthly Limit (₹)', prefixText: '₹ ')),
          const SizedBox(height: 24),
          SizedBox(width: double.infinity, height: 48, child: ElevatedButton(
            onPressed: () async {
              if (cid == null || ac.text.isEmpty) return;
              await ref.read(budgetServiceProvider).setBudget(categoryId: cid!, limitAmount: double.parse(ac.text.trim()), month: _month, year: _year);
              if (ctx.mounted) Navigator.pop(ctx);
              _loadBudgets();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd))),
            child: const Text('Save Budget', style: TextStyle(fontWeight: FontWeight.w700)))),
        ]))));
  }

  Color _hex(String h) { h = h.replaceFirst('#', ''); if (h.length == 6) h = 'FF$h'; return Color(int.parse(h, radix: 16)); }
  IconData _icon(String n) => const <String, IconData>{'restaurant': Icons.restaurant, 'coffee': Icons.coffee, 'shopping_cart': Icons.shopping_cart, 'directions_car': Icons.directions_car, 'shopping_bag': Icons.shopping_bag, 'receipt_long': Icons.receipt_long, 'movie': Icons.movie, 'local_hospital': Icons.local_hospital, 'school': Icons.school, 'payments': Icons.payments, 'swap_horiz': Icons.swap_horiz, 'more_horiz': Icons.more_horiz}[n] ?? Icons.category;
}
