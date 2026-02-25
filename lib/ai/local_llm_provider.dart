/// Abstract interface for local LLM providers.
/// Implementations can use Gemini Nano via AICore, flutter_gemma, or our rule-based fallback.
abstract class LocalLlmProvider {
  /// Whether this provider is available on the current device.
  Future<bool> get isAvailable;

  /// Generate a response given a user prompt and structured financial context.
  Future<String> generateResponse(
    String userMessage,
    Map<String, dynamic> financialContext,
  );

  /// Name of this provider for display/debugging.
  String get providerName;
}
