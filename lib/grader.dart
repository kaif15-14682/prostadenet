import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_litert/flutter_litert.dart';

import 'decode.dart';
import 'tiles.dart';

/// What the network made of one image.
class Grading {
  const Grading({required this.scores, this.tiles});

  /// Probability of each grade, 0 to 5.
  final List<double> scores;

  /// The tiles the network read, side by side in one square picture.
  final ui.Image? tiles;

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
    await Interpreter.fromAsset(
      'assets/model/prostadenet.tflite',
      options: InterpreterOptions()..threads = 4,
    ),
  );

  /// Throws [UnreadableImage] if [file] is not an image.
  Future<Grading> grade(Uint8List file) async {
    final (:rgba, :width, :height) = await decode(file);
    final address = _network.address;
    // Reading the tiles takes a second or more, so it runs away from the main thread.
    final (picture, scores) = await Isolate.run(() {
      final tiles = cutTiles(rgba, width, height);
      return (_sideBySide(tiles), _read(Interpreter.fromAddress(address), tiles));
    });
    return Grading(scores: scores, tiles: await _show(picture));
  }
}

/// The network scores each tile. The slide gets the average of its tiles, turned into
/// probabilities.
List<double> _read(Interpreter network, List<Uint8List> tiles) {
  final input = Float32List(tileSize * tileSize * 3);
  final output = [List.filled(6, 0.0)];
  final slide = List.filled(6, 0.0);
  for (final tile in tiles) {
    for (var i = 0; i < input.length; i++) {
      input[i] = tile[i].toDouble();
    }
    network.run(input.buffer, output);
    for (var grade = 0; grade < 6; grade++) {
      slide[grade] += output.first[grade] / tiles.length;
    }
  }
  final top = slide.reduce(math.max);
  final weights = [for (final score in slide) math.exp(score - top)];
  final total = weights.reduce((a, b) => a + b);
  return [for (final weight in weights) weight / total];
}

const _perRow = 6, _gap = 16;
const _side = _perRow * (tileSize + _gap) - _gap;

/// RGBA pixels of a white square with the tiles in rows of six.
Uint8List _sideBySide(List<Uint8List> tiles) {
  final sheet = Uint8List(_side * _side * 4)..fillRange(0, _side * _side * 4, 255);
  for (final (i, tile) in tiles.indexed) {
    final left = i % _perRow * (tileSize + _gap), top = i ~/ _perRow * (tileSize + _gap);
    for (var y = 0, from = 0; y < tileSize; y++) {
      var to = ((top + y) * _side + left) * 4;
      for (var x = 0; x < tileSize; x++, to += 4) {
        sheet[to] = tile[from++];
        sheet[to + 1] = tile[from++];
        sheet[to + 2] = tile[from++];
      }
    }
  }
  return sheet;
}

Future<ui.Image> _show(Uint8List rgba) {
  final picture = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, _side, _side, ui.PixelFormat.rgba8888, picture.complete);
  return picture.future;
}
