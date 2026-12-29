import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// The file could not be read as an image.
class UnreadableImage implements Exception {}

/// Premultiplied RGBA pixels.
typedef Pixels = ({Uint8List rgba, int width, int height});

/// Longest side kept. Many phones cannot hold a larger image on the graphics chip.
const _longestSide = 8192;

/// Most pixels kept, so an image takes at most 96 MB. A 48 megapixel photo needs 192 MB.
const _mostPixels = 24000000;

/// The size an image is read at. Slides keep their full size, because the network
/// learned from tissue at one fixed scale.
(int, int) fit(int width, int height) {
  final scale = math.min(
    _longestSide / math.max(width, height),
    math.sqrt(_mostPixels / (width * height)),
  );
  if (scale >= 1) return (width, height);
  return (math.max(1, (width * scale).round()), math.max(1, (height * scale).round()));
}

/// Decodes any image format the phone supports.
Future<Pixels> decode(Uint8List file) async {
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(file),
      getTargetSize: (width, height) {
        final (targetWidth, targetHeight) = fit(width, height);
        return ui.TargetImageSize(width: targetWidth, height: targetHeight);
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
