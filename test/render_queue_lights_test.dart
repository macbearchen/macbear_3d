import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/m3_internal.dart';

void main() {
  group('Per-instance light indices and batching', () {
    test('M3PointLightManager and M3SpotLightManager expose 32 scene / 8 active limits', () {
      expect(M3PointLightManager.maxSceneLights, 32);
      expect(M3PointLightManager.maxActiveLights, 8);
      expect(M3SpotLightManager.maxSceneLights, 32);
      expect(M3SpotLightManager.maxActiveLights, 8);
    });

    test('M3RenderQueue.buildBatches groups same-material items with per-item light indices', () {
      final geom = M3BoxGeom(1.0, 1.0, 1.0);
      final mtr = M3Material();
      final subMesh = M3SubMesh(geom, material: mtr);
      final mesh = M3Mesh(geom, material: mtr);

      final e1 = M3Entity(mesh: mesh);
      final item1 = M3RenderItem(entity: e1, subMesh: subMesh, worldMatrix: Matrix4.identity(), depth: 1.0);
      item1.pointLightIndices.setAll(0, [0, 1, 2, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
      item1.spotLightIndices.setAll(0, [3, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);

      final e2 = M3Entity(mesh: mesh);
      final item2 = M3RenderItem(entity: e2, subMesh: subMesh, worldMatrix: Matrix4.identity(), depth: 2.0);
      item2.pointLightIndices.setAll(0, [5, 10, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
      item2.spotLightIndices.setAll(0, [0, 7, 12, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);

      final queue = M3RenderQueue()
        ..add(item1)
        ..add(item2);
      queue.buildBatches();

      expect(queue.batches.length, 1);
      final batch = queue.batches.first;
      expect(batch.items.length, 2);
      expect(batch.items[0].pointLightIndices.sublist(0, 4), [0, 1, 2, 0xFF]);
      expect(batch.items[1].pointLightIndices.sublist(0, 3), [5, 10, 0xFF]);
      expect(batch.items[1].spotLightIndices.sublist(0, 4), [0, 7, 12, 0xFF]);
    });

    test('M3InstanceBuffer packs 8 point + 8 spot light indices with 0xFF padding', () {
      final buffer = M3InstanceBuffer(initialCapacity: 2);
      final pointIndices = Uint8List.fromList([2, 9, 31]);
      final spotIndices = Uint8List.fromList([4, 15]);

      final instIdx = buffer.appendMatrix(
        Matrix4.identity(),
        pointLightIndices: pointIndices,
        spotLightIndices: spotIndices,
      );
      expect(instIdx, 0);

      final bytes = buffer.rawBytesView;
      const base = M3InstanceBuffer.lightIndexByteOffset;
      expect(bytes.sublist(base, base + 8), [2, 9, 31, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
      expect(bytes.sublist(base + 8, base + 16), [4, 15, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
    });
  });
}
