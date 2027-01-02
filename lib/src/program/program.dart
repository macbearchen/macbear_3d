//  GLSL program OpenGL shader-language
//  Created by Macbear on 2025/9/24.

// Macbear3D engine
import '../m3_internal.dart';

import '../util/platform/platform_info_native.dart'
    if (dart.library.js_interop) '../util/platform/platform_info_web.dart';

// part for program
part 'program_eye.dart';
part 'program_lighting.dart';
part 'program_shadowmap.dart';
part 'program_water.dart';
part 'shader/fog_shader.dart';
part 'shader/lighting_shader.dart';
part 'shader/material_shader.dart';
part 'shader/shadow_shader.dart';
part 'shader/water_shader.dart';

/// A WebGL shader program wrapper for GLSL vertex and fragment shaders.
///
/// Manages uniform locations, vertex attributes, and matrix transformations.
///
/// command:
///   dart run build_runner clean
///   dart run build_runner build

// ── Texture Unit for Mesh ───────────────────────────────
// Slot  0 : Diffuse / baseColor map
// Slot  1 : Normal map
// Slot  2 : Cubemap (environment / skybox)
// Slot  3 : Directional Shadow map
// Slot  4 : Spot Light Shadow map
// Slot  5 : ORM map (Occlusion, Roughness, Metallic)
// Slot  6 : Emissive map
// Slot  7 : Scene Color map (use for transimisson volume)
// Slot  8 : Transmission mask (use for transimisson volume)
// Slot  9 : Thickness map (use for transimisson volume)
// Slot 10 : Sheen Color (RGB channel)
// Slot 11 : Sheen Roughness (A channel)
// ────────────────────────────────────────────────────────
// ── Texture Unit for Water ──────────────────────────────
// Slot  0 : Water Reflection map
// Slot  1 : Water Normalmap
// Slot  2 : Water Refraction map
// Slot  3 : Directional Shadow map
// Slot  4 : Spot Light Shadow map
// Slot  7 : Water Scene Depth map (edge foam & soft refraction)
// ────────────────────────────────────────────────────────

/// reflection type for render
enum M3ReflectionType { none, planar, cubemap }

/// program for GLSL
class M3Program {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  // reflection type
  final M3ReflectionType reflectionType;

  static bool isLocationValid(UniformLocation? loc) {
    final id = loc?.id;
    return id != null && (id is! int || id >= 0);
  }

  String name = 'program';

  // shader program
  late WebGLShader _shaderVert;
  late WebGLShader _shaderFrag;

  late Program program;

  // uniform part:
  late UniformLocation uniformProjection; // "Projection" matrix
  late UniformLocation uniformViewProjection; // "ViewProjection" matrix for instancing (Projection * View)
  late UniformLocation uniformModel; // "uModel" matrix
  late UniformLocation uniformMVP; // "ModelviewProjection" matrix of (Projection * Modelview)

  late UniformLocation uniformTexMatrix; // "uTexMatrix" for texture-matrix
  late UniformLocation uniformSamplerDiffuse; // texture "SamplerDiffuse"
  // Physically Based Rendering
  late UniformLocation uniformParamPBR; // x: Metallic, y: Roughness, z: Mipmap-level, w: Ambient-Occlusion-strength
  late UniformLocation uniformSamplerEnvironment;

  late UniformLocation uniformCameraViewport; // camera viewport

  // vertex-attribute part:
  late UniformLocation attribVertex; // vertex "inVertex"
  late UniformLocation attribColor; // vertex "inColor"
  late UniformLocation attribNormal; // vertex "inNormal"
  late UniformLocation attribUV; // texture UV "inTexCoord"
  late UniformLocation attribTangent; // vertex "inTangent" (vec4, w = handedness)

  late UniformLocation uniformColor; // "uColor" for color mesh
  late UniformLocation uniformAlphaCutoff; // "uAlphaCutoff" for masked material

