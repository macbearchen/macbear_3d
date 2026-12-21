// Macbear3D engine
import '../m3_internal.dart';
import '../util/euler.dart';

part 'projection.dart';

/// A 3D camera with view transformation, frustum culling, and orbit controls.
///
/// Supports look-at and Euler angle orientation. Used for both scene cameras and light shadow maps.
class M3Camera extends M3Projection {
  Vector3 position = Vector3(0.0, 0.0, 0.0);
  Quaternion rotation = Quaternion.identity();

  final Frustum _frustum = Frustum();

  /// Euler
  M3Euler euler = M3Euler();

  /// View matrix, inverse matrix (camera to world for frustum debug)
  Matrix4 viewMatrix = Matrix4.identity();
  Matrix4 _invViewMatrix = Matrix4.identity();
  Matrix4 get cameraToWorldMatrix => _invViewMatrix;

  /// camera look at target, up vector
  Vector3 target = Vector3(0.0, 0.0, 0.0);
  Vector3 up = Vector3(0.0, 0.0, 1.0);
  double distanceToTarget = 20.0;

  /// split distance for CSM
  List<double> csmSplitDistances = [];
  int _csmCount = 4;
  int get csmCount => _csmCount;
  set csmCount(int val) {
    // Shadow shaders hold at most 4 cascades (MatrixCSM[4]/DepthCSM).
    val = val.clamp(0, 4);
    _csmCount = val;
    // Always recompute: the default _csmCount=4 starts with empty
    // csmSplitDistances, so skipping when val is unchanged (e.g.
    // setting 8, clamped to 4) would leave splits empty until
    // setViewport.
    updateSplitDistances();
  }

  double csmLambda = 0.6;

  @override
  void setFrom(covariant M3Camera other) {
    super.setFrom(other);
    position.setFrom(other.position);
    rotation.setFrom(other.rotation);
    euler.setFrom(other.euler);
    viewMatrix.setFrom(other.viewMatrix);
    _invViewMatrix.setFrom(other._invViewMatrix);
    target.setFrom(other.target);
    up.setFrom(other.up);
    distanceToTarget = other.distanceToTarget;
    _csmCount = other._csmCount;
    csmLambda = other.csmLambda;
    csmSplitDistances = List.from(other.csmSplitDistances);
    updateFrustum();
  }

  /// Clone of this.
  @override
  M3Camera clone() => M3Camera()..setFrom(this);

  /// visibility checking (frustum culling)
  bool isVisible(M3Bounding bounds) {
    if (!_frustum.intersectsWithSphere(bounds.sphere)) {
      return false;
    }
    return _frustum.intersectsWithAabb3(bounds.aabb);
  }

  /// Frustum-cull a point light by its world-space sphere (center + range).
  /// Returns true if the sphere of influence intersects the camera frustum.
  bool isPointLightVisible(M3PointLight light) {
    final s = Sphere()
      ..center.setFrom(light.worldMatrix.getTranslation())
      ..radius = light.range;
    return _frustum.intersectsWithSphere(s);
  }

  /// Frustum-cull a spot light using its cone frustum.
  ///
  /// 1. Cheap sphere pre-reject: uses the light's bounding sphere first.
  /// 2. Tight cone frustum test: extracts the 8 world-space corners of the spot
  ///    frustum and runs a separating-plane test against the camera frustum.
  ///
  /// This is tighter than a sphere test because a narrow cone that points
  /// away from the camera is correctly rejected even when the apex is near.
  bool isSpotLightVisible(M3SpotLight light) {
    // 1. Cheap sphere pre-reject
    if (!isPointLightVisible(light)) return false;

    // 2. Tight cone frustum test
    final c0 = Vector3.zero();
    final c1 = Vector3.zero();
    final c2 = Vector3.zero();
    final c3 = Vector3.zero();
    final c4 = Vector3.zero();
    final c5 = Vector3.zero();
    final c6 = Vector3.zero();
    final c7 = Vector3.zero();

    final spotFrustum = Frustum()..setFromMatrix(light.lightViewer.projectionMatrix * light.lightViewer.viewMatrix);
    spotFrustum.calculateCorners(c0, c1, c2, c3, c4, c5, c6, c7);

    // For each of the camera's 6 planes, check if ALL 8 spot corners are
    // fully outside (negative side). If so, no overlap → cull.
    for (final plane in [
      _frustum.plane0,
      _frustum.plane1,
      _frustum.plane2,
      _frustum.plane3,
      _frustum.plane4,
      _frustum.plane5,
    ]) {
      if (plane.distanceToVector3(c0) < 0 &&
          plane.distanceToVector3(c1) < 0 &&
          plane.distanceToVector3(c2) < 0 &&
          plane.distanceToVector3(c3) < 0 &&
          plane.distanceToVector3(c4) < 0 &&
          plane.distanceToVector3(c5) < 0 &&
          plane.distanceToVector3(c6) < 0 &&
          plane.distanceToVector3(c7) < 0) {
        return false; // all corners outside this plane → no intersection
      }
    }
    return true;
  }

