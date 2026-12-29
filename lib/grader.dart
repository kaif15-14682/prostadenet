import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_litert/flutter_litert.dart';

import 'decode.dart';
import 'preprocess.dart';

/// What the network made of one image.
class Grading {
  const Grading({required this.scores, this.cleaned});

  /// Probability of each grade, 0 to 5.
  final List<double> scores;

  /// The 224x224 RGB image the network was given.
  final ui.Image? cleaned;

  int get grade {
    var best = 0;
    for (var i = 1; i < scores.length; i++) {
      if (scores[i] > scores[best]) best = i;
    }
    return best;
  }
}

/// Runs ProstadeNet on the phone.
class Grader {
  Grader._(this._network);

  final Interpreter _network;

  static Future<Grader> load() async => Grader._(
    await Interpreter.fromAsset('assets/model/prostadenet.tflite')
      ..allocateTensors(),
  );

  /// Throws [UnreadableImage] if [file] is not an image.
  Future<Grading> grade(Uint8List file) async {
    final (:rgba, :width, :height) = await decode(file);
    final address = _network.address;
    // Clean-up and network take long enough to freeze the screen, so both run
    // away from the main thread.
    final (cleaned, scores) = await Isolate.run(() {
      final cleaned = preprocess(rgba, width, height);
      final input = Float32List(cleaned.length)..setAll(0, cleaned.map((v) => v.toDouble()));
      final output = [List.filled(6, 0.0)];
      Interpreter.fromAddress(address).run(input.buffer, output);
      return (cleaned, output.first);
    });
    return Grading(scores: scores, cleaned: await _picture(cleaned));
  }
}

Future<ui.Image> _picture(Uint8List rgb) {
  final rgba = Uint8List(inputSize * inputSize * 4)..fillRange(0, inputSize * inputSize * 4, 255);
  for (var i = 0; i < inputSize * inputSize; i++) {
    rgba.setRange(i * 4, i * 4 + 3, rgb, i * 3);
  }
  final picture = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, inputSize, inputSize, ui.PixelFormat.rgba8888, picture.complete);
  return picture.future;
}
