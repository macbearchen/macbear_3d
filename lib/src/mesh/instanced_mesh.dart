// Macbear3D engine
import '../m3_internal.dart';

/// An entity representing multiple instances of a mesh drawn in a single draw call.
///
/// Each instance has its own transform matrix stored in a contiguous [Float32List] buffer,
/// and an optional per-instance color stored in [colorsData].
class M3InstancedMesh extends M3Entity {
  final int maxInstances;
  int _instanceCount;
  int get instanceCount => _instanceCount;

  /// Packed matrix buffer: 12 floats per instance (row-major 3x4).
  final Float32List _matricesData;
  Float32List get matricesData => _matricesData;

  /// Packed color buffer: 4 floats per instance (RGBA).
  /// Null if uniform entity color is used for all instances.
  Float32List? _colorsData;
  Float32List? get colorsData => _colorsData;

  bool _isBufferDirty = true;

  @override
  bool get isInstanced => true;

  M3InstancedMesh(M3Geom geom, {M3Material? material, required this.maxInstances, int? initialCount})
    : _instanceCount = initialCount ?? maxInstances,
      _matricesData = Float32List(maxInstances * 12),
      super(mesh: M3Mesh(geom, material: material)) {
    // Initialize all matrices to identity
    for (int i = 0; i < maxInstances; i++) {
      setMatrixAt(i, Matrix4.identity());
    }
  }

  /// Sets the color for a specific instance.
  /// Allocates [_colorsData] on first use and initializes to white if not yet allocated.
  void setColorAt(int index, Vector4 color) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    if (_colorsData == null) {
      _colorsData = Float32List(maxInstances * 4);
      for (int i = 0; i < maxInstances * 4; i++) {
        _colorsData![i] = 1.0;
      }
    }
    final offset = index * 4;
    _colorsData![offset + 0] = color.r;
    _colorsData![offset + 1] = color.g;
    _colorsData![offset + 2] = color.b;
    _colorsData![offset + 3] = color.a;
    _isBufferDirty = true;
  }

  /// Gets the color of a specific instance.
  void getColorAt(int index, Vector4 out) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    if (_colorsData != null) {
      final offset = index * 4;
      out.setValues(
        _colorsData![offset + 0],
        _colorsData![offset + 1],
        _colorsData![offset + 2],
        _colorsData![offset + 3],
      );
    } else {
      out.setFrom(color);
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
  /// Converts the 4x4 matrix into 3x4 row-major format (12 floats).
  void setMatrixAt(int index, Matrix4 matrix) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    final offset = index * 12;
    final storage = matrix.storage; // column-major: [m0, m1, m2, m3, m4, ...]

    // Row 0: storage[0], storage[4], storage[8], storage[12]
    _matricesData[offset + 0] = storage[0];
    _matricesData[offset + 1] = storage[4];
    _matricesData[offset + 2] = storage[8];
    _matricesData[offset + 3] = storage[12];

    // Row 1: storage[1], storage[5], storage[9], storage[13]
    _matricesData[offset + 4] = storage[1];
    _matricesData[offset + 5] = storage[5];
    _matricesData[offset + 6] = storage[9];
    _matricesData[offset + 7] = storage[13];

    // Row 2: storage[2], storage[6], storage[10], storage[14]
    _matricesData[offset + 8] = storage[2];
    _matricesData[offset + 9] = storage[6];
    _matricesData[offset + 10] = storage[10];
    _matricesData[offset + 11] = storage[14];

    _isBufferDirty = true;
    markDirty();
  }

  /// Gets the model matrix for a specific instance.
  void getMatrixAt(int index, Matrix4 out) {
    assert(index >= 0 && index < maxInstances, 'Instance index $index out of bounds');
    final offset = index * 12;
    final storage = out.storage;

    // Row 0 -> elements (0, 4, 8, 12)
    storage[0] = _matricesData[offset + 0];
    storage[4] = _matricesData[offset + 1];
    storage[8] = _matricesData[offset + 2];
    storage[12] = _matricesData[offset + 3];

    // Row 1 -> elements (1, 5, 9, 13)
    storage[1] = _matricesData[offset + 4];
    storage[5] = _matricesData[offset + 5];
    storage[9] = _matricesData[offset + 6];
    storage[13] = _matricesData[offset + 7];

    // Row 2 -> elements (2, 6, 10, 14)
    storage[2] = _matricesData[offset + 8];
    storage[6] = _matricesData[offset + 9];
    storage[10] = _matricesData[offset + 10];
    storage[14] = _matricesData[offset + 11];

    // Row 3 (affine: 0, 0, 0, 1)
    storage[3] = 0.0;
    storage[7] = 0.0;
    storage[11] = 0.0;
    storage[15] = 1.0;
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
