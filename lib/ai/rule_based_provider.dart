import 'package:intl/intl.dart';
import '../data/repositories/finance_repository.dart';
import 'local_llm_provider.dart';

/// A rule-based "AI" provider that answers financial queries by parsing intent
/// and querying the local database. Works on all devices with zero API keys.
class RuleBasedProvider implements LocalLlmProvider {
  final FinanceRepository _repository;

  RuleBasedProvider(this._repository);

  @override
  Future<bool> get isAvailable async => true;

  @override
  String get providerName => 'Smart Finance Assistant';

  @override
  Future<String> generateResponse(
    String userMessage,
    Map<String, dynamic> financialContext,
  ) async {
    final lower = userMessage.toLowerCase().trim();

    // Detect intent and generate response
    if (_isSpendingQuery(lower)) {
      return _handleSpendingQuery(lower, financialContext);
    } else if (_isBudgetQuery(lower)) {
      return _handleBudgetQuery(financialContext);
    } else if (_isAccountQuery(lower)) {
      return _handleAccountQuery(financialContext);
    } else if (_isSummaryQuery(lower)) {
      return _handleSummaryQuery(financialContext);
    } else if (_isTopSpendingQuery(lower)) {
      return _handleTopSpendingQuery(financialContext);
    } else if (_isIncomeQuery(lower)) {
      return _handleIncomeQuery(financialContext);
    } else if (_isSavingsQuery(lower)) {
      return _handleSavingsQuery(financialContext);
    } else if (_isGreeting(lower)) {
      return _handleGreeting();
    } else if (_isHelpQuery(lower)) {
      return _handleHelp();
    } else {
      return _handleFallback(financialContext);
    }
  }

  // ── Intent Detection ──

  bool _isSpendingQuery(String msg) =>
      msg.contains('spend') ||
      msg.contains('spent') ||
      msg.contains('how much') ||
      msg.contains('expense');

  bool _isBudgetQuery(String msg) =>
      msg.contains('budget') || msg.contains('limit');

  bool _isAccountQuery(String msg) =>
      msg.contains('account') ||
      msg.contains('balance') ||
      msg.contains('bank');

  bool _isSummaryQuery(String msg) =>
      msg.contains('summary') ||
      msg.contains('overview') ||
      msg.contains('monthly');

  bool _isTopSpendingQuery(String msg) =>
      msg.contains('top') ||
      msg.contains('most') ||
      msg.contains('highest');

  bool _isIncomeQuery(String msg) =>
      msg.contains('income') ||
      msg.contains('earn') ||
      msg.contains('salary');

  bool _isSavingsQuery(String msg) =>
      msg.contains('saving') || msg.contains('save') || msg.contains('net');

  bool _isGreeting(String msg) =>
      msg.contains('hello') ||
      msg.contains('hi') ||
      msg.contains('hey') ||
      msg.length < 5;

  bool _isHelpQuery(String msg) =>
      msg.contains('help') ||
      msg.contains('what can') ||
      msg.contains('how do');

  // ── Response Handlers ──

  Future<String> _handleSpendingQuery(
      String msg, Map<String, dynamic> context) async {
    // Check if asking about a specific category
    final detectedCategory = _detectCategory(msg);

    if (detectedCategory != null) {
      return _handleCategorySpending(detectedCategory, msg, context);
    }

    // General spending query
    final spending =
        context['spending_by_category'] as List<dynamic>? ?? [];
    final incomeExpense =
        context['income_expense'] as Map<String, dynamic>? ?? {};
    final totalExpense = incomeExpense['expense'] ?? 0.0;

    if (spending.isEmpty) {
      return '📊 No spending data found for this period. Try adding some transactions first!';
    }

    final buffer = StringBuffer();
    buffer.writeln('💰 **Spending Breakdown**\n');
    buffer.writeln('Total expenses: ${_fmt(totalExpense)}\n');

    for (final cat in spending.take(6)) {
      final name = cat['category'] ?? 'Other';
      final total = cat['total'] ?? 0.0;
      final pct = totalExpense > 0
          ? (total / totalExpense * 100).toStringAsFixed(1)
          : '0';
      buffer.writeln('• **$name**: ${_fmt(total)} ($pct%)');
    }

    return buffer.toString();
  }

