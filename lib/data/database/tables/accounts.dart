import 'package:drift/drift.dart';

class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get bankName => text().withLength(min: 1, max: 100)();
  TextColumn get accountType =>
      text().withDefault(const Constant('savings'))(); // savings, checking, credit
  RealColumn get balance => real().withDefault(const Constant(0.0))();
  TextColumn get currency => text().withDefault(const Constant('INR'))();
  TextColumn get color =>
      text().withDefault(const Constant('#6C63FF'))(); // hex color
  TextColumn get icon =>
      text().withDefault(const Constant('account_balance'))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
