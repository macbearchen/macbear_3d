// Macbear3D engine
import '../m3_internal.dart';

/// A dynamic ring/streaming buffer for uploading per-instance model matrices (3x4 affine, 12 floats).
///
/// Unifies both single-object and instanced draw calls into a single VBO-based path.
class M3InstanceBuffer {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  /// Default initial capacity: 4096 instances (4096 * 12 floats = 49152 floats = 192 KB).
  static const int defaultInitialCapacity = 4096;

  int _capacity;
  Float32List _matricesData;
  int _instanceCount = 0;

  Buffer? _buffer;
  Buffer? get buffer => _buffer;

  M3InstanceBuffer({int initialCapacity = defaultInitialCapacity})
    : _capacity = initialCapacity,
      _matricesData = Float32List(initialCapacity * 12);

  int get instanceCount => _instanceCount;
  int get capacity => _capacity;

  /// Sets and uploads a single 4x4 matrix (defaults to identity).
  void setSingleMatrix([Matrix4? mat]) {
    reset();
    appendMatrix(mat ?? Matrix4.identity());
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
      final newBuf = Float32List(newCap * 12);
      newBuf.setRange(0, _instanceCount * 12, _matricesData);
      _matricesData = newBuf;
      _capacity = newCap;

      // Re-allocate GPU buffer
      if (_buffer != null) {
        gl.deleteBuffer(_buffer!);
        _buffer = null;
      }
    }
  }

  /// Appends a single 4x4 matrix as a 3x4 affine matrix (12 floats, row-major).
  /// Returns the instance offset index (in units of instances, multiply by 48 for byte offset).
  int appendMatrix(Matrix4 mat) {
    _ensureCapacity(1);
    final offset = _instanceCount * 12;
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

    final instIdx = _instanceCount;
    _instanceCount++;
    return instIdx;
  }

  /// Appends pre-packed 3x4 matrices (12 floats each) from [data].
  /// Returns the starting instance offset index.
  int appendMatricesData(Float32List data, int count) {
    _ensureCapacity(count);
    final offset = _instanceCount * 12;
    final copyLen = count * 12;
    _matricesData.setRange(offset, offset + copyLen, data);

    final instIdx = _instanceCount;
    _instanceCount += count;
    return instIdx;
  }

  /// Uploads all accumulated matrices to the GPU buffer.
  void upload() {
    if (_instanceCount == 0) return;

    _buffer ??= gl.createBuffer();
    gl.bindBuffer(WebGL.ARRAY_BUFFER, _buffer);

    final view = Float32List.sublistView(_matricesData, 0, _instanceCount * 12);
    gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(view), WebGL.DYNAMIC_DRAW);
    gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
  }

  /// Binds the instance attributes (locations 7, 8, 9) starting at [instanceOffset].
  void bindAttributes({int instanceOffset = 0}) {
    if (_buffer == null) return;

    gl.bindBuffer(WebGL.ARRAY_BUFFER, _buffer);
    final int baseByteOffset = instanceOffset * 48; // 3 rows * 4 floats * 4 bytes

    for (int i = 0; i < 3; i++) {
      final loc = M3Program.locInstance + i;
      gl.enableVertexAttribArray(loc);
      gl.vertexAttribPointer(loc, 4, WebGL.FLOAT, false, 48, baseByteOffset + i * 16);
      gl.vertexAttribDivisor(loc, 1);
    }
  }

  /// Unbinds instance attributes.
  void unbindAttributes() {
    for (int i = 0; i < 3; i++) {
      final loc = M3Program.locInstance + i;
      gl.disableVertexAttribArray(loc);
      gl.vertexAttribDivisor(loc, 0);
    }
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