  // vertex by bone-skinning/weight
  late UniformLocation uniformBoneCount; // "BoneCount" for mesh-vertex
  late UniformLocation uniformBoneMatrixArray; // "BoneMatrixArray" matrix-array
  late UniformLocation uniformBoneMatrixArrayIT; // "BoneMatrixArrayIT" inverse-tranpose-matrix-array
  late UniformLocation attribBoneIndex; // bone-index
  late UniformLocation attribBoneWeight; // bone-weight

  // Standard Vertex Attribute Locations across all shaders:
  static const int locVertex = 0;
  static const int locColor = 1;
  static const int locNormal = 2;
  static const int locUV = 3;
  static const int locBoneIndex = 4;
  static const int locBoneWeight = 5;
  static const int locTangent = 6;
  static const int locInstance = 7; // 7, 8, 9: matrix 3x4
  static const int locInstanceColor = 10; // 10: color
  static const int locInstancePointSpotIndex = 11; // 11: points, spots index

  /// Compiles and links a shader program from vertex and fragment sources.
  M3Program(String strVert, String strFrag, {this.reflectionType = M3ReflectionType.none}) {
    // Ensure #version directive is at the very beginning if present
    strVert = _ensureVersionAtStart(strVert);
    strFrag = _ensureVersionAtStart(strFrag, precision: "precision mediump float;");

    // vertrx shader
    _shaderVert = gl.createShader(WebGL.VERTEX_SHADER);
    gl.shaderSource(_shaderVert, strVert);
    gl.compileShader(_shaderVert);

    // check shader compile status
    if (gl.getShaderParameter(_shaderVert, WebGL.COMPILE_STATUS) == false) {
      final log = gl.getShaderInfoLog(_shaderVert);
      gl.deleteShader(_shaderVert);
      throw StateError('M3Program vertex shader compile failed: $log\n--- SOURCE ---\n$strVert');
    }

    // fragment shader
    _shaderFrag = gl.createShader(WebGL.FRAGMENT_SHADER);
    gl.shaderSource(_shaderFrag, strFrag);
    gl.compileShader(_shaderFrag);

    // check shader compile status
    if (gl.getShaderParameter(_shaderFrag, WebGL.COMPILE_STATUS) == false) {
      final log = gl.getShaderInfoLog(_shaderFrag);
      gl.deleteShader(_shaderVert);
      gl.deleteShader(_shaderFrag);
      throw StateError('M3Program fragment shader compile failed: $log\n--- SOURCE ---\n$strFrag');
    }

    // create program and attach shader
    program = gl.createProgram();
    gl.attachShader(program, _shaderVert);
    gl.attachShader(program, _shaderFrag);

    // Explicitly bind standard attribute locations before linking
    gl.bindAttribLocation(program, locVertex, "inVertex");
    gl.bindAttribLocation(program, locColor, "inColor");
    gl.bindAttribLocation(program, locNormal, "inNormal");
    gl.bindAttribLocation(program, locUV, "inTexCoord");
    gl.bindAttribLocation(program, locBoneIndex, "inBoneIndex");
    gl.bindAttribLocation(program, locBoneWeight, "inBoneWeight");
    gl.bindAttribLocation(program, locTangent, "inTangent");

    gl.linkProgram(program);

    // check link status
    final param = gl.getProgramParameter(program, WebGL.LINK_STATUS);
    if (param.id == false) {
      final log = gl.getProgramInfoLog(program);
      gl.deleteProgram(program);
      gl.deleteShader(_shaderVert);
      gl.deleteShader(_shaderFrag);
      throw StateError('M3Program link failed: $log');
    }

    gl.useProgram(program);

    // prepare uniform and attrib location
    initLocation();

    // check GL error
    gl.checkError();
  }

  // extension regex
  static final RegExp _extensionRegExp = RegExp(r"^#extension\s+.+:(enable|require).*$", multiLine: true);

