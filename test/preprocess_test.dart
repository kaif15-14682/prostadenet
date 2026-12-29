import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:prostadenet/decode.dart';
import 'package:prostadenet/preprocess.dart';

void main() {
  for (final name in ['square', 'odd']) {
    test('cleans the $name slide like the training code does', () async {
      final slide = await decode(File('test/fixtures/$name.png').readAsBytesSync());
      final expected = await decode(File('test/fixtures/${name}_cleaned.png').readAsBytesSync());

      final cleaned = preprocess(slide.rgba, slide.width, slide.height);

      expect(cleaned.length, 224 * 224 * 3);
      // OpenCV shrinks in 32-bit floats, so about 1 value in 1000 rounds the other
      // way, and the contrast step can stretch that to 3 levels out of 255.
      var different = 0;
      for (var pixel = 0; pixel < 224 * 224; pixel++) {
        for (var channel = 0; channel < 3; channel++) {
          final gap = cleaned[pixel * 3 + channel] - expected.rgba[pixel * 4 + channel];
          expect(gap.abs(), lessThanOrEqualTo(3));
          if (gap != 0) different++;
        }
      }
      expect(different / cleaned.length, lessThan(0.01));
    });
  }

  test('treats a transparent background as white', () {
    final clear = preprocess(Uint8List(300 * 300 * 4), 300, 300);
    final white = preprocess(Uint8List(300 * 300 * 4)..fillRange(0, 360000, 255), 300, 300);
    expect(clear, white);
  });

  test('accepts an image smaller than the network input', () {
    final dot = Uint8List.fromList([200, 100, 150, 255]);
    expect(preprocess(dot, 1, 1).length, 224 * 224 * 3);
  });
}
