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

  /// Grades [slide], unless another one is still being graded.
  Future<void> grade(Slide slide) async {
    if (state is GradingRunning) return;
    emit(GradingRunning(slide));
    try {
      emit(GradingDone(slide, await _grade(slide.file)));
    } on UnreadableImage {
      emit(const GradingFailed(Problem.unreadableImage));
    } catch (error, stack) {
      addError(error, stack);
      emit(const GradingFailed(Problem.networkUnavailable));
    }
  }

  void pickerFailed(ImageSource source) =>
      emit(GradingFailed(source == ImageSource.camera ? Problem.noCamera : Problem.noImage));
}
