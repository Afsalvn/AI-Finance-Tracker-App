import 'package:drift/drift.dart';

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get icon => text().withDefault(const Constant('category'))();
  TextColumn get color =>
      text().withDefault(const Constant('#6C63FF'))(); // hex color
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
}

/// Default categories to seed into the database on first launch.
const List<Map<String, dynamic>> defaultCategories = [
  {'name': 'Food & Dining', 'icon': 'restaurant', 'color': '#FF6B6B', 'isDefault': true},
  {'name': 'Coffee', 'icon': 'coffee', 'color': '#8B4513', 'isDefault': true},
  {'name': 'Groceries', 'icon': 'shopping_cart', 'color': '#4ECDC4', 'isDefault': true},
  {'name': 'Transport', 'icon': 'directions_car', 'color': '#45B7D1', 'isDefault': true},
  {'name': 'Shopping', 'icon': 'shopping_bag', 'color': '#F7DC6F', 'isDefault': true},
  {'name': 'Bills & Utilities', 'icon': 'receipt_long', 'color': '#BB8FCE', 'isDefault': true},
  {'name': 'Entertainment', 'icon': 'movie', 'color': '#F39C12', 'isDefault': true},
  {'name': 'Healthcare', 'icon': 'local_hospital', 'color': '#E74C3C', 'isDefault': true},
  {'name': 'Education', 'icon': 'school', 'color': '#3498DB', 'isDefault': true},
  {'name': 'Salary', 'icon': 'payments', 'color': '#2ECC71', 'isDefault': true},
  {'name': 'Transfer', 'icon': 'swap_horiz', 'color': '#95A5A6', 'isDefault': true},
  {'name': 'Other', 'icon': 'more_horiz', 'color': '#7F8C8D', 'isDefault': true},
];
