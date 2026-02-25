import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:private_finance_tracker/data/database/app_database.dart';
import 'package:private_finance_tracker/data/database/daos/transaction_dao.dart';
import 'package:private_finance_tracker/data/repositories/finance_repository.dart';
import 'package:private_finance_tracker/data/repositories/finance_repository_impl.dart';
import 'package:private_finance_tracker/data/services/budget_service.dart';
import 'package:private_finance_tracker/data/services/reporting_service.dart';
import 'package:private_finance_tracker/data/services/statement_parser.dart';
import 'package:private_finance_tracker/ai/ai_chat_service.dart';
import 'package:private_finance_tracker/ai/ai_context_builder.dart';
import 'package:private_finance_tracker/ai/rule_based_provider.dart';
import 'package:private_finance_tracker/core/security/biometric_service.dart';

/// Database singleton.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

/// Finance repository.
final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return FinanceRepositoryImpl(db);
});

/// Statement parser.
final statementParserProvider = Provider<StatementParserService>((ref) {
  return StatementParserService();
});

/// Budget service.
final budgetServiceProvider = Provider<BudgetService>((ref) {
  final db = ref.watch(databaseProvider);
  return BudgetService(db);
});

/// Reporting service.
final reportingServiceProvider = Provider<ReportingService>((ref) {
  final repository = ref.watch(financeRepositoryProvider);
  return ReportingService(repository);
});

/// Biometric service.
final biometricServiceProvider = Provider<BiometricService>((ref) {
  return BiometricService();
});

/// AI Chat service.
final aiChatServiceProvider = Provider<AiChatService>((ref) {
  final repository = ref.watch(financeRepositoryProvider);
  final contextBuilder = AiContextBuilder(repository);
  final provider = RuleBasedProvider(repository);
  return AiChatService(
    provider: provider,
    contextBuilder: contextBuilder,
  );
});

/// All accounts stream.
final accountsProvider = StreamProvider<List<Account>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.accountDao.watchAllAccounts();
});

/// Recent transactions stream.
final recentTransactionsProvider = StreamProvider.family<
    List<TransactionWithDetails>, int?>((ref, accountId) {
  final db = ref.watch(databaseProvider);
  return db.transactionDao.watchRecentTransactions(
    limit: 20,
    accountIds: accountId != null ? [accountId] : null,
  );
});

/// Account summaries for dashboard.
final accountSummariesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.getAccountSummaries();
});
