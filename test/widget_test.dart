import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/main.dart';

void main() {
  testWidgets('MeasureArApp launches without crashing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MeasureArApp());
    expect(find.byType(MeasureArApp), findsOneWidget);
  });
}
