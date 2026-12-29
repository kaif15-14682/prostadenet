import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:prostadenet/main.dart' as app;

import '../test/grader_test.dart' as grader;

/// flutter test integration_test
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  grader.main();

  testWidgets('opens with the first test slide graded', (tester) async {
    await app.main();
    for (
      var i = 0;
      i < 100 && find.textContaining('The pathologist said').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('The pathologist said'), findsOneWidget);
  });
}
