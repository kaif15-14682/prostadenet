import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:prostadenet/content.dart';
import 'package:prostadenet/decode.dart';
import 'package:prostadenet/grader.dart';
import 'package:prostadenet/grading_cubit.dart';

void main() {
  final slide = Slide(Uint8List(0), sample: const Sample('a', 3));
  const grading = Grading(scores: [0, 0, 0, 1, 0, 0]);

  test('shows progress, then the grade', () {
    final cubit = GradingCubit((_) async => grading);
    expectLater(
      cubit.stream,
      emitsInOrder([
        isA<GradingRunning>().having((s) => s.slide, 'slide', slide),
        isA<GradingDone>()
            .having((s) => s.slide, 'slide', slide)
            .having((s) => s.grading, 'grading', grading),
      ]),
    );
    cubit.grade(slide);
  });

  test('says so when the file is not an image, and can be used again', () async {
    var broken = true;
    final cubit = GradingCubit((_) async => broken ? throw UnreadableImage() : grading);

    await cubit.grade(slide);
    expect(
      cubit.state,
      isA<GradingFailed>().having((s) => s.problem, 'problem', Problem.unreadableImage),
    );

    broken = false;
    await cubit.grade(slide);
    expect(cubit.state, isA<GradingDone>());
  });

  test('says so when the network cannot run on this phone', () async {
    final cubit = GradingCubit((_) async => throw UnsupportedError('no library'));
    await cubit.grade(slide);
    expect(
      cubit.state,
      isA<GradingFailed>().having((s) => s.problem, 'problem', Problem.networkUnavailable),
    );
  });

  test('moves on to the slide tapped last', () async {
    final runs = <Completer<Grading>>[];
    final cubit = GradingCubit((_) => (runs..add(Completer())).last.future);
    final third = Slide(Uint8List(0));

    final done = cubit.grade(slide);
    await cubit.grade(Slide(Uint8List(0)));
    await cubit.grade(third);
    expect(cubit.state, isA<GradingRunning>().having((s) => s.slide, 'slide', third));

    // The first result is dropped, and the second slide is never graded.
    runs.single.complete(const Grading(scores: [1, 0, 0, 0, 0, 0]));
    await pumpEventQueue();
    expect(cubit.state, isA<GradingRunning>());
    expect(runs.length, 2);

    runs.last.complete(grading);
    await done;
    expect(
      cubit.state,
      isA<GradingDone>()
          .having((s) => s.slide, 'slide', third)
          .having((s) => s.grading, 'grading', grading),
    );
  });

  test('keeps a camera error on screen when an older grading ends', () async {
    final run = Completer<Grading>();
    final cubit = GradingCubit((_) => run.future);

    final done = cubit.grade(slide);
    cubit.pickerFailed(ImageSource.camera);
    run.complete(grading);
    await done;

    expect(cubit.state, isA<GradingFailed>().having((s) => s.problem, 'problem', Problem.noCamera));
  });
}
