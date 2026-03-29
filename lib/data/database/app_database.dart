import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'tables/accounts.dart';
import 'tables/categories.dart';
import 'tables/transactions.dart';
import 'tables/budgets.dart';

import 'daos/account_dao.dart';
import 'daos/transaction_dao.dart';
import 'daos/budget_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Accounts, Categories, Transactions, Budgets],
  daos: [AccountDao, TransactionDao, BudgetDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// For testing: accept a custom query executor.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _seedDefaultData();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from == 1) {
             await (update(accounts)..where((a) => a.id.equals(1))).write(
                const AccountsCompanion(name: Value('Bank of Baroda'), bankName: Value('Bank of Baroda'))
             );
             await (update(accounts)..where((a) => a.id.equals(2))).write(
                const AccountsCompanion(name: Value('SBI Savings'), bankName: Value('State Bank of India'))
             );
          }
        },
      );

  /// Seed default categories and demo accounts on first launch.
  Future<void> _seedDefaultData() async {
    // Insert default categories
    for (final cat in defaultCategories) {
      await into(categories).insert(CategoriesCompanion.insert(
        name: cat['name'] as String,
        icon: Value(cat['icon'] as String),
        color: Value(cat['color'] as String),
        isDefault: Value(cat['isDefault'] as bool),
      ));
    }

    // Insert two demo accounts
    await into(accounts).insert(AccountsCompanion.insert(
      name: 'Bank of Baroda',
      bankName: 'Bank of Baroda',
      accountType: const Value('savings'),
      balance: const Value(50000.0),
      currency: const Value('INR'),
      color: const Value('#6C63FF'),
      icon: const Value('account_balance'),
    ));

    await into(accounts).insert(AccountsCompanion.insert(
      name: 'SBI Savings',
      bankName: 'State Bank of India',
      accountType: const Value('savings'),
      balance: const Value(125000.0),
      currency: const Value('INR'),
      color: const Value('#00D9FF'),
      icon: const Value('account_balance_wallet'),
    ));
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'private_finance.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
