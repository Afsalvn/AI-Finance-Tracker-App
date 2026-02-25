import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/daos/budget_dao.dart';

/// Service for managing monthly budgets per category.
class BudgetService {
  final AppDatabase _db;

  BudgetService(this._db);

  BudgetDao get _budgetDao => _db.budgetDao;

  /// Set or update a monthly budget limit for a category.
  Future<void> setBudget({
    required int categoryId,
    required double limitAmount,
    required int month,
    required int year,
  }) async {
    await _budgetDao.upsertBudget(BudgetsCompanion(
      categoryId: Value(categoryId),
      limitAmount: Value(limitAmount),
      month: Value(month),
      year: Value(year),
    ));
  }

  /// Get all budget statuses for a given month.
  Future<List<BudgetStatus>> getMonthlyBudgetStatuses({
    required int month,
    required int year,
  }) => _budgetDao.getBudgetStatuses(month, year);

  /// Get budget alerts (categories over 80% or over budget).
  Future<List<BudgetAlert>> getBudgetAlerts({
    required int month,
    required int year,
  }) async {
    final statuses = await _budgetDao.getBudgetStatuses(month, year);
    final alerts = <BudgetAlert>[];

    for (final status in statuses) {
      if (status.isOverBudget) {
        alerts.add(BudgetAlert(
          categoryName: status.categoryName,
          message:
              '⚠️ Over budget! Spent ₹${status.spentAmount.toStringAsFixed(0)} of ₹${status.limitAmount.toStringAsFixed(0)} (${status.percentUsed.toStringAsFixed(0)}%)',
          severity: AlertSeverity.critical,
          status: status,
        ));
      } else if (status.percentUsed >= 80) {
        alerts.add(BudgetAlert(
          categoryName: status.categoryName,
          message:
              '⚡ Approaching limit! Spent ₹${status.spentAmount.toStringAsFixed(0)} of ₹${status.limitAmount.toStringAsFixed(0)} (${status.percentUsed.toStringAsFixed(0)}%)',
          severity: AlertSeverity.warning,
          status: status,
        ));
      }
    }

    return alerts;
  }

  /// Remove a budget.
  Future<void> deleteBudget(int budgetId) =>
      _budgetDao.deleteBudget(budgetId);
}

enum AlertSeverity { warning, critical }

class BudgetAlert {
  final String categoryName;
  final String message;
  final AlertSeverity severity;
  final BudgetStatus status;

  BudgetAlert({
    required this.categoryName,
    required this.message,
    required this.severity,
    required this.status,
  });
}