  Future<String> _handleCategorySpending(
      String category, String msg, Map<String, dynamic> context) async {
    // Check if asking "across both accounts" or specific breakdown
    final now = DateTime.now();
    final isLastMonth = msg.contains('last month');
    final startDate = isLastMonth
        ? DateTime(now.year, now.month - 1, 1)
        : DateTime(now.year, now.month, 1);
    final endDate = isLastMonth
        ? DateTime(now.year, now.month, 0, 23, 59, 59)
        : now;

    try {
      final byAccount = await _repository.getSpendingByCategoryAndAccount(
        categoryName: category,
        startDate: startDate,
        endDate: endDate,
      );

      if (byAccount.isEmpty) {
        final period = isLastMonth ? 'last month' : 'this month';
        return '📊 No spending on **$category** found for $period.';
      }

      final total = byAccount.values.fold<double>(0, (a, b) => a + b);
      final period = isLastMonth ? 'last month' : 'this month';
      final buffer = StringBuffer();
      buffer.writeln('☕ **$category Spending — $period**\n');
      buffer.writeln('Total: **${_fmt(total)}**\n');

      for (final entry in byAccount.entries) {
        buffer.writeln('• ${entry.key}: ${_fmt(entry.value)}');
      }

      return buffer.toString();
    } catch (_) {
      return _handleFallback(context);
    }
  }

  String _handleBudgetQuery(Map<String, dynamic> context) {
    final budgets =
        context['budget_statuses'] as List<dynamic>? ?? [];

    if (budgets.isEmpty) {
      return '📋 No budgets set yet. Go to the Budget tab to set monthly limits for your spending categories!';
    }

    final buffer = StringBuffer();
    buffer.writeln('📋 **Budget Status**\n');

    for (final b in budgets) {
      final name = b['category'] ?? 'Unknown';
      final limit = b['limit'] ?? 0.0;
      final spent = b['spent'] ?? 0.0;
      final pct = b['percent_used'] ?? 0.0;
      final over = b['over_budget'] == true;

      final emoji = over ? '🔴' : (pct >= 80 ? '🟡' : '🟢');
      buffer.writeln(
          '$emoji **$name**: ${_fmt(spent)} / ${_fmt(limit)} (${pct.toStringAsFixed(0)}%)');
    }

    return buffer.toString();
  }

  String _handleAccountQuery(Map<String, dynamic> context) {
    final accounts = context['accounts'] as List<dynamic>? ?? [];

    if (accounts.isEmpty) {
      return '🏦 No accounts found. Add your first account to get started!';
    }

    final buffer = StringBuffer();
    buffer.writeln('🏦 **Account Balances**\n');

    double totalBalance = 0;
    for (final acc in accounts) {
      final name = acc['name'] ?? 'Account';
      final bank = acc['bankName'] ?? '';
      final balance = acc['balance'] ?? 0.0;
      totalBalance += balance;

      buffer.writeln('• **$name** ($bank): ${_fmt(balance)}');
    }

    buffer.writeln('\n💎 **Total Balance**: ${_fmt(totalBalance)}');
    return buffer.toString();
  }

  String _handleSummaryQuery(Map<String, dynamic> context) {
    final incomeExpense =
        context['income_expense'] as Map<String, dynamic>? ?? {};
    final income = incomeExpense['income'] ?? 0.0;
    final expense = incomeExpense['expense'] ?? 0.0;
    final net = income - expense;

    final spending =
        context['spending_by_category'] as List<dynamic>? ?? [];

    final buffer = StringBuffer();
    buffer.writeln('📊 **Monthly Summary**\n');
    buffer.writeln('💚 Income: ${_fmt(income)}');
    buffer.writeln('🔴 Expenses: ${_fmt(expense)}');
    buffer.writeln(
        '${net >= 0 ? "💰" : "⚠️"} Net: ${_fmt(net)}\n');

    if (spending.isNotEmpty) {
      buffer.writeln('**Top categories:**');
      for (final cat in spending.take(3)) {
        buffer.writeln('• ${cat['category']}: ${_fmt(cat['total'])}');
      }
    }

    return buffer.toString();
  }

  String _handleTopSpendingQuery(Map<String, dynamic> context) {
    final spending =
        context['spending_by_category'] as List<dynamic>? ?? [];

    if (spending.isEmpty) {
      return '📊 No spending data available yet.';
    }

    final buffer = StringBuffer();
    buffer.writeln('🏆 **Top Spending Categories**\n');

    for (int i = 0; i < spending.length && i < 5; i++) {
      final cat = spending[i];
      final medal = i == 0
          ? '🥇'
          : i == 1
              ? '🥈'
              : i == 2
                  ? '🥉'
                  : '  ${i + 1}.';
      buffer.writeln(
          '$medal **${cat['category']}**: ${_fmt(cat['total'])} (${cat['count']} txns)');
    }

    return buffer.toString();
  }

