import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables/accounts.dart';

part 'account_dao.g.dart';

@DriftAccessor(tables: [Accounts])
class AccountDao extends DatabaseAccessor<AppDatabase>
    with _$AccountDaoMixin {
  AccountDao(super.db);

  /// Get all accounts, ordered by creation date.
  Future<List<Account>> getAllAccounts() =>
      (select(accounts)..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

  /// Watch all accounts (reactive stream).
  Stream<List<Account>> watchAllAccounts() =>
      (select(accounts)..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  /// Get a single account by ID.
  Future<Account> getAccountById(int id) =>
      (select(accounts)..where((t) => t.id.equals(id))).getSingle();

  /// Insert a new account and return its ID.
  Future<int> insertAccount(AccountsCompanion account) =>
      into(accounts).insert(account);

  /// Update an existing account.
  Future<bool> updateAccount(Account account) =>
      update(accounts).replace(account);

  /// Delete an account by ID.
  Future<int> deleteAccount(int id) =>
      (delete(accounts)..where((t) => t.id.equals(id))).go();

  /// Update balance for an account.
  Future<void> updateBalance(int accountId, double newBalance) {
    return (update(accounts)..where((t) => t.id.equals(accountId)))
        .write(AccountsCompanion(balance: Value(newBalance)));
  }

  /// Recalculate and update balance from transaction history.
  Future<void> recalculateBalance(int accountId) async {
    final incomeResult = await customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE account_id = ? AND type = ?',
      variables: [Variable.withInt(accountId), Variable.withString('income')],
    ).getSingle();

    final expenseResult = await customSelect(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE account_id = ? AND type = ?',
      variables: [Variable.withInt(accountId), Variable.withString('expense')],
    ).getSingle();

    final income = incomeResult.read<double>('total');
    final expense = expenseResult.read<double>('total');
    await updateBalance(accountId, income - expense);
  }
}
