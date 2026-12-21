import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:vector_math/vector_math.dart';

void main() {
  test('setLookat syncs frustum and rotation (#23)', () {
    final cam = M3Camera();
    cam.setViewport(0, 0, 800, 600);
    cam.setLookat(Vector3(0, 0, 10), Vector3.zero(), Vector3(0, 0, 1));
    final bounds = M3Bounding()
      ..aabb.min.setValues(-1, -1, -1)
      ..aabb.max.setValues(1, 1, 1)
      ..sphere.center.setZero()
      ..sphere.radius = 1;
    expect(cam.isVisible(bounds), isTrue);
    cam.setLookat(Vector3(0, 0, 10), Vector3(0, 0, 20), Vector3(0, 0, 1));
    expect(cam.isVisible(bounds), isFalse);
  });

  test('clone copies frustum state (#23)', () {
    final cam = M3Camera();
    cam.setViewport(0, 0, 800, 600);
    cam.setLookat(Vector3(0, 0, 10), Vector3.zero(), Vector3(0, 0, 1));
    final copy = cam.clone();
    final bounds = M3Bounding()
      ..aabb.min.setValues(-1, -1, -1)
      ..aabb.max.setValues(1, 1, 1)
      ..sphere.center.setZero()
      ..sphere.radius = 1;
    expect(copy.isVisible(bounds), isTrue);
  });

  test('updateClipSpace does not zero csmCount (#23)', () {
    final cam = M3Camera();
    cam.setViewport(0, 0, 800, 600);
    cam.csmCount = 4;
    cam.updateClipSpace(Plane.components(0, 0, 1, 0));
    expect(cam.csmCount, 4);
  });
}