  String _handleIncomeQuery(Map<String, dynamic> context) {
    final incomeExpense =
        context['income_expense'] as Map<String, dynamic>? ?? {};
    final income = incomeExpense['income'] ?? 0.0;

    final recent = context['recent_transactions'] as List<dynamic>? ?? [];
    final incomeTransactions =
        recent.where((t) => t['type'] == 'income').toList();

    final buffer = StringBuffer();
    buffer.writeln('💰 **Income Summary**\n');
    buffer.writeln('Total income this period: ${_fmt(income)}\n');

    if (incomeTransactions.isNotEmpty) {
      buffer.writeln('Recent income:');
      for (final t in incomeTransactions.take(5)) {
        buffer.writeln(
            '• ${t['merchant'] ?? 'Income'}: ${_fmt(t['amount'])} (${t['account']})');
      }
    }

    return buffer.toString();
  }

  String _handleSavingsQuery(Map<String, dynamic> context) {
    final incomeExpense =
        context['income_expense'] as Map<String, dynamic>? ?? {};
    final income = incomeExpense['income'] ?? 0.0;
    final expense = incomeExpense['expense'] ?? 0.0;
    final savings = income - expense;
    final rate =
        income > 0 ? (savings / income * 100).toStringAsFixed(1) : '0.0';

    return '💰 **Savings Report**\n\n'
        'Income: ${_fmt(income)}\n'
        'Expenses: ${_fmt(expense)}\n'
        'Net Savings: **${_fmt(savings)}** ($rate% savings rate)\n\n'
        '${savings >= 0 ? "🎉 Great job! You\'re saving money!" : "⚠️ You\'re spending more than you earn. Consider reviewing your budget."}';
  }

  String _handleGreeting() {
    return '👋 Hello! I\'m your **Private Finance Assistant**.\n\n'
        'I can help you with:\n'
        '• 📊 Spending breakdowns\n'
        '• 💰 Account balances\n'
        '• 📋 Budget status\n'
        '• 🏆 Top spending categories\n'
        '• 💵 Income & savings reports\n\n'
        'Try asking: *"How much did I spend on coffee last month?"*';
  }

  String _handleHelp() {
    return '🤖 **What I can do:**\n\n'
        '• *"How much did I spend on coffee?"*\n'
        '• *"Show my account balances"*\n'
        '• *"What\'s my budget status?"*\n'
        '• *"Give me a monthly summary"*\n'
        '• *"What are my top spending categories?"*\n'
        '• *"How much did I earn this month?"*\n'
        '• *"Am I saving money?"*\n\n'
        'I analyze your local data — nothing leaves your device! 🔒';
  }

  String _handleFallback(Map<String, dynamic> context) {
    final incomeExpense =
        context['income_expense'] as Map<String, dynamic>? ?? {};
    final expense = incomeExpense['expense'] ?? 0.0;

    return '🤔 I\'m not sure I understood that. Here\'s a quick overview:\n\n'
        '💰 Total spending this period: ${_fmt(expense)}\n\n'
        'Try asking:\n'
        '• *"How much did I spend on food?"*\n'
        '• *"Show my budget status"*\n'
        '• *"What are my account balances?"*';
  }

  // ── Helpers ──

  String? _detectCategory(String msg) {
    const categories = [
      'coffee', 'food', 'groceries', 'transport', 'shopping',
      'bills', 'entertainment', 'healthcare', 'education',
      'salary', 'transfer', 'dining',
    ];

    // Map common alternatives to real category names
    const categoryMap = {
      'coffee': 'Coffee',
      'food': 'Food & Dining',
      'dining': 'Food & Dining',
      'groceries': 'Groceries',
      'transport': 'Transport',
      'shopping': 'Shopping',
      'bills': 'Bills & Utilities',
      'entertainment': 'Entertainment',
      'healthcare': 'Healthcare',
      'education': 'Education',
      'salary': 'Salary',
      'transfer': 'Transfer',
    };

    for (final cat in categories) {
      if (msg.contains(cat)) {
        return categoryMap[cat];
      }
    }
    return null;
  }

  String _fmt(dynamic amount) {
    final value = (amount is double) ? amount : (amount as num).toDouble();
    return NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(value);
  }
}