  String _ensureVersionAtStart(String source, {String? precision}) {
    const versionHeader = "#version 300 es";
    String cleanSource = source;

    // 1. Find and remove all #version headers
    bool hasVersion = false;
    if (cleanSource.contains(versionHeader)) {
      cleanSource = cleanSource.replaceAll(versionHeader, "");
      hasVersion = true;
    }

    // 2. Find and remove precision declaration
    if (precision != null) {
      cleanSource = cleanSource.replaceAll(precision, "");
    }

    // 3. Find and remove all #extension headers
    final Iterable<Match> matches = _extensionRegExp.allMatches(cleanSource);
    final List<String> extensions = matches.map((m) => m.group(0)!.trim()).toList();
    cleanSource = cleanSource.replaceAll(_extensionRegExp, "");

    // 4. Rebuild source
    final buffer = StringBuffer();
    // 4-1. Add version header
    if (hasVersion) {
      buffer.writeln(versionHeader);
    }
    // 4-2. Add precision declaration
    if (precision != null) {
      buffer.writeln(precision);
    }
    // 4-3. Add extensions
    for (final ext in extensions) {
      buffer.writeln(ext);
    }
    // 4-4. Add source code
    buffer.write(cleanSource.trim());

    return buffer.toString();
  }

  void initLocation() {
    uniformProjection = gl.getUniformLocation(program, "Projection");
    uniformViewProjection = gl.getUniformLocation(program, "ViewProjection");
    uniformModel = gl.getUniformLocation(program, "uModel");
    uniformMVP = gl.getUniformLocation(program, "ModelviewProjection");

    uniformColor = gl.getUniformLocation(program, "uColor");
    uniformAlphaCutoff = gl.getUniformLocation(program, "uAlphaCutoff");

    uniformTexMatrix = gl.getUniformLocation(program, "uTexMatrix");
    uniformSamplerDiffuse = gl.getUniformLocation(program, "SamplerDiffuse");
    uniformParamPBR = gl.getUniformLocation(program, "uParamPBR");
    uniformSamplerEnvironment = gl.getUniformLocation(program, "SamplerEnvironment");

    uniformCameraViewport = gl.getUniformLocation(program, "CameraViewport");

    // Set up some default material parameters.
    if (M3Program.isLocationValid(uniformParamPBR)) {
      gl.uniform4f(uniformParamPBR, 0.0, 0.5, 3.0, 1.0);
    }

    if (M3Program.isLocationValid(uniformAlphaCutoff)) {
      gl.uniform1f(uniformAlphaCutoff, 0.5);
    }

    // vertex-attrib
    attribVertex = gl.getAttribLocation(program, "inVertex");
    attribColor = gl.getAttribLocation(program, "inColor");
    attribNormal = gl.getAttribLocation(program, "inNormal");
    attribUV = gl.getAttribLocation(program, "inTexCoord");
    attribTangent = gl.getAttribLocation(program, "inTangent");
    // bones matrix-array
    uniformBoneCount = gl.getUniformLocation(program, "BoneCount");
    uniformBoneMatrixArray = gl.getUniformLocation(program, "BoneMatrixArray");
    uniformBoneMatrixArrayIT = gl.getUniformLocation(program, "BoneMatrixArrayIT");
    // vertex by bone-skinning
    attribBoneIndex = gl.getAttribLocation(program, "inBoneIndex");
    attribBoneWeight = gl.getAttribLocation(program, "inBoneWeight");

    if (isLocationValid(uniformSamplerDiffuse)) {
      // Set the active sampler to stage 0.  Not really necessary since the uniform
      // defaults to zero anyway, but good practice.
      gl.activeTexture(WebGL.TEXTURE0);
      gl.uniform1i(uniformSamplerDiffuse, 0); // GL_TEXTURE0 for active-texture
    }
  }

