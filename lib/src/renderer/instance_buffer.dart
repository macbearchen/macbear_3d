// Macbear3D engine
import 'dart:typed_data';

import '../m3_internal.dart';

import '../util/platform/platform_info_native.dart'
    if (dart.library.js_interop) '../util/platform/platform_info_web.dart';

/// A dynamic ring/streaming buffer for uploading per-instance model matrices, colors, and light indices
/// (3x4 affine + RGBA color + 8 point + 8 spot 8-bit light indices, 20 floats = 80 bytes).
///
/// Unifies both single-object and instanced draw calls into a single VBO-based path.
class M3InstanceBuffer {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  /// Default initial capacity: 4096 instances (4096 * 20 floats = 81920 floats = 320 KB).
  static const int defaultInitialCapacity = 4096;

  /// 20 floats per instance (12 floats for 3x4 matrix + 4 floats for RGBA color + 4 uint32s for 16x uint8 light indices) = 80 bytes
  static const int floatsPerInstance = 20;
  static const int bytesPerInstance = floatsPerInstance * 4; // 80 bytes
  static const int lightIndexByteOffset = 64;
  static const int maxLightIndicesPerType = 8;
  static const int unusedLightIndex = 0xFF;

  int _capacity;
  Float32List _matricesData;
  late Uint8List _byteView;
  late Uint32List _u32View;
  int _instanceCount = 0;

  Buffer? _buffer;
  Buffer? get buffer => _buffer;

  M3InstanceBuffer({int initialCapacity = defaultInitialCapacity})
    : _capacity = initialCapacity,
      _matricesData = Float32List(initialCapacity * floatsPerInstance) {
    _byteView = Uint8List.view(_matricesData.buffer);
    _u32View = Uint32List.view(_matricesData.buffer);
  }

  int get instanceCount => _instanceCount;
  int get capacity => _capacity;

  @visibleForTesting
  Uint8List get rawBytesView => _byteView;

  static final M3InstanceBuffer single = M3InstanceBuffer(initialCapacity: 1);

  /// Sets and uploads a single 4x4 matrix, color, and optional light indices (defaults to identity, white, and unused).
  void setSingleMatrix([Matrix4? mat, Vector4? color, Uint8List? pointLightIndices, Uint8List? spotLightIndices]) {
    reset();
    appendMatrix(
      mat ?? Matrix4.identity(),
      color: color,
      pointLightIndices: pointLightIndices,
      spotLightIndices: spotLightIndices,
    );
    upload();
  }

  /// Resets the buffer pointer at the start of a render pass.
  void reset() {
    _instanceCount = 0;
  }

  /// Ensures capacity for at least [requiredCount] additional instances.
  void _ensureCapacity(int requiredCount) {
    final needed = _instanceCount + requiredCount;
    if (needed > _capacity) {
      int newCap = _capacity * 2;
      while (newCap < needed) {
        newCap *= 2;
      }
      final newBuf = Float32List(newCap * floatsPerInstance);
      newBuf.setRange(0, _instanceCount * floatsPerInstance, _matricesData);
      _matricesData = newBuf;
      _byteView = Uint8List.view(_matricesData.buffer);
      _u32View = Uint32List.view(_matricesData.buffer);
      _capacity = newCap;

      // Re-allocate GPU buffer
      if (_buffer != null) {
        gl.deleteBuffer(_buffer!);
        _buffer = null;
      }
    }
  }

  static int _pack4Bytes(Uint8List? indices, int offset) {
    if (indices == null) return 0xFFFFFFFF;
    final len = indices.length;
    final b0 = offset < len ? indices[offset] : unusedLightIndex;
    final b1 = (offset + 1) < len ? indices[offset + 1] : unusedLightIndex;
    final b2 = (offset + 2) < len ? indices[offset + 2] : unusedLightIndex;
    final b3 = (offset + 3) < len ? indices[offset + 3] : unusedLightIndex;
    return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
  }

  void _writePackedLightIndices(int instIdx, int p0, int p1, int s0, int s1) {
    final u32Base = instIdx * floatsPerInstance + 16; // byte offset 64 = 16 floats
    _u32View[u32Base + 0] = p0;
    _u32View[u32Base + 1] = p1;
    _u32View[u32Base + 2] = s0;
    _u32View[u32Base + 3] = s1;
  }

  /// Appends a single 4x4 matrix as a 3x4 affine matrix (12 floats, row-major), color (4 floats),
  /// and 8 point + 8 spot light indices (16 bytes).
  /// Returns the instance offset index (in units of instances, multiply by 80 for byte offset).
  int appendMatrix(Matrix4 mat, {Vector4? color, Uint8List? pointLightIndices, Uint8List? spotLightIndices}) {
    _ensureCapacity(1);
    final offset = _instanceCount * floatsPerInstance;
    final storage = mat.storage;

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

    // Color: RGBA (4 floats)
    if (color != null) {
      _matricesData[offset + 12] = color.r;
      _matricesData[offset + 13] = color.g;
      _matricesData[offset + 14] = color.b;
      _matricesData[offset + 15] = color.a;
    } else {
      _matricesData[offset + 12] = 1.0;
      _matricesData[offset + 13] = 1.0;
      _matricesData[offset + 14] = 1.0;
      _matricesData[offset + 15] = 1.0;
    }

    final instIdx = _instanceCount;
    _writePackedLightIndices(
      instIdx,
      _pack4Bytes(pointLightIndices, 0),
      _pack4Bytes(pointLightIndices, 4),
      _pack4Bytes(spotLightIndices, 0),
      _pack4Bytes(spotLightIndices, 4),
    );
    _instanceCount++;
    return instIdx;
  }

