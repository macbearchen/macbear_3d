import 'dart:typed_data';

/// Result of comparing two RGBA pixel buffers (golden-image tests).
class M3PixelDiff {
  final int differingPixels;
  final int totalPixels;
  final int maxChannelDelta;
  const M3PixelDiff(this.differingPixels, this.totalPixels, this.maxChannelDelta);

  double get differingFraction => totalPixels == 0 ? 0 : differingPixels / totalPixels;

  /// Pass when at most [maxFraction] of pixels differ by more than
  /// [channelTolerance] in any channel (GPU/driver noise allowance).
  bool passes({double maxFraction = 0.001, int channelTolerance = 8}) =>
      differingFraction <= maxFraction;
}

/// Compares two same-sized RGBA buffers.
M3PixelDiff comparePixels(Uint8List a, Uint8List b, {int channelTolerance = 8}) {
  if (a.length != b.length) {
    throw ArgumentError('pixel buffer size mismatch: ${a.length} vs ${b.length}');
  }
  var differing = 0;
  var maxDelta = 0;
  for (var i = 0; i < a.length; i += 4) {
    var pixelDiffers = false;
    for (var c = 0; c < 4; c++) {
      final d = (a[i + c] - b[i + c]).abs();
      if (d > maxDelta) maxDelta = d;
      if (d > channelTolerance) pixelDiffers = true;
    }
    if (pixelDiffers) differing++;
  }
  return M3PixelDiff(differing, a.length ~/ 4, maxDelta);
}