  void dispose() {
    // delete program, shader
    gl.deleteProgram(program);
    gl.deleteShader(_shaderFrag);
    gl.deleteShader(_shaderVert);
  }

  void setProjectionMatrix(Matrix4 mat) {
    if (isLocationValid(uniformProjection)) {
      gl.uniformMatrix4fv(uniformProjection, false, mat.storage);
    }
  }

  void setViewProjectionMatrix(Matrix4 mat) {
    if (isLocationValid(uniformViewProjection)) {
      gl.uniformMatrix4fv(uniformViewProjection, false, mat.storage);
    }
  }

  void setModelMatrix(Matrix4 mat) {
    if (isLocationValid(uniformModel)) {
      gl.uniformMatrix4fv(uniformModel, false, mat.storage);
    }
  }

  void setMVPMatrix(Matrix4 mat) {
    if (isLocationValid(uniformMVP)) {
      gl.uniformMatrix4fv(uniformMVP, false, mat.storage);
    }
  }

  /// apply uniforms per frame
  void applyFrameUniforms(M3Camera cam) {
    if (isLocationValid(uniformCameraViewport)) {
      gl.uniform4f(
        uniformCameraViewport,
        cam.viewportX.toDouble(),
        cam.viewportY.toDouble(),
        cam.viewportW.toDouble(),
        cam.viewportH.toDouble(),
      );
    }
    // Projection matrix
    setProjectionMatrix(cam.projectionMatrix);
    // View-Projection matrix for instanced rendering
    setViewProjectionMatrix(cam.projectionMatrix * cam.viewMatrix);

    // Ensure disabled uvec4 inBoneIndex (loc 4) has unsigned-int generic attribute type
    // so WebGL 2 / ANGLE draw validation passes for non-skinned geometry.
    M3AngleNative.vertexAttribI4ui(M3Program.locBoneIndex, 0, 0, 0, 0);
  }

  void setMatrices(M3Camera cam, Matrix4 mMatrix) {
    // Model matrix
    setModelMatrix(mMatrix);

    // ModelView-Projection matrix
    if (isLocationValid(uniformMVP)) {
      Matrix4 mvpMatrix = cam.projectionMatrix * cam.viewMatrix * mMatrix;
      setMVPMatrix(mvpMatrix);
    }
  }

  void setMaterial(M3Material mtr, Vector4 color) {
    if (isLocationValid(uniformColor)) {
      final Vector4 colorMix = Vector4.copy(color);
      colorMix.multiply(mtr.diffuse);
      // only work when NOT glEnableVertexAttribArray(m_attribColor)
      // gl.vertexAttrib4fv(attribColor.id, pRGBA); // diffuse as glColor4f in fixed-function GL 1.x

      gl.uniform4fv(uniformColor, colorMix.storage);
    }

    // alpha cutoff
    if (M3Program.isLocationValid(uniformAlphaCutoff)) {
      gl.uniform1f(uniformAlphaCutoff, mtr.alphaCutoff);
    }

    // texture matrix
    if (isLocationValid(uniformTexMatrix)) {
      gl.uniformMatrix3fv(uniformTexMatrix, false, mtr.texMatrix.storage);
    }
    // diffuse-texture: GL_TEXTURE0
    if (isLocationValid(uniformSamplerDiffuse)) {
      gl.activeTexture(WebGL.TEXTURE0);
      mtr.diffuseTexture.bind(); // 2D texture only; Cubemap use setEnvironmentMap()
    }

    // PBR
    if (M3Program.isLocationValid(uniformParamPBR)) {
      final occStrength = M3AppEngine.instance.renderEngine.options.useOcclusion ? mtr.occlusionStrength : 0.0;
      gl.uniform4f(uniformParamPBR, mtr.metallic, mtr.roughness, mtr.mipLevel.toDouble(), occStrength);
    }
  }

