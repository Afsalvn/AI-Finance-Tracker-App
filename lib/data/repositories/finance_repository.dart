import '../database/daos/transaction_dao.dart';
import '../database/daos/budget_dao.dart';

/// Abstract repository for financial data access.
/// Provides AI-ready context queries and standard CRUD operations.
abstract class FinanceRepository {
  // ── Account Queries ──
  Future<List<Map<String, dynamic>>> getAccountSummaries();

  // ── Transaction Queries ──
  Future<List<TransactionWithDetails>> getRecentTransactions({int limit = 20});
  Future<List<TransactionWithDetails>> getTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
    String? type,
  });

  // ── Spending Queries (AI-ready) ──
  Future<List<CategorySpending>> getSpendingByCategory({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  });
  Future<Map<String, double>> getSpendingByCategoryAndAccount({
    required String categoryName,
    required DateTime startDate,
    required DateTime endDate,
  });
  Future<Map<String, double>> getIncomeExpenseSummary({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  });

  // ── Budget Queries ──
  Future<List<BudgetStatus>> getBudgetStatuses(int month, int year);

  // ── AI Context Builder ──
  Future<Map<String, dynamic>> buildAiContext({
    DateTime? startDate,
    DateTime? endDate,
  });
}
