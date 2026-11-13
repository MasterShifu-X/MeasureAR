import 'package:flutter_test/flutter_test.dart';
import 'package:measure_ar/main.dart';

void main() {
  testWidgets('MeasureArFeasibilityApp launches without crashing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MeasureArFeasibilityApp());
    expect(find.byType(MeasureArFeasibilityApp), findsOneWidget);
  });
}