  void setEnvironmentMap(M3Texture cubemap) {
    if (isLocationValid(uniformSamplerEnvironment)) {
      gl.uniform1i(uniformSamplerEnvironment, 2);
      gl.activeTexture(WebGL.TEXTURE2); // bind cubemap to GL_TEXTURE2
      cubemap.bind(); // Cubemap
      gl.activeTexture(WebGL.TEXTURE0); // restore back to GL_TEXTURE0
    }
  }

  /// Bone-matrix array size compiled into skinning shaders
  /// (`MAX_BONES` in SkinningVS.es3.glsl): 32, 48, or 64.
  ///
  /// By default this is auto-selected from the device's
  /// MAX_VERTEX_UNIFORM_VECTORS when programs are built (see
  /// [autoSelectMaxBones]): most hardware reports 512-4096, so 64 is
  /// typical; floor-spec devices reporting 256 get 48. Assigning
  /// [maxBones] before engine initialization overrides auto-selection;
  /// assigning null re-enables it. Changing the value after programs
  /// exist does not recompile them.
  ///
  /// Uniform budget (vertex, vec4 units, worst-case shadow/water
  /// program): 32 -> 156, 48 -> 220, 64 -> 284. The OpenGL ES 3.0 /
  /// WebGL2 guaranteed minimum MAX_VERTEX_UNIFORM_VECTORS is 256.
  static int? _maxBonesOverride;
  static int _maxBonesAuto = 32;
  static int get maxBones => _maxBonesOverride ?? _maxBonesAuto;
  static set maxBones(int? value) {
    if (value != null && value != 32 && value != 48 && value != 64) {
      throw ArgumentError.value(value, 'maxBones', 'must be 32, 48, 64, or null (auto)');
    }
    _maxBonesOverride = value;
  }

  /// Picks the largest bone cap whose worst-case vertex uniform count
  /// fits [maxVertexUniformVectors], and records it as the auto value.
  /// Returns the effective [maxBones] (the override, if one is set).
  static int autoSelectMaxBones(int maxVertexUniformVectors) {
    _maxBonesAuto = maxVertexUniformVectors >= vertexUniformVectorsWorstCase(64)
        ? 64
        : maxVertexUniformVectors >= vertexUniformVectorsWorstCase(48)
        ? 48
        : 32;
    return maxBones;
  }

  /// Worst-case vertex uniform vectors (vec4 units) for a skinning
  /// program at [bones]: bone matrices (4 per bone) + BoneCount +
  /// the largest non-bone vertex uniform set (water + CSM shadow).
  static int vertexUniformVectorsWorstCase(int bones) => bones * 4 + 28;

  void setSkinning(M3Skin? skin) {
    // Skinned Mesh support. BoneCount is the total bone count
    // (0 = not skinned); the shader always blends 4 influences.
    if (isLocationValid(uniformBoneCount)) {
      final boneCount = skin?.boneCount ?? 0;
      assert(boneCount <= maxBones, 'skin has $boneCount bones, shader MAX_BONES is $maxBones');
      final uploadCount = min(boneCount, maxBones);
      gl.uniform1i(uniformBoneCount, uploadCount);

      if (skin != null && uploadCount > 0) {
        final boneArray = Float32List(uploadCount * 16);
        for (int i = 0; i < uploadCount; i++) {
          boneArray.setAll(i * 16, skin.boneMatrices[i].storage);
        }
        gl.uniformMatrix4fv(uniformBoneMatrixArray, false, boneArray);
      }
    }
  }

  void disableAttribute() {
    if (isLocationValid(attribVertex)) {
      gl.disableVertexAttribArray(attribVertex.id);
    }
    if (isLocationValid(attribNormal)) {
      gl.disableVertexAttribArray(attribNormal.id);
    }
    if (isLocationValid(attribUV)) {
      gl.disableVertexAttribArray(attribUV.id);
    }
    if (isLocationValid(attribTangent)) {
      gl.disableVertexAttribArray(attribTangent.id);
    }
  }
}
