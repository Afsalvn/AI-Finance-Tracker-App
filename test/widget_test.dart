import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:private_finance_tracker/main.dart';

void main() {
  testWidgets('App renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: PrivateFinanceApp()),
    );

    // Verify the app starts and renders the dashboard
    expect(find.text('Home'), findsWidgets);
  });
}
