// Macbear3D engine
import 'dart:typed_data';
import '../m3_internal.dart';

/// An entity representing multiple instances of a mesh drawn in a single draw call.
///
/// Each instance has its own transform matrix stored in a contiguous [Float32List] buffer.
class M3InstancedMesh extends M3Entity {
  final int maxInstances;
  int _instanceCount;
  int get instanceCount => _instanceCount;

  /// Packed matrix buffer: 16 floats per instance (column-major).
  final Float32List _matricesData;
  Float32List get matricesData => _matricesData;

  bool _isBufferDirty = true;

  @override
  bool get isInstanced => true;

  M3InstancedMesh(M3Geom geom, {M3Material? material, required this.maxInstances, int? initialCount})
    : _instanceCount = initialCount ?? maxInstances,
      _matricesData = Float32List(maxInstances * 16),
      super(mesh: M3Mesh(geom, material: material)) {
    // Initialize all matrices to identity
    for (int i = 0; i < maxInstances; i++) {
      setMatrixAt(i, Matrix4.identity());
    }
  }

  /// Sets the number of active instances to render.
  set instanceCount(int count) {
    if (count != _instanceCount) {
      assert(count <= maxInstances, 'instanceCount exceeds maxInstances ($maxInstances)');
      _instanceCount = count.clamp(0, maxInstances);
      _isBufferDirty = true;
    }
  }

  /// Sets the model matrix for a specific instance.
  void setMatrixAt(int index, Matrix4 matrix) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    final offset = index * 16;
    final storage = matrix.storage;
    for (int i = 0; i < 16; i++) {
      _matricesData[offset + i] = storage[i];
    }
    _isBufferDirty = true;
    markDirty();
  }

  /// Gets the model matrix for a specific instance.
  void getMatrixAt(int index, Matrix4 out) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    final offset = index * 16;
    for (int i = 0; i < 16; i++) {
      out.storage[i] = _matricesData[offset + i];
    }
  }

  /// Uploads GPU instance buffer if dirty.
  void updateInstanceBuffer({bool force = false}) {
    if (_isBufferDirty || force) {
      if (_instanceCount > 0) {
        for (final sub in mesh.subMeshes) {
          sub.geom.setInstanceMatrices(_matricesData, count: _instanceCount);
        }
      }
      _isBufferDirty = false;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_isBufferDirty) {
      updateInstanceBuffer();
    }
  }

  @override
  void updateBounds() {
    if (boundsDirty && mesh.subMeshes.isNotEmpty) {
      final worldAabb = worldBounding.aabb;
      worldAabb.min.setValues(double.infinity, double.infinity, double.infinity);
      worldAabb.max.setValues(double.negativeInfinity, double.negativeInfinity, double.negativeInfinity);

      final tempMat = Matrix4.identity();
      final v = Vector3.zero();

      // Expand bounding box across all active instances
      for (int inst = 0; inst < _instanceCount; inst++) {
        getMatrixAt(inst, tempMat);
        final fullMatrix = worldMatrix * tempMat;

        for (final sub in mesh.subMeshes) {
          final localAabb = sub.geom.localBounding.aabb;
          final mat = fullMatrix * sub.localMatrix;

          for (int i = 0; i < 8; i++) {
            v.setValues(
              (i & 1) == 0 ? localAabb.min.x : localAabb.max.x,
              (i & 2) == 0 ? localAabb.min.y : localAabb.max.y,
              (i & 4) == 0 ? localAabb.min.z : localAabb.max.z,
            );
            mat.transform3(v);
            worldAabb.hullPoint(v);
          }
        }
      }

      worldBounding.sphere.center.setFrom(worldAabb.center);
      worldBounding.sphere.radius = (worldAabb.max - worldAabb.min).length / 2;
      boundsDirty = false;
    }
  }
}