  /// Get camera's forward vector in world space.
  Vector3 getForward() {
    final rot = cameraToWorldMatrix.getRotation();
    final zAxis = rot.getColumn(2);
    return -zAxis.normalized();
  }

  /// Update frustum matrix from view and projection matrices.
  void updateFrustum() {
    final mat = projectionMatrix * viewMatrix;
    _frustum.setFromMatrix(mat);
  }

  /// Set viewport and update frustum matrix.
  @override
  void setViewport(int x, int y, int w, int h, {double? fovy, double? near, double? far}) {
    super.setViewport(x, y, w, h, fovy: fovy, near: near, far: far);
    updateSplitDistances();
    updateFrustum();
  }

  void updateSplitDistances() {
    if (csmCount > 0) {
      csmSplitDistances = buildCSMSplits(csmCount, csmLambda);
      // M3Log.d('M3Camera', 'csmSplitDistances: $csmSplitDistances');
    } else {
      csmSplitDistances = [];
    }
  }

  /// CSM Cascaded-Shadowmap split (near, far)
  /// lambda(0~1): 0 split by average, 1 split as smaller near, larger far
  List<double> buildCSMSplits(int count, double lambda) {
    List<double> splits = List.filled(count + 1, 0.0);
    splits[0] = nearClip;
    splits[count] = farClip;

    for (int i = 1; i < count; i++) {
      double fraction = i / count;
      double zLog = nearClip * pow(farClip / nearClip, fraction);
      double zLin = nearClip + fraction * (farClip - nearClip);
      splits[i] = lambda * zLog + (1.0 - lambda) * zLin;
    }
    return splits;
  }

  /// Set camera look-at target and compute view matrix.
  void setLookat(Vector3 eye, Vector3 target, Vector3 up) {
    position.setFrom(eye);
    this.target.setFrom(target);
    this.up.setFrom(up);
    distanceToTarget = (target - position).length;

    viewMatrix = makeViewMatrix(eye, target, up);
    _invViewMatrix = viewMatrix.orthoInverse(); // ortho inverse matrix
    _syncDerived();
  }

  /// Single derived-state sync: rotation + frustum always match
  /// the view matrix, whichever setter moved the camera.
  void _syncDerived() {
    rotation = Quaternion.fromRotation(_invViewMatrix.getRotation());
    updateFrustum();
  }

  /// Move camera (both eye and target) by world-space delta.
  void move(Vector3 delta) {
    setLookat(position + delta, target + delta, up);
  }

  /// yaw by Z-axis, pitch by Y-axis, roll by X-axis
  void setEuler(double yaw, double pitch, double roll, {double? distance}) {
    euler.setEuler(yaw, pitch, roll);
    // rotate matrix: camera-axis(x,y,z) by euler-axis(-y, z, -x), eulerYPR order by axisZYX
    // _setRotationMatrix3(euler.getMatrix3(), distance: distance);

    // rotation = Quaternion.euler(roll, pitch, yaw);
    rotation = Quaternion.euler(yaw, pitch, roll);
    _setRotationMatrix3(rotation.asRotationMatrix(), distance: distance);
  }

  void _setRotationMatrix3(Matrix3 rotMat3, {double? distance}) {
    rotMat3 = M3Constants.rotXPos90 * rotMat3;

    Vector3 zAxis = rotMat3.getColumn(2); // view lookat toward to -z
    if (distance != null) {
      // target-position is fixed, move eye
      distanceToTarget = distance;
      position = target + zAxis * distanceToTarget; // eye to +Z-axis (backward from viewport)
    } else {
      // eye-position is fixed, move target
      target = position - zAxis * distanceToTarget; // target to -Z-axis (forward to viewport)
    }

    _invViewMatrix.setRotation(rotMat3);
    _invViewMatrix.setTranslation(position);
    viewMatrix = _invViewMatrix.orthoInverse(); // compute model-view-matrix
    updateFrustum();
  }

  /// set camera rotation by quaternion and distance to target.
  void setRotationQuaternion(Quaternion rotQuat, {double? distance}) {
    rotation = rotQuat;
    _setRotationMatrix3(rotQuat.asRotationMatrix(), distance: distance);
  }

  /// reflect view matrix by clip plane (reflection)
  void reflectViewMatrix(Plane clipPlane) {
    final nx = clipPlane.normal.x;
    final ny = clipPlane.normal.y;
    final nz = clipPlane.normal.z;
    final d = clipPlane.constant;

    Matrix4 mirrorMat = Matrix4.identity();
    mirrorMat.setRow(0, Vector4(1 - 2 * nx * nx, -2 * ny * nx, -2 * nz * nx, -2 * d * nx));
    mirrorMat.setRow(1, Vector4(-2 * nx * ny, 1 - 2 * ny * ny, -2 * nz * ny, -2 * d * ny));
    mirrorMat.setRow(2, Vector4(-2 * nx * nz, -2 * ny * nz, 1 - 2 * nz * nz, -2 * d * nz));
    mirrorMat.setRow(3, Vector4(0, 0, 0, 1));

    _invViewMatrix = mirrorMat * _invViewMatrix;
    viewMatrix = _invViewMatrix.orthoInverse();

    // update position, target, up
    position = _invViewMatrix.getTranslation();
    target = (mirrorMat * Vector4(target.x, target.y, target.z, 1.0)).xyz;
    up = (mirrorMat * Vector4(up.x, up.y, up.z, 0.0)).xyz;
    _syncDerived();
  }

