import '../database/app_database.dart';
import '../database/daos/account_dao.dart';
import '../database/daos/transaction_dao.dart';
import '../database/daos/budget_dao.dart';
import 'finance_repository.dart';

/// Drift-backed implementation of [FinanceRepository].
class FinanceRepositoryImpl implements FinanceRepository {
  final AppDatabase _db;

  FinanceRepositoryImpl(this._db);

  AccountDao get _accountDao => _db.accountDao;
  TransactionDao get _transactionDao => _db.transactionDao;
  BudgetDao get _budgetDao => _db.budgetDao;

  @override
  Future<List<Map<String, dynamic>>> getAccountSummaries() async {
    final accounts = await _accountDao.getAllAccounts();
    return accounts.map((a) => {
      'id': a.id,
      'name': a.name,
      'bankName': a.bankName,
      'accountType': a.accountType,
      'balance': a.balance,
      'currency': a.currency,
      'color': a.color,
      'icon': a.icon,
    }).toList();
  }

  @override
  Future<List<TransactionWithDetails>> getRecentTransactions({
    int limit = 20,
  }) => _transactionDao.getRecentTransactions(limit: limit);

  @override
  Future<List<TransactionWithDetails>> getTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
    String? type,
  }) => _transactionDao.getTransactionsByDateRange(
    startDate: startDate,
    endDate: endDate,
    accountIds: accountIds,
    type: type,
  );

  @override
  Future<List<CategorySpending>> getSpendingByCategory({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  }) => _transactionDao.getSpendingByCategory(
    startDate: startDate,
    endDate: endDate,
    accountIds: accountIds,
  );

  @override
  Future<Map<String, double>> getSpendingByCategoryAndAccount({
    required String categoryName,
    required DateTime startDate,
    required DateTime endDate,
  }) => _transactionDao.getSpendingByCategoryAndAccount(
    categoryName: categoryName,
    startDate: startDate,
    endDate: endDate,
  );

  @override
  Future<Map<String, double>> getIncomeExpenseSummary({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  }) => _transactionDao.getIncomeExpenseSummary(
    startDate: startDate,
    endDate: endDate,
    accountIds: accountIds,
  );

  @override
  Future<List<BudgetStatus>> getBudgetStatuses(int month, int year) =>
      _budgetDao.getBudgetStatuses(month, year);

  @override
  Future<Map<String, dynamic>> buildAiContext({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final now = DateTime.now();
    final start = startDate ?? DateTime(now.year, now.month, 1);
    final end = endDate ?? now;

    final accounts = await getAccountSummaries();
    final spending = await getSpendingByCategory(
      startDate: start,
      endDate: end,
    );
    final incomeExpense = await getIncomeExpenseSummary(
      startDate: start,
      endDate: end,
    );
    final budgets = await getBudgetStatuses(now.month, now.year);
    final recentTxns = await getRecentTransactions(limit: 10);

    return {
      'accounts': accounts,
      'period': {
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
      },
      'spending_by_category': spending.map((s) => {
        'category': s.categoryName,
        'total': s.totalAmount,
        'count': s.transactionCount,
      }).toList(),
      'income_expense': incomeExpense,
      'budget_statuses': budgets.map((b) => {
        'category': b.categoryName,
        'limit': b.limitAmount,
        'spent': b.spentAmount,
        'remaining': b.remainingAmount,
        'percent_used': b.percentUsed,
        'over_budget': b.isOverBudget,
      }).toList(),
      'recent_transactions': recentTxns.take(10).map((t) => {
        'amount': t.transaction.amount,
        'type': t.transaction.type,
        'merchant': t.transaction.merchant,
        'category': t.category?.name ?? 'Uncategorized',
        'account': t.account.name,
        'date': t.transaction.date.toIso8601String(),
      }).toList(),
    };
  }
}
