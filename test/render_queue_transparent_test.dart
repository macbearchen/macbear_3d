import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:macbear_3d/src/renderer/render_queue.dart';
import 'package:vector_math/vector_math.dart';

/// Geometry without GPU buffers: real primitives create VBOs in their
/// constructor and need a live GL context, which a queue test must not.
class _FakeGeom extends M3Geom {}

void main() {
  group('transparent queue order', () {
    late M3Geom geom;
    late M3Material red;
    late M3Material blue;

    setUp(() {
      geom = _FakeGeom();
      red = M3Material()..alphaMode = M3AlphaMode.blend;
      blue = M3Material()..alphaMode = M3AlphaMode.blend;
    });

    M3RenderItem item(M3Material mtr, double distance) {
      final mesh = M3Mesh(geom, material: mtr);
      return M3RenderItem(
        entity: M3Entity(mesh: mesh),
        subMesh: mesh.subMeshes.first,
        worldMatrix: Matrix4.identity(),
        // depth is positive distance in front of the camera;
        // larger = farther.
        depth: distance,
      );
    }

    test('draws far-to-near and does not batch across order', () {
      final queue = M3RenderQueue()
        ..add(item(red, 1)) // near red
        ..add(item(blue, 5)) // mid blue
        ..add(item(red, 10)); // far red, same material as near

      queue.sortTransparent();
      queue.buildBatches(preserveOrder: true);

      expect(queue.items.map((i) => i.depth), [10, 5, 1]);
      expect(queue.batches.length, 3);
      expect(queue.batches.map((b) => b.items.single.depth), [10, 5, 1]);
    });

    test('consecutive same-material items still batch together', () {
      final queue = M3RenderQueue()
        ..add(item(red, 8))
        ..add(item(red, 9))
        ..add(item(blue, 1));

      queue.sortTransparent();
      queue.buildBatches(preserveOrder: true);

      expect(queue.batches.length, 2);
      expect(queue.batches.first.items.map((i) => i.depth), [9, 8]);
      expect(queue.batches.last.items.single.depth, 1);
    });

    test('opaque-style global batching is unchanged by default', () {
      final queue = M3RenderQueue()
        ..add(item(red, 1))
        ..add(item(blue, 5))
        ..add(item(red, 10));

      queue.buildBatches();

      expect(queue.batches.length, 2);
    });
  });
}