  /// reference to http://www.terathon.com/code/oblique.html
  /// modify projection matrix by clip plane (oblique frustum)
  void setObliqueClipPlane(Plane clipPlane) {
    // 1. Transform plane from world space to view space
    final clipPlaneInView = planeToViewSpace(clipPlane, _invViewMatrix);
    final nx = clipPlaneInView.normal.x;
    final ny = clipPlaneInView.normal.y;
    final nz = clipPlaneInView.normal.z;
    final d = clipPlaneInView.constant;

    // 2. Calculate the clip-space corner point opposite the clipping plane
    // using the sign of the plane's normal and the projection matrix.
    // This is Lengyel's formula for the 'q' vector in camera space.
    final Vector4 q = Vector4(
      (nx.sign + projectionMatrix.entry(0, 2)) / projectionMatrix.entry(0, 0),
      (ny.sign + projectionMatrix.entry(1, 2)) / projectionMatrix.entry(1, 1),
      -1.0,
      (1.0 + projectionMatrix.entry(2, 2)) / projectionMatrix.entry(2, 3),
    );

    // 3. Calculate the scaled plane vector 'c'
    final clipPlaneVec = Vector4(nx, ny, nz, d);
    final Vector4 c = clipPlaneVec * (2.0 / clipPlaneVec.dot(q));
    c.z += 1.0;

    // 4. Replace the third row (index 2) of the projection matrix with 'c'
    projectionMatrix.setRow(2, c);
  }

  /// update reflection/fraction by clip plane (oblique frustum)
  void updateClipSpace(Plane clipPlane) {
    // Oblique clipping is the point of this call; it was previously
    // gated on a debug flag and permanently zeroed csmCount.
    setObliqueClipPlane(clipPlane);
    updateFrustum();
  }

  /// transform plane from world space to view space
  static Plane planeToViewSpace(Plane planeWorld, Matrix4 viewInverseMatrix) {
    // inverse transpose of view matrix
    final Matrix4 invTrans = viewInverseMatrix.clone()..transpose();

    // plane as vector4 = (A, B, C, D)
    final planeVec = Vector4(planeWorld.normal.x, planeWorld.normal.y, planeWorld.normal.z, planeWorld.constant);

    // transform plane
    final Vector4 planeView = invTrans * planeVec;

    return Plane.components(planeView.x, planeView.y, planeView.z, planeView.w);
  }

  @override
  String toString() {
    return '''
${super.toString()}
Camera($distanceToTarget): $position -> $target
$euler
''';
  }

  /// Draw camera frustum and helper lines.
  void drawHelper(M3Program prog, M3Camera viewer) {
    if (viewer == this) {
      return;
    }
    // camera position
    M3Resources.axisDotMesh.draw(prog, viewer, cameraToWorldMatrix);

    M3Material mtrHelper = M3Material();

    Matrix4 targetMatrix = Matrix4.identity();
    targetMatrix.setTranslation(target);
    prog.setMaterial(mtrHelper, Vector4.all(1.0));
    prog.setMatrices(viewer, targetMatrix);
    M3Resources.debugDot.draw(worldMatrix: targetMatrix, fillMode: .wireframe);

    Matrix4 frustumMatrix = Matrix4.inverted(projectionMatrix * viewMatrix);
    prog.setMatrices(viewer, frustumMatrix);
    // M3Resources.debugFrustum.draw(prog, fillMode: .wireframe);
    M3Resources.frustumMesh.draw(prog, viewer, frustumMatrix, fillMode: .wireframe);

    // draw split distance
    if (csmCount > 0) {
      final colors = [Colors.red, Colors.green, Colors.blue, Colors.yellow];
      M3Projection proj = M3Projection();
      for (int i = 0; i < csmSplitDistances.length - 2; i++) {
        proj.setViewport(
          viewportX,
          viewportY,
          viewportW,
          viewportH,
          fovy: degreeFovY,
          near: csmSplitDistances[i],
          far: csmSplitDistances[i + 1],
        );

        final color = colors[i % colors.length];
        color.a = 0.4;
        prog.setMaterial(mtrHelper, color);

        Matrix4 splitMatrix = Matrix4.inverted(proj.projectionMatrix * viewMatrix);
        splitMatrix.translateByVector3(Vector3(0, -0.1, 1));
        prog.setMatrices(viewer, splitMatrix);
        M3Resources.debugView.draw(worldMatrix: splitMatrix, fillMode: .wireframe);
      }
    }
  }
}
