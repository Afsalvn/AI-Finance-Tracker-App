import '../data/repositories/finance_repository.dart';

/// Builds structured financial context from the repository for AI providers.
class AiContextBuilder {
  final FinanceRepository _repository;

  AiContextBuilder(this._repository);

  /// Build context for the current month.
  Future<Map<String, dynamic>> buildCurrentContext() =>
      _repository.buildAiContext();

  /// Build context for a specific date range.
  Future<Map<String, dynamic>> buildContextForRange({
    required DateTime startDate,
    required DateTime endDate,
  }) => _repository.buildAiContext(startDate: startDate, endDate: endDate);

  /// Build context for last month.
  Future<Map<String, dynamic>> buildLastMonthContext() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1, 1);
    final end = DateTime(now.year, now.month, 0, 23, 59, 59);
    return _repository.buildAiContext(startDate: start, endDate: end);
  }
}
