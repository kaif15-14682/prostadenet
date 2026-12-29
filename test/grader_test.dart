import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prostadenet/grader.dart';

import 'fixtures/scores.dart';

/// Runs on the computer, and on a phone through integration_test/phone_test.dart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('gives every test slide the probabilities Python gives it', () async {
    final grader = await Grader.load();
    for (final MapEntry(key: id, value: expected) in pythonScores.entries) {
      final slide = await rootBundle.load('assets/samples/$id.png');
      final grading = await grader.grade(Uint8List.sublistView(slide));
      for (var grade = 0; grade < 6; grade++) {
        expect(grading.scores[grade], closeTo(expected[grade], 0.01), reason: '$id grade $grade');
      }
      expect((grading.cleaned!.width, grading.cleaned!.height), (224, 224));
    }
  });

  test('picks the most likely grade', () {
    expect(const Grading(scores: [0.1, 0.1, 0.5, 0.1, 0.1, 0.1]).grade, 2);
  });
}
