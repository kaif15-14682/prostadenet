import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prostadenet/decode.dart';

void main() {
  Uint8List slide() =>
      File('assets/samples/00412139e6b04d1e1cee8421f38f6e90.jpg').readAsBytesSync();

  test('gives RGBA pixels at full size', () async {
    final pixels = await decode(slide());
    expect((pixels.width, pixels.height), (1608, 4568));
    expect(pixels.rgba.length, 1608 * 4568 * 4);
  });

  test('shrinks a 48 megapixel photo so it fits in memory', () async {
    final photo = await decode(File('test/fixtures/photo_48mp.png').readAsBytesSync());
    expect(photo.width * photo.height, closeTo(24e6, 1e4));
    expect(photo.width / photo.height, closeTo(4 / 3, 0.001));
  });

  test('keeps a slide of 8192 pixels at full size', () {
    expect(fit(2296, 8192), (2296, 8192));
  });

  test('shrinks a longer slide, because phones cannot draw it', () {
    expect(fit(16384, 1000), (8192, 500));
    expect(fit(30000, 1), (8192, 1));
  });

  test('reports a file that is not an image', () {
    final text = Uint8List.fromList('not an image'.codeUnits);
    expect(decode(text), throwsA(isA<UnreadableImage>()));
  });

  test('reports an empty file', () {
    expect(decode(Uint8List(0)), throwsA(isA<UnreadableImage>()));
  });

  test('reports a slide cut off half way through the download', () {
    final whole = slide();
    expect(decode(whole.sublist(0, whole.length ~/ 2)), throwsA(isA<UnreadableImage>()));
  });
}
