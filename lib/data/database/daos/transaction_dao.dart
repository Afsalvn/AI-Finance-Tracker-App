import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/accounts.dart';
import '../tables/transactions.dart';
import '../tables/categories.dart';

part 'transaction_dao.g.dart';

/// A joined result holding a transaction with its account and category info.
class TransactionWithDetails {
  final Transaction transaction;
  final Account account;
  final Category? category;

  TransactionWithDetails({
    required this.transaction,
    required this.account,
    this.category,
  });
}

/// Aggregated spending for a single category.
class CategorySpending {
  final String categoryName;
  final String categoryColor;
  final String categoryIcon;
  final double totalAmount;
  final int transactionCount;

  CategorySpending({
    required this.categoryName,
    required this.categoryColor,
    required this.categoryIcon,
    required this.totalAmount,
    required this.transactionCount,
  });
}

@DriftAccessor(tables: [Transactions, Accounts, Categories])
class TransactionDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionDaoMixin {
  TransactionDao(super.db);

  /// Insert a transaction and return its ID.
  Future<int> insertTransaction(TransactionsCompanion txn) =>
      into(transactions).insert(txn);

  /// Update an existing transaction.
  Future<bool> updateTransaction(Transaction txn) =>
      update(transactions).replace(txn);

  /// Delete a transaction.
  Future<int> deleteTransaction(int id) =>
      (delete(transactions)..where((t) => t.id.equals(id))).go();

  /// Get recent transactions with account and category details.
  Future<List<TransactionWithDetails>> getRecentTransactions({
    int limit = 20,
    List<int>? accountIds,
  }) async {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
    ]);

    if (accountIds != null && accountIds.isNotEmpty) {
      query.where(transactions.accountId.isIn(accountIds));
    }

    query
      ..orderBy([OrderingTerm.desc(transactions.date)])
      ..limit(limit);

    final rows = await query.get();
    return rows.map((row) {
      return TransactionWithDetails(
        transaction: row.readTable(transactions),
        account: row.readTable(accounts),
        category: row.readTableOrNull(categories),
      );
    }).toList();
  }

  /// Watch recent transactions (reactive).
  Stream<List<TransactionWithDetails>> watchRecentTransactions({
    int limit = 20,
    List<int>? accountIds,
  }) {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
    ]);

    if (accountIds != null && accountIds.isNotEmpty) {
      query.where(transactions.accountId.isIn(accountIds));
    }

    query
      ..orderBy([OrderingTerm.desc(transactions.date)])
      ..limit(limit);

    return query.watch().map((rows) {
      return rows.map((row) {
        return TransactionWithDetails(
          transaction: row.readTable(transactions),
          account: row.readTable(accounts),
          category: row.readTableOrNull(categories),
        );
      }).toList();
    });
  }

  /// Get transactions for a date range and optional account filter.
  Future<List<TransactionWithDetails>> getTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
    String? type,
  }) async {
    final query = select(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
    ]);

    query.where(transactions.date.isBetweenValues(startDate, endDate));

    if (accountIds != null && accountIds.isNotEmpty) {
      query.where(transactions.accountId.isIn(accountIds));
    }
    if (type != null) {
      query.where(transactions.type.equals(type));
    }

    query.orderBy([OrderingTerm.desc(transactions.date)]);

    final rows = await query.get();
    return rows.map((row) {
      return TransactionWithDetails(
        transaction: row.readTable(transactions),
        account: row.readTable(accounts),
        category: row.readTableOrNull(categories),
      );
    }).toList();
  }

  /// Get aggregated spending by category for a date range.
  /// This is the primary query for AI context and reporting.
  Future<List<CategorySpending>> getSpendingByCategory({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  }) async {
    final amountSum = transactions.amount.sum();
    final countExpr = transactions.id.count();

    final query = selectOnly(transactions).join([
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
    ]);

    query
      ..addColumns([
        categories.name,
        categories.color,
        categories.icon,
        amountSum,
        countExpr,
      ])
      ..where(transactions.type.equals('expense'))
      ..where(transactions.date.isBetweenValues(startDate, endDate))
      ..groupBy([categories.name, categories.color, categories.icon])
      ..orderBy([OrderingTerm.desc(amountSum)]);

    if (accountIds != null && accountIds.isNotEmpty) {
      query.where(transactions.accountId.isIn(accountIds));
    }

    final rows = await query.get();
    return rows.map((row) {
      return CategorySpending(
        categoryName: row.read(categories.name) ?? 'Uncategorized',
        categoryColor: row.read(categories.color) ?? '#7F8C8D',
        categoryIcon: row.read(categories.icon) ?? 'category',
        totalAmount: row.read(amountSum) ?? 0.0,
        transactionCount: row.read(countExpr) ?? 0,
      );
    }).toList();
  }

  /// Get spending for a specific category across accounts (AI query helper).
  Future<Map<String, double>> getSpendingByCategoryAndAccount({
    required String categoryName,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final amountSum = transactions.amount.sum();

    final query = selectOnly(transactions).join([
      innerJoin(accounts, accounts.id.equalsExp(transactions.accountId)),
      leftOuterJoin(
          categories, categories.id.equalsExp(transactions.categoryId)),
    ]);

    query
      ..addColumns([accounts.name, amountSum])
      ..where(categories.name.equals(categoryName))
      ..where(transactions.type.equals('expense'))
      ..where(transactions.date.isBetweenValues(startDate, endDate))
      ..groupBy([accounts.name]);

    final rows = await query.get();
    final result = <String, double>{};
    for (final row in rows) {
      final accountName = row.read(accounts.name) ?? 'Unknown';
      final total = row.read(amountSum) ?? 0.0;
      result[accountName] = total;
    }
    return result;
  }

  /// Get total income and expense for a date range.
  Future<Map<String, double>> getIncomeExpenseSummary({
    required DateTime startDate,
    required DateTime endDate,
    List<int>? accountIds,
  }) async {
    final amountSum = transactions.amount.sum();
    final query = selectOnly(transactions);
    query
      ..addColumns([transactions.type, amountSum])
      ..where(transactions.date.isBetweenValues(startDate, endDate))
      ..groupBy([transactions.type]);

    if (accountIds != null && accountIds.isNotEmpty) {
      query.where(transactions.accountId.isIn(accountIds));
    }

    final rows = await query.get();
    final result = <String, double>{'income': 0.0, 'expense': 0.0};
    for (final row in rows) {
      final type = row.read(transactions.type) ?? '';
      final total = row.read(amountSum) ?? 0.0;
      result[type] = total;
    }
    return result;
  }
}
