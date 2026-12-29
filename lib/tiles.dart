import 'dart:math' as math;
import 'dart:typed_data';

/// Width and height of a tile. The network reads one tile at a time.
const tileSize = 256;

/// The most tiles read from one slide.
const tileLimit = 36;

/// A tile whose average is closer to white than this many levels is empty glass.
const _emptyGlass = 5;

/// Cuts an image into tiles and keeps the ones with the most tissue, darkest first.
///
/// Takes premultiplied RGBA and returns RGB. training/tiles.py does the same.
/// Transparent areas count as white, like the empty glass around a biopsy.
List<Uint8List> cutTiles(Uint8List rgba, int width, int height) {
  final columns = (width / tileSize).ceil();
  final darkness = List.filled(columns * (height / tileSize).ceil(), 0);
  for (var y = 0, i = 0; y < height; y++) {
    final row = y ~/ tileSize * columns;
    for (var x = 0; x < width; x++, i += 4) {
      darkness[row + x ~/ tileSize] += 3 * rgba[i + 3] - rgba[i] - rgba[i + 1] - rgba[i + 2];
    }
  }

  // Dart's sort can swap equal tiles, so the position decides between them.
  final darkestFirst = List.generate(darkness.length, (i) => i)
    ..sort((a, b) => darkness[a] == darkness[b] ? a - b : darkness[b] - darkness[a]);
  const enough = _emptyGlass * tileSize * tileSize * 3;
  final tissue = darkestFirst.where((i) => darkness[i] > enough).take(tileLimit).toList();
  return [
    for (final i in tissue.isEmpty ? darkestFirst.take(1) : tissue)
      _copy(rgba, width, height, i % columns * tileSize, i ~/ columns * tileSize),
  ];
}

/// One tile as RGB. The part beyond the edge of the image is white.
Uint8List _copy(Uint8List rgba, int width, int height, int left, int top) {
  final tile = Uint8List(tileSize * tileSize * 3)..fillRange(0, tileSize * tileSize * 3, 255);
  final right = math.min(left + tileSize, width);
  for (var y = top; y < math.min(top + tileSize, height); y++) {
    var from = (y * width + left) * 4;
    var to = (y - top) * tileSize * 3;
    for (var x = left; x < right; x++, from += 4) {
      final clear = 255 - rgba[from + 3];
      tile[to++] = rgba[from] + clear;
      tile[to++] = rgba[from + 1] + clear;
      tile[to++] = rgba[from + 2] + clear;
    }
  }
  return tile;
}
