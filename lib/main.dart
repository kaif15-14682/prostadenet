import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'content.dart';
import 'grader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(bundledLicences);
  late final grader = Grader.load();
  runApp(
    ProstadeNetApp(
      samples: await loadSamples(),
      report: await loadReport(),
      grade: (file) async => (await grader).grade(file),
    ),
  );
}
