import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/mesh/animator.dart';
import 'package:macbear_3d/src/mesh/mesh.dart';
import 'package:macbear_3d/src/scene/entity.dart';

void main() {
  group('Phase 2 clone-by-default', () {
    test('entity clones mesh by default, shared opt-out keeps instance', () {
      final mesh = M3Mesh(null);
      final a = M3Entity(mesh: mesh);
      final b = M3Entity(mesh: mesh);
      expect(identical(a.mesh, mesh), isFalse);
      expect(identical(a.mesh, b.mesh), isFalse);
      final shared = M3Entity(mesh: mesh, shared: true);
      expect(identical(shared.mesh, mesh), isTrue);
    });

    test('animator state survives clone (play before addMesh)', () {
      final mesh = M3Mesh(null);
      mesh.nodes = [];
      mesh.animator = M3Animator([], {});
      mesh.animator!.isPlaying = true;
      mesh.animator!.loop = false;
      mesh.animator!.playRate = 2.5;

      final entity = M3Entity(mesh: mesh);
      expect(identical(entity.mesh.animator, mesh.animator), isFalse);
      expect(entity.mesh.animator!.isPlaying, isTrue);
      expect(entity.mesh.animator!.loop, isFalse);
      expect(entity.mesh.animator!.playRate, 2.5);
    });

    test('cloned skins are independent instances', () {
      final mesh = M3Mesh(null);
      mesh.skins = [M3Skin(2)];
      final a = M3Entity(mesh: mesh);
      final b = M3Entity(mesh: mesh);
      expect(identical(a.mesh.skins.first, mesh.skins.first), isFalse);
      expect(identical(a.mesh.skins.first, b.mesh.skins.first), isFalse);
    });
  });
}
