import 'package:intl/intl.dart';
import '../database/daos/transaction_dao.dart';
import '../repositories/finance_repository.dart';

/// Reporting service for weekly/monthly spending breakdowns.
class ReportingService {
  final FinanceRepository _repository;

  ReportingService(this._repository);

  /// Generate a monthly spending report.
  Future<MonthlyReport> getMonthlyReport({
    required int month,
    required int year,
    List<int>? accountIds,
  }) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0, 23, 59, 59);

    final spending = await _repository.getSpendingByCategory(
      startDate: start,
      endDate: end,
      accountIds: accountIds,
    );

    final incomeExpense = await _repository.getIncomeExpenseSummary(
      startDate: start,
      endDate: end,
      accountIds: accountIds,
    );

    final transactions = await _repository.getTransactionsByDateRange(
      startDate: start,
      endDate: end,
      accountIds: accountIds,
    );

    // Group by week
    final weeklyBreakdown = <int, double>{};
    for (final txn in transactions) {
      if (txn.transaction.type == 'expense') {
        final weekOfMonth = ((txn.transaction.date.day - 1) ~/ 7) + 1;
        weeklyBreakdown[weekOfMonth] =
            (weeklyBreakdown[weekOfMonth] ?? 0) + txn.transaction.amount;
      }
    }

    // Top merchants
    final merchantTotals = <String, double>{};
    for (final txn in transactions) {
      if (txn.transaction.type == 'expense' &&
          txn.transaction.merchant != null) {
        merchantTotals[txn.transaction.merchant!] =
            (merchantTotals[txn.transaction.merchant!] ?? 0) +
                txn.transaction.amount;
      }
    }
    final topMerchants = merchantTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Daily spending for chart
    final dailySpending = <DateTime, double>{};
    for (final txn in transactions) {
      if (txn.transaction.type == 'expense') {
        final day = DateTime(
          txn.transaction.date.year,
          txn.transaction.date.month,
          txn.transaction.date.day,
        );
        dailySpending[day] =
            (dailySpending[day] ?? 0) + txn.transaction.amount;
      }
    }

    return MonthlyReport(
      month: month,
      year: year,
      totalIncome: incomeExpense['income'] ?? 0,
      totalExpense: incomeExpense['expense'] ?? 0,
      categoryBreakdown: spending,
      weeklyBreakdown: weeklyBreakdown,
      topMerchants: topMerchants.take(5).toList(),
      dailySpending: dailySpending,
      transactionCount: transactions.length,
    );
  }

  /// Generate a weekly spending report for the current week.
  Future<WeeklyReport> getWeeklyReport({List<int>? accountIds}) async {
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final start = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
    final end = now;

    final spending = await _repository.getSpendingByCategory(
      startDate: start,
      endDate: end,
      accountIds: accountIds,
    );

    final incomeExpense = await _repository.getIncomeExpenseSummary(
      startDate: start,
      endDate: end,
      accountIds: accountIds,
    );

    return WeeklyReport(
      startDate: start,
      endDate: end,
      totalExpense: incomeExpense['expense'] ?? 0,
      totalIncome: incomeExpense['income'] ?? 0,
      categoryBreakdown: spending,
    );
  }

  /// Format a currency amount.
  static String formatCurrency(double amount) {
    final formatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    return formatter.format(amount);
  }
}

class MonthlyReport {
  final int month;
  final int year;
  final double totalIncome;
  final double totalExpense;
  final List<CategorySpending> categoryBreakdown;
  final Map<int, double> weeklyBreakdown;
  final List<MapEntry<String, double>> topMerchants;
  final Map<DateTime, double> dailySpending;
  final int transactionCount;

  MonthlyReport({
    required this.month,
    required this.year,
    required this.totalIncome,
    required this.totalExpense,
    required this.categoryBreakdown,
    required this.weeklyBreakdown,
    required this.topMerchants,
    required this.dailySpending,
    required this.transactionCount,
  });

  double get netSavings => totalIncome - totalExpense;
  String get monthName => DateFormat.MMMM().format(DateTime(year, month));
}

class WeeklyReport {
  final DateTime startDate;
  final DateTime endDate;
  final double totalExpense;
  final double totalIncome;
  final List<CategorySpending> categoryBreakdown;

  WeeklyReport({
    required this.startDate,
    required this.endDate,
    required this.totalExpense,
    required this.totalIncome,
    required this.categoryBreakdown,
  });
}
