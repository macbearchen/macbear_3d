import 'package:vector_math/vector_math.dart';
import 'transform.dart';

/// A hierarchical node with parent/child relationships.
///
/// Lazily recomputes the world matrix when marked dirty.
class M3Node {
  final M3Transform _transform = M3Transform();

  /// Local position. Mutating the returned vector in place is
  /// allowed; call [markDirty] afterwards so the world matrix
  /// updates. Assignment marks dirty automatically.
  Vector3 get position => _transform.position;
  set position(Vector3 v) {
    _transform.position.setFrom(v);
    markDirty();
  }

  /// Local rotation. In-place edits (e.g. `rotation.setEuler(...)`)
  /// need a following [markDirty]; assignment marks dirty.
  Quaternion get rotation => _transform.rotation;
  set rotation(Quaternion q) {
    _transform.rotation.setFrom(q);
    markDirty();
  }

  void setEuler(double yaw, double pitch, double roll) {
    _transform.rotation.setEuler(yaw, pitch, roll);
    markDirty();
  }

  /// Forward vector in world space (-Z axis of worldMatrix).
  Vector3 get forward {
    final rot = worldMatrix.getRotation();
    return -rot.getColumn(2).normalized();
  }

  /// Orient node to look at a target position.
  void lookAt(Vector3 target, Vector3 up) {
    final mat = makeViewMatrix(position, target, up);
    final rotMat = mat.getRotation()..transpose(); // invert rotation
    rotation = Quaternion.fromRotation(rotMat);
  }

  /// Local scale. In-place edits need a following [markDirty];
  /// assignment marks dirty automatically.
  Vector3 get scale => _transform.scale;
  set scale(Vector3 v) {
    _transform.scale.setFrom(v);
    markDirty();
  }

  M3Node? _parent;
  M3Node? get parent => _parent;
  set parent(M3Node? p) {
    if (_parent == p) return;
    _parent?.children.remove(this);
    _parent = p;
    _parent?.children.add(this);
    markDirty();
  }

  final List<M3Node> children = [];

  bool _dirty = true;
  bool get isDirty => _dirty;

  Matrix4 _worldMatrix = Matrix4.identity();

  void markDirty() {
    _dirty = true;
    for (final c in children) {
      c.markDirty();
    }
  }

  Matrix4 get worldMatrix {
    if (_dirty) {
      _rebuild();
    }
    return _worldMatrix;
  }

  void _rebuild() {
    final local = _transform.matrix;
    _worldMatrix = parent != null ? parent!.worldMatrix * local : local;
    _dirty = false;
  }
}
