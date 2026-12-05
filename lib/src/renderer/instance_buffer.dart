// Macbear3D engine
import '../m3_internal.dart';

/// A dynamic ring/streaming buffer for uploading per-instance model matrices and colors (3x4 affine + RGBA color, 16 floats = 64 bytes).
///
/// Unifies both single-object and instanced draw calls into a single VBO-based path.
class M3InstanceBuffer {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  /// Default initial capacity: 4096 instances (4096 * 16 floats = 65536 floats = 256 KB).
  static const int defaultInitialCapacity = 4096;

  /// 16 floats per instance (12 floats for 3x4 matrix + 4 floats for RGBA color) = 64 bytes
  static const int floatsPerInstance = 16;
  static const int bytesPerInstance = floatsPerInstance * 4; // 64 bytes

  int _capacity;
  Float32List _matricesData;
  int _instanceCount = 0;

  Buffer? _buffer;
  Buffer? get buffer => _buffer;

  M3InstanceBuffer({int initialCapacity = defaultInitialCapacity})
    : _capacity = initialCapacity,
      _matricesData = Float32List(initialCapacity * floatsPerInstance);

  int get instanceCount => _instanceCount;
  int get capacity => _capacity;

  static final M3InstanceBuffer single = M3InstanceBuffer(initialCapacity: 1);

  /// Sets and uploads a single 4x4 matrix and color (defaults to identity and white).
  void setSingleMatrix([Matrix4? mat, Vector4? color]) {
    reset();
    appendMatrix(mat ?? Matrix4.identity(), color: color);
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
      _capacity = newCap;

      // Re-allocate GPU buffer
      if (_buffer != null) {
        gl.deleteBuffer(_buffer!);
        _buffer = null;
      }
    }
  }

  /// Appends a single 4x4 matrix as a 3x4 affine matrix (12 floats, row-major) and color (4 floats).
  /// Returns the instance offset index (in units of instances, multiply by 64 for byte offset).
  int appendMatrix(Matrix4 mat, {Vector4? color}) {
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
    _instanceCount++;
    return instIdx;
  }

  /// Appends pre-packed interleaved instance data (16 floats each: 12 matrix + 4 color) from [data].
  /// Returns the starting instance offset index.
  int appendInstancesData(Float32List data, int count) {
    _ensureCapacity(count);
    final offset = _instanceCount * floatsPerInstance;
    final copyLen = count * floatsPerInstance;
    _matricesData.setRange(offset, offset + copyLen, data);

    final instIdx = _instanceCount;
    _instanceCount += count;
    return instIdx;
  }

  /// Appends pre-packed 3x4 matrices (12 floats each) with a uniform color.
  /// Converts into interleaved 16 floats.
  /// Returns the starting instance offset index.
  int appendMatricesData(Float32List matrices, int count, {Vector4? color}) {
    _ensureCapacity(count);
    final startOffset = _instanceCount * floatsPerInstance;
    final cr = color?.r ?? 1.0;
    final cg = color?.g ?? 1.0;
    final cb = color?.b ?? 1.0;
    final ca = color?.a ?? 1.0;

    for (int i = 0; i < count; i++) {
      final src = i * 12;
      final dst = startOffset + i * floatsPerInstance;
      // Copy 12 floats of 3x4 matrix
      for (int m = 0; m < 12; m++) {
        _matricesData[dst + m] = matrices[src + m];
      }
      // Set color
      _matricesData[dst + 12] = cr;
      _matricesData[dst + 13] = cg;
      _matricesData[dst + 14] = cb;
      _matricesData[dst + 15] = ca;
    }

    final instIdx = _instanceCount;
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
  /// Stride: 64 bytes (16 floats).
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

    // Instance color (location 10)
    final locColor = M3Program.locInstanceColor;
    gl.enableVertexAttribArray(locColor);
    gl.vertexAttribPointer(locColor, 4, WebGL.FLOAT, false, bytesPerInstance, baseByteOffset + 48);
    gl.vertexAttribDivisor(locColor, 1);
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
