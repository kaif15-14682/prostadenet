import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What each ISUP grade stands for, as in "Corresponds to Gleason 3+3".
const gradeMeanings = [
  'no cancer',
  'Gleason 3+3',
  'Gleason 3+4',
  'Gleason 4+3',
  'Gleason 8',
  'Gleason 9 or 10',
];

/// A bundled biopsy the network never saw in training.
class Sample {
  const Sample(this.id, this.grade);

  final String id;

  /// The pathologist's grade.
  final int grade;

  String get asset => 'assets/samples/$id.jpg';
}

Future<List<Sample>> loadSamples() async {
  final rows = jsonDecode(await rootBundle.loadString('assets/samples/samples.json')) as List;
  return [for (final row in rows) Sample(row['id'] as String, row['grade'] as int)];
}

/// How the network did on slides it had never seen. Written by training/export.py.
class TestReport {
  const TestReport({
    required this.slides,
    required this.accuracy,
    required this.low,
    required this.high,
    required this.withinOne,
    required this.guessing,
    required this.kappa,
  });

  final int slides;
  final double accuracy, low, high, withinOne, guessing, kappa;
}

Future<TestReport> loadReport() async {
  final json = jsonDecode(await rootBundle.loadString('assets/model/metrics.json')) as Map;
  double number(String key) => (json[key] as num).toDouble();
  return TestReport(
    slides: json['test_images'] as int,
    accuracy: number('accuracy'),
    low: number('accuracy_low'),
    high: number('accuracy_high'),
    withinOne: number('within_one_grade'),
    guessing: number('always_guess_commonest'),
    kappa: number('kappa'),
  );
}

/// Licences that Flutter does not collect by itself.
Stream<LicenseEntry> bundledLicences() async* {
  for (final (name, file) in const [
    ('IBM Plex Sans', 'ibm_plex_sans'),
    ('LiteRT', 'litert'),
    ('LiteRT third-party code', 'litert_third_party'),
    ('EfficientNetV2 starting weights', 'efficientnetv2'),
  ]) {
    final text = await rootBundle.loadString('assets/licences/$file.txt');
    yield LicenseEntryWithLineBreaks([name], text);
  }
}

/// 0.694 as "69%". Only a full 1 becomes "100%".
String percent(double share) => share < 1 && share >= 0.995 ? '>99%' : '${(share * 100).round()}%';

/// 1062 as "1,062".
String thousands(int number) => '$number'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
