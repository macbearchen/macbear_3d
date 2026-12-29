part of 'light.dart';

/// Spot light — a cone-shaped positional light with inner and outer angles.
///
/// Packing layout per spotlight (1 mat4 = 4 × vec4):
///   `m[0]` xyz: object-space position,  w: range²
///   `m[1]` rgb: color * intensity,      a: atlasShadowIndex
///   `m[2]` xyz: object-space direction, w: 0
///   `m[3]` x:   cos(innerAngle),        y: cos(outerAngle), zw: 0
///
/// [innerAngle] — full brightness inside this half-angle (degrees)
/// [outerAngle] — light falls to zero at this half-angle (degrees)
///
/// Direction is derived directly from the negative Z-axis of [worldMatrix] (inherited from [M3Node]).
class M3SpotLight extends M3PointLight {
  /// Inner cone half-angle in degrees (full brightness inside).
  double innerAngle = 15.0;

  /// Outer cone half-angle in degrees (zero brightness beyond this).
  double outerAngle = 30.0;

  double shadowNormalBias = 0.02;

  /// World-space pointing direction derived from -Z axis of [worldMatrix].
  Vector3 get direction => forward;
  M3Camera lightViewer = M3Camera();

  M3SpotLight() {
    updateLightViewer();
  }

  /// Sets light orientation to point toward [dir].
  set direction(Vector3 dir) {
    setDirection(dir);
  }

  /// Orient the spotlight along [dir].
  void setDirection(Vector3 dir, [Vector3? up]) {
    final fwd = dir.normalized();
    final target = position + fwd;
    final worldUp = up ?? (fwd.dot(Vector3(0, 1, 0)).abs() > 0.99 ? Vector3(0, 0, 1) : Vector3(0, 1, 0));

    lookAt(target, worldUp);
    updateLightViewer(target, worldUp);
  }

  /// Updates spotlight viewer projection and view matrices.
  void updateLightViewer([Vector3? target, Vector3? worldUp]) {
    final worldPos = worldMatrix.getTranslation();
    final fwd = direction.normalized();
    final spotTarget = target ?? (worldPos + fwd);
    final up = worldUp ?? (fwd.dot(Vector3(0, 1, 0)).abs() > 0.99 ? Vector3(0, 0, 1) : Vector3(0, 1, 0));

    lightViewer.setLookat(worldPos, spotTarget, up);
    lightViewer.setViewport(-1, -1, 2, 2, fovy: outerAngle * 2.0, near: 0.05, far: range);
  }

  @override
  void setShadowMap(M3ShadowMap? sm) {
    super.setShadowMap(sm);
    updateLightViewer();
  }

  /// Pack into a single mat4 (16 floats) for the shader in World Space.
  @override
  Float32List packBuffer() {
    final worldPos = worldMatrix.getTranslation();
    final worldDir = direction;

    // ----- cone cosines -----
    final double cosInner = cos(radians(innerAngle));
    final double cosOuter = cos(radians(outerAngle));

    final buffer = Float32List(16); // 4 vec4

    // m[0] — positionRange: xyz, range^2
    buffer[0] = worldPos.x;
    buffer[1] = worldPos.y;
    buffer[2] = worldPos.z;
    buffer[3] = range * range;

    // m[1] — rgb: colorIntensity, a: atlasShadowIndex
    buffer[4] = color.x * intensity;
    buffer[5] = color.y * intensity;
    buffer[6] = color.z * intensity;
    buffer[7] = shadowIndex.toDouble();

    // m[2] — direction (world space)
    buffer[8] = worldDir.x;
    buffer[9] = worldDir.y;
    buffer[10] = worldDir.z;
    buffer[11] = 0.0;

    // m[3] — cone angles
    buffer[12] = cosInner;
    buffer[13] = cosOuter;
    buffer[14] = 0.0;
    buffer[15] = 0.0;

    return buffer;
  }

  @override
  void drawBulb(M3Program prog, M3Camera viewer) {
    Vector4 lightColor = Vector4(color.r, color.g, color.b, 1.0);
    Matrix4 targetMatrix = Matrix4.identity();
    targetMatrix.setFrom(worldMatrix);
    targetMatrix.scaleByVector3(Vector3.all(0.2));
    prog.setMatrices(viewer, targetMatrix);
    M3Resources.debugSpotLight.draw(worldMatrix: targetMatrix, color: lightColor, fillMode: .wireframe);
  }

  @override
  void drawHelper(M3Program prog, M3Camera viewer) {
    // debugSpotLight is a Z-axis cone (apex at +0.5, base radius 0.6 at -0.5).
    // Scale and shift so the apex sits at worldMatrix origin and the base reaches
    // `range` along -Z (forward) with half-angle `outerAngle`.
    final double clampedAngle = outerAngle.clamp(0.1, 89.0);
    final double baseRadius = range * tan(radians(clampedAngle));
    final double xyScale = baseRadius / 0.6;

    final Matrix4 targetMatrix = Matrix4.copy(worldMatrix)
      ..scaleByVector3(Vector3(xyScale, xyScale, range))
      ..translateByVector3(Vector3(0, 0, -0.5));

    final Vector4 lightColor = Vector4(color.r, color.g, color.b, 0.5);
    prog.setMatrices(viewer, targetMatrix);
    M3Resources.debugSpotLight.draw(worldMatrix: targetMatrix, color: lightColor, fillMode: .wireframe);
  }
}
