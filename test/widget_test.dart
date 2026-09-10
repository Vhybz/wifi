import 'package:flutter_test/flutter_test.dart';
import 'package:wifi/main.dart';

void main() {
  testWidgets('App pumps successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    // Note: This test might need adjustment based on Supabase initialization requirements in tests
    await tester.pumpWidget(const SecureNetApp());
  });
}
