import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prostadenet/tiles.dart';

/// An opaque white image with grey squares painted on whole tiles.
/// training/test_tiles.py checks the same rules on the Python side.
Uint8List slide(int width, int height, [Map<(int, int), int> greys = const {}]) {
  final rgba = Uint8List(width * height * 4)..fillRange(0, width * height * 4, 255);
  for (final MapEntry(key: (column, row), value: grey) in greys.entries) {
    for (var y = row * tileSize; y < (row + 1) * tileSize && y < height; y++) {
      for (var x = column * tileSize; x < (column + 1) * tileSize && x < width; x++) {
        rgba.fillRange((y * width + x) * 4, (y * width + x) * 4 + 3, grey);
      }
    }
  }
  return rgba;
}

void main() {
  test('keeps the tiles with tissue, darkest first, and leaves out empty glass', () {
    final tiles = cutTiles(
      slide(3 * tileSize, 2 * tileSize, {(0, 0): 120, (2, 0): 60, (1, 1): 90, (2, 1): 252}),
      3 * tileSize,
      2 * tileSize,
    );
    expect([for (final tile in tiles) tile.first], [60, 90, 120]);
    expect(tiles.first.length, tileSize * tileSize * 3);
  });

  test('keeps at most $tileLimit tiles', () {
    final greys = {for (var i = 0; i < tileLimit + 4; i++) (i, 0): 200 - i};
    final width = (tileLimit + 4) * tileSize;
    final tiles = cutTiles(slide(width, tileSize, greys), width, tileSize);
    expect(tiles.length, tileLimit);
    expect((tiles.first.first, tiles.last.first), (200 - tileLimit - 3, 200 - 4));
  });

  test('fills a tile that hangs over the edge with white', () {
    final tiles = cutTiles(slide(tileSize + 10, 20, {(0, 0): 80, (1, 0): 0}), tileSize + 10, 20);
    // The second tile is black but only 10 pixels wide, so the first has more tissue.
    expect([for (final tile in tiles) tile.first], [80]);
    expect(tiles.single[20 * tileSize * 3], 255);
  });

  test('keeps red, green and blue in order', () {
    final rgba = Uint8List.fromList([
      for (var i = 0; i < tileSize * tileSize; i++) ...[200, 100, 150, 255],
    ]);
    expect(cutTiles(rgba, tileSize, tileSize).single.sublist(0, 6), [200, 100, 150, 200, 100, 150]);
  });

  test('treats a transparent background as white', () {
    final clear = Uint8List(2 * tileSize * tileSize * 4);
    for (var y = 0; y < tileSize; y++) {
      clear.fillRange(y * 2 * tileSize * 4, (y * 2 + 1) * tileSize * 4, 255);
      for (var x = 0; x < tileSize; x++) {
        clear[(y * 2 * tileSize + x) * 4] = 90;
      }
    }
    expect(cutTiles(clear, 2 * tileSize, tileSize).length, 1);
  });

  test('gives one tile for an image that is all white', () {
    expect(cutTiles(slide(600, 600), 600, 600).length, 1);
  });

  test('accepts an image of a single pixel', () {
    final tile = cutTiles(Uint8List.fromList([200, 100, 150, 255]), 1, 1).single;
    expect(tile.sublist(0, 6), [200, 100, 150, 255, 255, 255]);
  });
}
