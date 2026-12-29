import 'dart:math' as math;
import 'dart:typed_data';

/// Width and height the network expects.
const inputSize = 224;

/// Cleans an image the way training/preprocess.py does: shrink, median filter,
/// morphological opening, then CLAHE on brightness.
///
/// Takes premultiplied RGBA and returns 224x224 RGB. Transparent areas become
/// white, like the empty glass around a biopsy.
Uint8List preprocess(Uint8List rgba, int width, int height) {
  var image = _shrink(rgba, width, height);
  image = _pickFromNeighbours(image, 4); // median of nine
  image = _pickFromNeighbours(image, 0); // opening: darkest of nine,
  image = _pickFromNeighbours(image, 8); // then brightest of nine
  return _liftContrast(image);
}

/// Averages the source pixels each output pixel covers.
Uint8List _shrink(Uint8List rgba, int width, int height) {
  final columns = _coverage(width);
  final rows = _coverage(height);
  final narrow = Float64List(height * inputSize * 3);
  for (var y = 0, out = 0; y < height; y++) {
    for (final (first, weights) in columns) {
      for (var channel = 0; channel < 3; channel++) {
        var sum = 0.0;
        for (var i = 0; i < weights.length; i++) {
          final pixel = (y * width + first + i) * 4;
          sum += weights[i] * (rgba[pixel + channel] + 255 - rgba[pixel + 3]);
        }
        narrow[out++] = sum;
      }
    }
  }
  final result = Uint8List(inputSize * inputSize * 3);
  const rowLength = inputSize * 3;
  for (var y = 0, out = 0; y < inputSize; y++) {
    final (first, weights) = rows[y];
    for (var x = 0; x < rowLength; x++) {
      var sum = 0.0;
      for (var i = 0; i < weights.length; i++) {
        sum += weights[i] * narrow[(first + i) * rowLength + x];
      }
      result[out++] = _round(sum);
    }
  }
  return result;
}

/// For each output pixel: the first source pixel it covers, and the share of the
/// average that each covered pixel gets.
List<(int, List<double>)> _coverage(int source) {
  final scale = source / inputSize;
  return List.generate(inputSize, (i) {
    final from = i * scale;
    final to = math.min(from + scale, source.toDouble());
    return (
      from.floor(),
      [for (var s = from.floor(); s < to; s++) (math.min(s + 1, to) - math.max(s, from)) / scale],
    );
  });
}

/// Sorts each pixel's 3x3 neighbourhood per channel and keeps the value at [rank].
Uint8List _pickFromNeighbours(Uint8List image, int rank) {
  final result = Uint8List(image.length);
  final nine = Uint8List(9);
  const last = inputSize - 1;
  for (var y = 0, out = 0; y < inputSize; y++) {
    for (var x = 0; x < inputSize; x++) {
      for (var channel = 0; channel < 3; channel++) {
        for (var i = 0; i < 9; i++) {
          final row = (y + i ~/ 3 - 1).clamp(0, last);
          final column = (x + i % 3 - 1).clamp(0, last);
          nine[i] = image[(row * inputSize + column) * 3 + channel];
        }
        nine.sort();
        result[out++] = nine[rank];
      }
    }
  }
  return result;
}

/// Contrast limited adaptive histogram equalisation, following OpenCV's version
/// with a clip limit of 2 and 8x8 tiles. Shifts red, green and blue together so
/// the stain keeps its colour.
Uint8List _liftContrast(Uint8List image) {
  const tiles = 8, tile = inputSize ~/ tiles, area = tile * tile;
  final grey = Uint8List(inputSize * inputSize);
  for (var i = 0; i < grey.length; i++) {
    final r = image[i * 3], g = image[i * 3 + 1], b = image[i * 3 + 2];
    grey[i] = (r * 9798 + g * 19235 + b * 3735 + 16384) >> 15;
  }

  final curves = List.generate(tiles * tiles, (t) {
    final counts = Int32List(256);
    final top = t ~/ tiles * tile, left = t % tiles * tile;
    for (var y = top; y < top + tile; y++) {
      for (var x = left; x < left + tile; x++) {
        counts[grey[y * inputSize + x]]++;
      }
    }
    const limit = 2 * area ~/ 256;
    var spare = 0;
    for (var v = 0; v < 256; v++) {
      if (counts[v] > limit) {
        spare += counts[v] - limit;
        counts[v] = limit;
      }
    }
    for (var v = 0; v < 256; v++) {
      counts[v] += spare ~/ 256;
    }
    var rest = spare % 256;
    final step = rest == 0 ? 256 : math.max(256 ~/ rest, 1);
    for (var v = 0; v < 256 && rest > 0; v += step, rest--) {
      counts[v]++;
    }
    final curve = Uint8List(256);
    for (var v = 0, sum = 0; v < 256; v++) {
      sum += counts[v];
      curve[v] = _round(sum * 255 / area);
    }
    return curve;
  });

  // Where a pixel sits between the centres of its two nearest tiles.
  final between = List.generate(inputSize, (i) {
    final position = i / tile - 0.5;
    final before = position.floor();
    return (math.max(before, 0), math.min(before + 1, tiles - 1), position - before);
  });
  final result = Uint8List(image.length);
  for (var y = 0, i = 0; y < inputSize; y++) {
    final (above, below, down) = between[y];
    for (var x = 0; x < inputSize; x++, i++) {
      final (before, after, across) = between[x];
      final v = grey[i];
      final upper =
          curves[above * tiles + before][v] * (1 - across) +
          curves[above * tiles + after][v] * across;
      final lower =
          curves[below * tiles + before][v] * (1 - across) +
          curves[below * tiles + after][v] * across;
      final change = _round(upper * (1 - down) + lower * down) - v;
      for (var channel = i * 3; channel < i * 3 + 3; channel++) {
        result[channel] = (image[channel] + change).clamp(0, 255);
      }
    }
  }
  return result;
}

/// Rounds halves to the even neighbour, as OpenCV does.
int _round(double value) {
  final down = value.floor();
  final rest = value - down;
  return rest > 0.5 || (rest == 0.5 && down.isOdd) ? down + 1 : down;
}
