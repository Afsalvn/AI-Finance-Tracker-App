import 'package:drift/drift.dart';

import 'accounts.dart';
import 'categories.dart';

/// Represents a financial transaction (income, expense, or transfer).
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id)();
  RealColumn get amount => real()();
  TextColumn get type =>
      text()(); // 'income', 'expense', 'transfer'
  TextColumn get merchant => text().nullable()();
  TextColumn get description => text().nullable()();
  DateTimeColumn get date => dateTime()();
  BoolColumn get isRecurring =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
