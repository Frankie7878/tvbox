import 'package:flutter_test/flutter_test.dart';
import 'package:tvbox/main.dart';

void main() {
  testWidgets('TVBoxApp smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const TVBoxApp());
    expect(find.byType(TVBoxApp), findsOneWidget);
  });
}
