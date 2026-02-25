import 'ai_context_builder.dart';
import 'local_llm_provider.dart';

/// Chat message model.
class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Orchestrates the AI chat flow:
/// User message → context building → LLM provider → response.
class AiChatService {
  final LocalLlmProvider _provider;
  final AiContextBuilder _contextBuilder;
  final List<ChatMessage> _history = [];

  AiChatService({
    required LocalLlmProvider provider,
    required AiContextBuilder contextBuilder,
  })  : _provider = provider,
        _contextBuilder = contextBuilder;

  List<ChatMessage> get history => List.unmodifiable(_history);

  String get providerName => _provider.providerName;

  /// Send a user message and get an AI response.
  Future<ChatMessage> sendMessage(String userMessage) async {
    // Add user message to history
    final userMsg = ChatMessage(text: userMessage, isUser: true);
    _history.add(userMsg);

    try {
      // Determine context time range from the message
      final context = await _getContextForMessage(userMessage);

      // Generate response
      final responseText =
          await _provider.generateResponse(userMessage, context);

      final aiMsg = ChatMessage(text: responseText, isUser: false);
      _history.add(aiMsg);
      return aiMsg;
    } catch (e) {
      final errorMsg = ChatMessage(
        text: '❌ Sorry, I encountered an error: ${e.toString()}',
        isUser: false,
      );
      _history.add(errorMsg);
      return errorMsg;
    }
  }

  /// Clear chat history.
  void clearHistory() {
    _history.clear();
  }

  /// Determine the right context based on the message.
  Future<Map<String, dynamic>> _getContextForMessage(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('last month') || lower.contains('previous month')) {
      return _contextBuilder.buildLastMonthContext();
    }
    return _contextBuilder.buildCurrentContext();
  }

  /// Suggested quick questions for the chat UI.
  static const List<String> suggestedQuestions = [
    '📊 Monthly summary',
    '💰 Account balances',
    '📋 Budget status',
    '🏆 Top spending',
    '☕ Coffee spending',
    '💵 Am I saving?',
  ];
}
