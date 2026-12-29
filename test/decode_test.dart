import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prostadenet/decode.dart';

void main() {
  test('gives RGBA pixels at full size', () async {
    final slide = await decode(File('test/fixtures/odd.png').readAsBytesSync());
    expect((slide.width, slide.height), (457, 301));
    expect(slide.rgba.length, 457 * 301 * 4);
  });

  test('shrinks a 48 megapixel photo so it fits in memory', () async {
    final photo = await decode(File('test/fixtures/photo_48mp.png').readAsBytesSync());
    expect((photo.width, photo.height), (2048, 1536));
  });

  test('reports a file that is not an image', () {
    final text = Uint8List.fromList('not an image'.codeUnits);
    expect(decode(text), throwsA(isA<UnreadableImage>()));
  });

  test('reports an empty file', () {
    expect(decode(Uint8List(0)), throwsA(isA<UnreadableImage>()));
  });

  test('reports a slide cut off half way through the download', () {
    final whole = File('test/fixtures/square.png').readAsBytesSync();
    expect(decode(whole.sublist(0, whole.length ~/ 2)), throwsA(isA<UnreadableImage>()));
  });
}