  /// Appends pre-packed 3x4 matrices (12 floats each) and per-instance RGBA colors (4 floats each),
  /// multiplied by an optional uniform [tint] (defaults to white), plus optional light indices.
  /// Writes directly into the internal buffer without temporary allocations.
  /// Returns the starting instance offset index.
  int appendMatricesAndColors(
    Float32List matrices,
    Float32List colors,
    int count, {
    Vector4? tint,
    Uint8List? pointLightIndices,
    Uint8List? spotLightIndices,
  }) {
    _ensureCapacity(count);
    final startOffset = _instanceCount * floatsPerInstance;
    final tr = tint?.r ?? 1.0;
    final tg = tint?.g ?? 1.0;
    final tb = tint?.b ?? 1.0;
    final ta = tint?.a ?? 1.0;

    final p0 = _pack4Bytes(pointLightIndices, 0);
    final p1 = _pack4Bytes(pointLightIndices, 4);
    final s0 = _pack4Bytes(spotLightIndices, 0);
    final s1 = _pack4Bytes(spotLightIndices, 4);

    final instIdx = _instanceCount;
    for (int i = 0; i < count; i++) {
      final srcM = i * 12;
      final srcC = i * 4;
      final dst = startOffset + i * floatsPerInstance;
      for (int m = 0; m < 12; m++) {
        _matricesData[dst + m] = matrices[srcM + m];
      }
      _matricesData[dst + 12] = colors[srcC + 0] * tr;
      _matricesData[dst + 13] = colors[srcC + 1] * tg;
      _matricesData[dst + 14] = colors[srcC + 2] * tb;
      _matricesData[dst + 15] = colors[srcC + 3] * ta;
      _writePackedLightIndices(instIdx + i, p0, p1, s0, s1);
    }

    _instanceCount += count;
    return instIdx;
  }

  /// Uploads all accumulated matrices and colors to the GPU buffer.
  void upload() {
    if (_instanceCount == 0) return;

    _buffer ??= gl.createBuffer();
    gl.bindBuffer(WebGL.ARRAY_BUFFER, _buffer);

    final view = Float32List.sublistView(_matricesData, 0, _instanceCount * floatsPerInstance);
    gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(view), WebGL.DYNAMIC_DRAW);
    gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
  }

  /// Binds the instance attributes:
  /// - locations 7, 8, 9: model matrix rows 0..2 (16 bytes each)
  /// - location 10: instance color vec4 (16 bytes)
  /// - location 11: point/spot light indices uvec4 (16 bytes: 8x uint8 point + 8x uint8 spot)
  /// Stride: 80 bytes (20 floats).
  void bindAttributes({int instanceOffset = 0}) {
    if (_buffer == null) return;

    gl.bindBuffer(WebGL.ARRAY_BUFFER, _buffer);
    final int baseByteOffset = instanceOffset * bytesPerInstance;

    // Model matrix 3x4 (locations 7, 8, 9)
    for (int i = 0; i < 3; i++) {
      final loc = M3Program.locInstance + i;
      gl.enableVertexAttribArray(loc);
      gl.vertexAttribPointer(loc, 4, WebGL.FLOAT, false, bytesPerInstance, baseByteOffset + i * 16);
      gl.vertexAttribDivisor(loc, 1);
    }

    // color (location 10)
    final locColor = M3Program.locInstanceColor;
    gl.enableVertexAttribArray(locColor);
    gl.vertexAttribPointer(locColor, 4, WebGL.FLOAT, false, bytesPerInstance, baseByteOffset + 48);
    gl.vertexAttribDivisor(locColor, 1);

    // points, spots index (location 11)
    final locLightIdx = M3Program.locInstancePointSpotIndex;
    gl.enableVertexAttribArray(locLightIdx);
    if (kIsWeb) {
      gl.vertexAttribIPointer(
        locLightIdx,
        4,
        WebGL.UNSIGNED_INT,
        bytesPerInstance,
        baseByteOffset + lightIndexByteOffset,
      );
    } else {
      M3AngleNative.vertexAttribIPointer(
        locLightIdx,
        4,
        WebGL.UNSIGNED_INT,
        bytesPerInstance,
        baseByteOffset + lightIndexByteOffset,
      );
    }
    gl.vertexAttribDivisor(locLightIdx, 1);
  }

  /// Unbinds instance attributes.
  void unbindAttributes() {
    for (int i = 0; i < 3; i++) {
      final loc = M3Program.locInstance + i;
      gl.disableVertexAttribArray(loc);
      gl.vertexAttribDivisor(loc, 0);
    }
    final locColor = M3Program.locInstanceColor;
    gl.disableVertexAttribArray(locColor);
    gl.vertexAttribDivisor(locColor, 0);

    final locLightIdx = M3Program.locInstancePointSpotIndex;
    gl.disableVertexAttribArray(locLightIdx);
    gl.vertexAttribDivisor(locLightIdx, 0);

    gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
  }

  void dispose() {
    if (_buffer != null) {
      gl.deleteBuffer(_buffer!);
      _buffer = null;
    }
    _instanceCount = 0;
  }
}
