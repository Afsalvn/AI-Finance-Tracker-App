import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/budgets.dart';
import '../tables/categories.dart';
import '../tables/transactions.dart';

part 'budget_dao.g.dart';

/// Budget status with actual spending vs. limit.
class BudgetStatus {
  final int budgetId;
  final String categoryName;
  final String categoryColor;
  final String categoryIcon;
  final double limitAmount;
  final double spentAmount;
  final int month;
  final int year;

  BudgetStatus({
    required this.budgetId,
    required this.categoryName,
    required this.categoryColor,
    required this.categoryIcon,
    required this.limitAmount,
    required this.spentAmount,
    required this.month,
    required this.year,
  });

  double get remainingAmount => limitAmount - spentAmount;
  double get percentUsed =>
      limitAmount > 0 ? (spentAmount / limitAmount * 100).clamp(0, 999) : 0;
  bool get isOverBudget => spentAmount > limitAmount;
}

@DriftAccessor(tables: [Budgets, Categories, Transactions])
class BudgetDao extends DatabaseAccessor<AppDatabase>
    with _$BudgetDaoMixin {
  BudgetDao(super.db);

  /// Insert or update a budget (upsert on category+month+year).
  Future<int> upsertBudget(BudgetsCompanion budget) =>
      into(budgets).insertOnConflictUpdate(budget);

  /// Get all budgets for a specific month/year.
  Future<List<Budget>> getBudgetsForMonth(int month, int year) =>
      (select(budgets)
            ..where((b) => b.month.equals(month) & b.year.equals(year)))
          .get();

  /// Delete a budget.
  Future<int> deleteBudget(int id) =>
      (delete(budgets)..where((t) => t.id.equals(id))).go();

  /// Get budget status with actual spending for a given month/year.
  Future<List<BudgetStatus>> getBudgetStatuses(int month, int year) async {
    final budgetList = await (select(budgets)
          ..where((b) => b.month.equals(month) & b.year.equals(year)))
        .get();

    final results = <BudgetStatus>[];

    for (final budget in budgetList) {
      // Get category info
      final category = await (select(categories)
            ..where((c) => c.id.equals(budget.categoryId)))
          .getSingle();

      // Calculate start and end of the month
      final startOfMonth = DateTime(year, month, 1);
      final endOfMonth =
          DateTime(year, month + 1, 0, 23, 59, 59); // Last day of month

      // Sum expenses for this category in this month
      final amountSum = transactions.amount.sum();
      final query = selectOnly(transactions)
        ..addColumns([amountSum])
        ..where(transactions.categoryId.equals(budget.categoryId))
        ..where(transactions.type.equals('expense'))
        ..where(transactions.date.isBetweenValues(startOfMonth, endOfMonth));

      final row = await query.getSingle();
      final spent = row.read(amountSum) ?? 0.0;

      results.add(BudgetStatus(
        budgetId: budget.id,
        categoryName: category.name,
        categoryColor: category.color,
        categoryIcon: category.icon,
        limitAmount: budget.limitAmount,
        spentAmount: spent,
        month: month,
        year: year,
      ));
    }

    return results;
  }

  /// Watch budget statuses reactively.
  Stream<List<BudgetStatus>> watchBudgetStatuses(int month, int year) {
    // We return a stream that re-queries whenever budgets or transactions change.
    return Stream.periodic(const Duration(seconds: 1))
        .asyncMap((_) => getBudgetStatuses(month, year));
  }
}
