import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/budgets/budget_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/import/import_screen.dart';
import '../screens/transactions/add_transaction_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;

  final _screens = const [
    DashboardScreen(),
    ChatScreen(),
    BudgetScreen(),
    ReportsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceDark,
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(0, Icons.dashboard_rounded, 'Home'),
                _navItem(1, Icons.auto_awesome, 'AI Chat'),
                _centerButton(context),
                _navItem(2, Icons.pie_chart_rounded, 'Budget'),
                _navItem(3, Icons.bar_chart_rounded, 'Reports'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, IconData icon, String label) {
    final isSelected = _currentIndex == index;
    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.primaryColor.withValues(alpha: 0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: Icon(icon, size: 22,
              color: isSelected ? AppTheme.primaryColor : AppTheme.textMuted),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
            color: isSelected ? AppTheme.primaryColor : AppTheme.textMuted)),
        ]),
      ),
    );
  }

  Widget _centerButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _showQuickActions(context),
      child: Container(
        width: 50, height: 50,
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.accentColor]),
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x406C63FF), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
      ).animate(onPlay: (c) => c.repeat(reverse: true))
          .shimmer(delay: 2000.ms, duration: 1500.ms, color: Colors.white24),
    );
  }

  void _showQuickActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppTheme.spacingLg),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(
            color: AppTheme.textMuted.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 24),
          _actionTile(Icons.add_circle_outline, 'Add Transaction', AppTheme.primaryColor, () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTransactionScreen()));
          }),
          _actionTile(Icons.upload_file, 'Import Statement', AppTheme.accentColor, () {
            Navigator.pop(ctx);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen()));
          }),
        ]),
      ),
    );
  }

  Widget _actionTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return ListTile(
      leading: Container(width: 44, height: 44,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
        child: Icon(icon, color: color)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
    );
  }
}
