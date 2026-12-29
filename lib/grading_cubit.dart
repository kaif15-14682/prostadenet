import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'content.dart';
import 'decode.dart';
import 'grader.dart';

/// An image to grade: a bundled [sample], or the user's own.
class Slide {
  const Slide(this.file, {this.sample});

  final Uint8List file;
  final Sample? sample;
}

enum Problem { unreadableImage, noCamera, noImage, networkUnavailable }

sealed class GradingState {
  const GradingState([this.slide]);

  final Slide? slide;
}

final class GradingIdle extends GradingState {
  const GradingIdle();
}

final class GradingRunning extends GradingState {
  const GradingRunning(super.slide);
}

final class GradingDone extends GradingState {
  const GradingDone(super.slide, this.grading);

  final Grading grading;
}

final class GradingFailed extends GradingState {
  const GradingFailed(this.problem);

  final Problem problem;
}

class GradingCubit extends Cubit<GradingState> {
  GradingCubit(this._grade) : super(const GradingIdle());

  final Future<Grading> Function(Uint8List file) _grade;

  /// The slide the user wants to see. Null when nothing is being graded.
  Slide? _wanted;

  /// Grades [slide]. If another one is still being graded, its result is dropped.
  Future<void> grade(Slide slide) async {
    final busy = _wanted != null;
    _wanted = slide;
    emit(GradingRunning(slide));
    if (busy) return;

    GradingState result;
    do {
      slide = _wanted!;
      result = await _result(slide);
    } while (_wanted != slide);
    _wanted = null;
    // A camera or gallery error may have taken over the screen by now.
    if (state is GradingRunning) emit(result);
  }

  Future<GradingState> _result(Slide slide) async {
    try {
      return GradingDone(slide, await _grade(slide.file));
    } on UnreadableImage {
      return const GradingFailed(Problem.unreadableImage);
    } catch (error, stack) {
      addError(error, stack);
      return const GradingFailed(Problem.networkUnavailable);
    }
  }

  void pickerFailed(ImageSource source) =>
      emit(GradingFailed(source == ImageSource.camera ? Problem.noCamera : Problem.noImage));
}
