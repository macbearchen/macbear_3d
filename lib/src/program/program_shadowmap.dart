part of 'program.dart';

/// abstract shadow program: lighting + shadow + fog
abstract class M3ProgramShadow extends M3ProgramLighting with M3ShadowShader {
  M3ProgramShadow(super.strVert, super.strFrag);

  @override
  void initLocation() {
    super.initLocation();

    initShadowLocation(program);
  }

  @override
  void applyFrameUniforms(M3Camera cam, {bool uploadPointSpot = true}) {
    super.applyFrameUniforms(cam, uploadPointSpot: uploadPointSpot);
    // for shadowmap: apply shadow (no directional light = no shadow)
    final light = _dirLight;
    if (light != null) {
      _applyShadow(light);
    }
  }

  /// Matrix that projects every fragment outside the shadow map,
  /// so the shader's out-of-bounds check returns fully lit.
  /// Used when there is no directional light / cascade to sample.
  static final Matrix4 _litMatrix = Matrix4.zero()
    ..setEntry(0, 3, 2.0)
    ..setEntry(3, 3, 1.0);
}

/// shadowmap program
class M3ProgramShadowmap extends M3ProgramShadow {
  late UniformLocation uniformMatrixShadowmap;

  M3ProgramShadowmap(super.strVert, super.strFrag);

  @override
  void initLocation() {
    super.initLocation();

    uniformMatrixShadowmap = gl.getUniformLocation(program, "MatrixShadowmap");
  }

  @override
  void setMatrices(M3Camera cam, Matrix4 mMatrix) {
    super.setMatrices(cam, mMatrix);

    if (M3Program.isLocationValid(uniformMatrixShadowmap)) {
      final light = _dirLight;
      if (light == null) {
        gl.uniformMatrix4fv(uniformMatrixShadowmap, false, M3ProgramShadow._litMatrix.storage);
        return;
      }
      final viewer = light.lightViewer;
      // light-space
      Matrix4 lightMatrix = viewer.projectionMatrix * viewer.viewMatrix * mMatrix;
      Matrix4 shadowMatrix = M3Constants.biasMatrix * lightMatrix;
      gl.uniformMatrix4fv(uniformMatrixShadowmap, false, shadowMatrix.storage);
    }
  }
}

// shadow CSM program
class M3ProgramShadowCSM extends M3ProgramShadow {
  late UniformLocation uniformMatrixCSM;
  late UniformLocation uniformDepthCSM;

  M3ProgramShadowCSM(super.strVert, super.strFrag);

  @override
  void initLocation() {
    super.initLocation();

    uniformMatrixCSM = gl.getUniformLocation(program, "MatrixCSM");
    uniformDepthCSM = gl.getUniformLocation(program, "DepthCSM");
  }

  @override
  void applyFrameUniforms(M3Camera cam, {bool uploadPointSpot = true}) {
    super.applyFrameUniforms(cam, uploadPointSpot: uploadPointSpot);

    if (M3Program.isLocationValid(uniformDepthCSM)) {
      final maxCSM = 4;
      final numCSM = min(maxCSM, min(cam.csmCount, cam.csmSplitDistances.length - 1)).clamp(0, maxCSM);

      // Unused slots stay at frag-z 1.0 so selection falls through
      // to the replicated last cascade instead of a zero matrix.
      Float32List depthBuffer = Float32List(maxCSM)..fillRange(0, maxCSM, 1.0);
      for (int i = 0; i < numCSM; i++) {
        // eye-depth to frag-z
        final eyeDepth = cam.csmSplitDistances[i + 1];
        depthBuffer[i] = cam.eyeDepthToFragZFromMatrix(eyeDepth);
      }
      gl.uniform4fv(uniformDepthCSM, depthBuffer);
    }
  }

  @override
  void setMatrices(M3Camera cam, Matrix4 mMatrix) {
    super.setMatrices(cam, mMatrix);
    if (M3Program.isLocationValid(uniformMatrixCSM) && _dirLight != null) {
      final maxCSM = 4;
      final light = _dirLight!;
      final numCSM = min(maxCSM, light.cascades.length);

      Float32List matricesBuffer = Float32List(maxCSM * 16);
      Matrix4 biasMatrix = Matrix4.copy(M3Constants.biasMatrix);

      for (int i = 0; i < numCSM; i++) {
        final cascade = light.cascades[i];
        // bias matrix
        final halfH = cascade.atlasScaleV / 2;
        biasMatrix.setEntry(1, 1, halfH);
        biasMatrix.setEntry(1, 3, halfH + cascade.atlasBiasV);

        // light-space
        Matrix4 lightMatrix = cascade.projectionMatrix * light.lightViewer.viewMatrix;
        Matrix4 shadowMatrix = biasMatrix * lightMatrix;
        matricesBuffer.setRange(i * 16, i * 16 + 16, shadowMatrix.storage);
      }
      // Replicate the last cascade into unused slots (or the lit
      // matrix when there are none) so the shader never samples a
      // zero matrix for fragments beyond the last split.
      for (int i = numCSM; i < maxCSM; i++) {
        if (numCSM > 0) {
          matricesBuffer.setRange(i * 16, i * 16 + 16, matricesBuffer, (numCSM - 1) * 16);
        } else {
          matricesBuffer.setRange(i * 16, i * 16 + 16, M3ProgramShadow._litMatrix.storage);
        }
      }

      gl.uniformMatrix4fv(uniformMatrixCSM, false, matricesBuffer);
    }
  }
}
