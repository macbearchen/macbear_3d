import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:macbear_3d/src/m3_internal.dart';

void main() {
  group('Per-item / per-batch light merging (max batching)', () {
    test('M3PointLightManager and M3SpotLightManager expose 32 scene / 8 active limits', () {
      expect(M3PointLightManager.maxSceneLights, 32);
      expect(M3PointLightManager.maxActiveLights, 8);
      expect(M3SpotLightManager.maxSceneLights, 32);
      expect(M3SpotLightManager.maxActiveLights, 8);
    });

    test('M3RenderBatch.addItem deduplicates and caps merged lights at 8 + 8', () {
      final geom = M3BoxGeom(1.0, 1.0, 1.0);
      final mtr = M3Material();
      final subMesh = M3SubMesh(geom, material: mtr);
      final mesh = M3Mesh(geom, material: mtr);

      final pointPool = List.generate(12, (i) {
        final l = M3PointLight();
        l.position = Vector3(i.toDouble(), 0, 0);
        return l;
      });
      final spotPool = List.generate(12, (i) {
        final l = M3SpotLight();
        l.position = Vector3(i.toDouble(), 2, 0);
        return l;
      });
      // Mark one late light as shadow-casting so it must be retained over non-shadow lights.
      pointPool[10].castShadow = true;
      spotPool[10].castShadow = true;

      final e1 = M3Entity(mesh: mesh);
      final item1 = M3RenderItem(entity: e1, subMesh: subMesh, worldMatrix: Matrix4.identity(), depth: 1.0)
        ..pointLights.addAll(pointPool.sublist(0, 6))
        ..spotLights.addAll(spotPool.sublist(0, 6));

      final e2 = M3Entity(mesh: mesh);
      final item2 = M3RenderItem(entity: e2, subMesh: subMesh, worldMatrix: Matrix4.identity(), depth: 2.0)
        ..pointLights.addAll(pointPool.sublist(4, 11)) // overlaps 4,5 + adds 6..10
        ..spotLights.addAll(spotPool.sublist(4, 11));

      final queue = M3RenderQueue()
        ..add(item1)
        ..add(item2);
      queue.buildBatches();

      expect(queue.batches.length, 1);
      final batch = queue.batches.first;
      expect(batch.items.length, 2);
      expect(batch.pointLights.length, 8);
      expect(batch.spotLights.length, 8);
      expect(batch.pointLights.contains(pointPool[10]), isTrue);
      expect(batch.spotLights.contains(spotPool[10]), isTrue);
    });
  });
}
