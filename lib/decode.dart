import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// The file could not be read as an image.
class UnreadableImage implements Exception {}

/// Premultiplied RGBA pixels.
typedef Pixels = ({Uint8List rgba, int width, int height});

/// Longest side kept. A 48 megapixel photo needs 190 MB at full size.
const _longestSide = 2048;

/// Decodes any image format the phone supports.
Future<Pixels> decode(Uint8List file) async {
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(file),
      getTargetSize: (width, height) {
        final scale = _longestSide / math.max(width, height);
        if (scale >= 1) return const ui.TargetImageSize();
        return ui.TargetImageSize(
          width: math.max(1, (width * scale).round()),
          height: math.max(1, (height * scale).round()),
        );
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final data = await image.toByteData();
    final pixels = (rgba: data!.buffer.asUint8List(), width: image.width, height: image.height);
    image.dispose();
    return pixels;
  } on Exception {
    throw UnreadableImage();
  }
}
