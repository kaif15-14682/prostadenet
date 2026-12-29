import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prostadenet/app.dart';
import 'package:prostadenet/content.dart';
import 'package:prostadenet/decode.dart';
import 'package:prostadenet/grader.dart';

/// Stands in for the phone's gallery and camera.
class FakePicker extends ImagePickerPlatform {
  XFile? picked;
  Exception? failure;
  LostDataResponse lost = LostDataResponse.empty();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => failure == null ? picked : throw failure!;

  @override
  Future<LostDataResponse> getLostData() async => lost;
}

void main() {
  const grading = Grading(scores: [0.02, 0.03, 0.05, 0.1, 0.6, 0.2]);
  const report = TestReport(
    slides: 1062,
    accuracy: 0.412,
    low: 0.381,
    high: 0.443,
    withinOne: 0.704,
    guessing: 0.273,
    kappa: 0.482,
  );
  late List<Sample> samples;
  late FakePicker picker;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    samples = await loadSamples();
    // Real letter widths, so the large-text test means something.
    final font = FontLoader('IBM Plex Sans')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSans-SemiBold.ttf'));
    await font.load();
  });

  setUp(() => ImagePickerPlatform.instance = picker = FakePicker());

  Future<void> open(
    WidgetTester tester, {
    Future<Grading> Function(Uint8List)? grade,
    Size phone = const Size(360, 800),
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = phone;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProstadeNetApp(samples: samples, report: report, grade: grade ?? (_) async => grading),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('opens with the first test slide graded', (tester) async {
    await open(tester);
    expect(find.text('Grade 4'), findsOneWidget);
    expect(find.text('Corresponds to Gleason 8. Confidence: 60%.'), findsOneWidget);
    expect(find.text('The pathologist assigned grade 0. Difference: 4.'), findsOneWidget);
    expect(find.text('Research prototype. Not for diagnostic use.'), findsOneWidget);
    expect(
      find.text('Matched the pathologist on 41% of 1,062 test slides excluded from training.'),
      findsOneWidget,
    );
    for (final share in ['2%', '3%', '5%', '10%', '60%', '20%']) {
      expect(find.text(share), findsOneWidget);
    }
  });

  testWidgets('says when the network and the pathologist agree', (tester) async {
    await open(tester, grade: (_) async => const Grading(scores: [0.5, 0.1, 0.1, 0.1, 0.1, 0.1]));
    expect(find.text('Corresponds to no cancer. Confidence: 50%.'), findsOneWidget);
    expect(find.text('The pathologist also assigned grade 0.'), findsOneWidget);
  });

  testWidgets('never rounds up to completely sure', (tester) async {
    await open(tester, grade: (_) async => const Grading(scores: [0.997, 0.003, 0, 0, 0, 0]));
    expect(find.text('Corresponds to no cancer. Confidence: >99%.'), findsOneWidget);
    expect(find.text('>99%'), findsOneWidget);
  });

  testWidgets('grades another test slide when it is tapped', (tester) async {
    await open(tester);
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('Test slide 12'),
      200,
      scrollable: find.byWidgetPredicate(
        (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    await tap(tester, find.bySemanticsLabel('Test slide 12'));
    expect(find.text('The pathologist assigned grade 5. Difference: 1.'), findsOneWidget);
  });

  testWidgets('says that grading takes a few seconds', (tester) async {
    final second = Completer<Grading>();
    final results = [Future.value(grading), second.future];
    await open(tester, grade: (_) => results.removeAt(0));
    await tap(tester, find.bySemanticsLabel('Test slide 2'));
    expect(find.text('Analysis on this phone takes a few seconds.'), findsOneWidget);
    expect(find.text('Grade 4'), findsNothing);

    second.complete(grading);
    await tester.pumpAndSettle();
    expect(find.text('Grade 4'), findsOneWidget);
  });

  testWidgets('grades my own image and warns what it cannot know', (tester) async {
    picker.picked = XFile.fromData(Uint8List(0));
    await open(tester);
    await tap(tester, find.text('Choose image'));
    expect(find.text('Grade 4'), findsOneWidget);
    expect(find.textContaining('The pathologist'), findsNothing);
    expect(find.textContaining('cannot verify that it shows prostate tissue'), findsOneWidget);
    expect(find.textContaining('about 2\u00A0µm per pixel'), findsOneWidget);
    expect(find.text('Your image'), findsOneWidget);
    expect(find.text('Slide'), findsNothing);
  });

  testWidgets('keeps the current slide when I cancel', (tester) async {
    await open(tester);
    await tap(tester, find.text('Take photo'));
    expect(find.text('The pathologist assigned grade 0. Difference: 4.'), findsOneWidget);
  });

  testWidgets('explains an unreadable file, then carries on', (tester) async {
    picker.picked = XFile.fromData(Uint8List(0));
    await open(tester, grade: (file) async => file.isEmpty ? throw UnreadableImage() : grading);
    await tap(tester, find.text('Choose image'));
    expect(
      find.text('The file could not be read as an image. Choose a PNG or JPEG.'),
      findsOneWidget,
    );
    await tap(tester, find.bySemanticsLabel('Test slide 2'));
    expect(find.text('Grade 4'), findsOneWidget);
  });

  testWidgets('explains a missing camera', (tester) async {
    picker.failure = PlatformException(code: 'no_available_camera');
    await open(tester);
    await tap(tester, find.text('Take photo'));
    expect(find.text('The camera could not be opened. Choose an image instead.'), findsOneWidget);
  });

  testWidgets('explains an image the gallery cannot hand over', (tester) async {
    picker.failure = PlatformException(code: 'no_valid_image_uri');
    await open(tester);
    await tap(tester, find.text('Choose image'));
    expect(find.text('The image could not be opened. Choose another one.'), findsOneWidget);
  });

  testWidgets('ignores a second tap while the gallery is opening', (tester) async {
    picker.failure = PlatformException(code: 'already_active');
    await open(tester);
    await tap(tester, find.text('Choose image'));
    expect(find.text('Grade 4'), findsOneWidget);
  });

  test('carries the licences of the font, the AI engine and the network', () async {
    final names = await bundledLicences().map((licence) => licence.packages.single).toList();
    expect(names, [
      'IBM Plex Sans',
      'LiteRT',
      'LiteRT third-party code',
      'EfficientNetV2 starting weights',
    ]);
  });

  testWidgets('explains a phone the network cannot run on', (tester) async {
    await open(tester, grade: (_) async => throw UnsupportedError('no library'));
    expect(find.text('The network cannot run on this phone.'), findsOneWidget);
  });

  testWidgets('recovers a photo taken while Android had closed the app', (tester) async {
    final photo = XFile.fromData(Uint8List(0));
    picker.lost = LostDataResponse(file: photo, files: [photo], type: RetrieveType.image);
    await open(tester);
    expect(find.textContaining('cannot verify that it shows prostate tissue'), findsOneWidget);
  });

  testWidgets('shows how it was tested', (tester) async {
    await open(tester);
    await tap(tester, find.text('About'));
    expect(
      find.textContaining('BSc research at Daffodil International University'),
      findsOneWidget,
    );
    expect(find.text('41% (38% to 44%)'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);
    expect(find.text('27%'), findsOneWidget);
    expect(find.text('0.48'), findsOneWidget);
  });

  testWidgets('fits double-size text on a small phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    // Flutter fails a test by itself when anything overflows.
    await open(
      tester,
      grade: (file) async => file.isEmpty ? throw UnreadableImage() : grading,
      phone: const Size(320, 568),
    );
    picker.picked = XFile.fromData(Uint8List(0));
    await tap(tester, find.text('Choose image'));
    await tap(tester, find.text('About'));
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
  });
}
