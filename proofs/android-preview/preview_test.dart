import 'package:flutter_test/flutter_test.dart';
import 'package:v3preview/main.dart';

void main() {
  testWidgets('shows no fabricated results before execution and displays returned data', (tester) async {
    int calls = 0;
    await tester.pumpWidget(PreviewApp(run: () async {
      calls++;
      return {'a': 8, 'b': 10, 'sales': 1, 'lines': 4, 'balance': 0, 'outbox': 1};
    }));
    expect(find.text('—'), findsWidgets);
    await tester.tap(find.text('تشغيل تجربة البيع'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('اجتازت التجربة المحلية الفحوص المحددة'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('—'), findsNothing);
  });
  testWidgets('failure does not display a success or stale metrics', (tester) async {
    await tester.pumpWidget(PreviewApp(run: () async => throw StateError('test')));
    await tester.tap(find.text('تشغيل تجربة البيع'));
    await tester.pumpAndSettle();
    expect(find.text('تعذر اجتياز التجربة المحلية. لا توجد نتيجة نجاح معتمدة.'), findsOneWidget);
    expect(find.text('اجتازت التجربة المحلية الفحوص المحددة'), findsNothing);
  });
}
