import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';

void main() {
  test('identical buffers pass', () {
    final a = Uint8List.fromList([255, 0, 0, 255, 0, 255, 0, 255]);
    final d = comparePixels(a, Uint8List.fromList(a));
    expect(d.differingPixels, 0);
    expect(d.passes(), isTrue);
  });

  test('tolerance absorbs small deltas, catches large', () {
    final a = Uint8List.fromList([100, 100, 100, 255]);
    expect(comparePixels(a, Uint8List.fromList([105, 100, 100, 255])).differingPixels, 0);
    final d = comparePixels(a, Uint8List.fromList([200, 100, 100, 255]));
    expect(d.differingPixels, 1);
    expect(d.maxChannelDelta, 100);
    expect(d.passes(), isFalse);
  });

  test('size mismatch throws', () {
    expect(() => comparePixels(Uint8List(4), Uint8List(8)), throwsArgumentError);
  });
}
