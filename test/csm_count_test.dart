import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';

void main() {
  group('csmCount', () {
    test('clamps to the 4 cascades the shadow shaders hold', () {
      final cam = M3Camera();
      cam.csmCount = 8;
      expect(cam.csmCount, 4);
      expect(cam.csmSplitDistances.length, 5);
    });

    test('clamps negative to 0 and clears splits', () {
      final cam = M3Camera();
      cam.csmCount = 2;
      expect(cam.csmSplitDistances.length, 3);
      cam.csmCount = -1;
      expect(cam.csmCount, 0);
      expect(cam.csmSplitDistances, isEmpty);
    });
  });
}
