import 'dart:typed_data';

import 'package:vector_math/vector_math_lists.dart';
import 'package:image/image.dart' as img;

// Macbear3D engine
import '../m3_internal.dart';

// 1. 預設匯入 native: 編譯環境有 dart.library.io (Mobile/Desktop)
import '../util/platform/platform_info_native.dart'
    // 2. 如果編譯環境有 dart.library.js_interop (Web)，改用 web 版
    if (dart.library.js_interop) '../util/platform/platform_info_web.dart';

import 'text/contour.dart';
import 'text/ear_clipping.dart';

// part for geom
part 'debug/debug_axis_geom.dart';
part 'debug/debug_sphere_geom.dart';
part 'primitive/box_geom.dart';
part 'primitive/capsule_geom.dart';
part 'primitive/cylinder_geom.dart';
part 'primitive/ellipsoid_geom.dart';
part 'primitive/line_geom.dart';
part 'primitive/octahedral_geom.dart';
part 'primitive/plane_geom.dart';
part 'primitive/pyramid_geom.dart';
part 'primitive/sphere_geom.dart';
part 'primitive/torus_geom.dart';
part 'terrain/tiled_terrain.dart';
part 'terrain/terrain_geom.dart';
part 'terrain/terrain_tile_geom.dart';
part 'text/text_geom.dart';
part 'gltf_geom.dart';
part 'obj_geom.dart';

enum M3ShadingMode { flat, smooth }

/// Internal class to manage index buffers for geometry rendering.
///
/// Handles both face indices (for solid rendering) and edge indices
/// (for wireframe rendering).
class _M3Indices {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  // always GL_TRIANGLES, GL_TRIANGLE_STRIP, GL_LINES, GL_LINE_STRIP
  // not supported: GL_TRIANGLE_FAN, GL_LINE_LOOP
  final int _primitiveType;
  int _count = 0; // element count
  int _indexType = WebGL.UNSIGNED_SHORT; // or WebGL.UNSIGNED_INT for 32 bits index
  Buffer? _indexBuffer;
  dynamic _pendingIndices;

  _M3Indices(this._primitiveType, TypedData indices) {
    dynamic idxList;
    if (indices is Uint16List) {
      idxList = toU16List(indices);
      _indexType = WebGL.UNSIGNED_SHORT;
      _count = indices.length;
    } else if (indices is Uint32List) {
      idxList = toU32List(indices);
      _indexType = WebGL.UNSIGNED_INT;
      _count = indices.length;
    } else {
      throw ArgumentError('indices must be Uint16List or Uint32List');
    }

    _pendingIndices = idxList;
  }

  int get primitiveCount {
    switch (_primitiveType) {
      case WebGL.TRIANGLES:
        return _count ~/ 3;
      case WebGL.TRIANGLE_STRIP:
        return _count > 2 ? _count - 2 : 0;
      case WebGL.LINES:
        return _count ~/ 2;
      case WebGL.LINE_STRIP:
        return _count > 1 ? _count - 1 : 0;
      case WebGL.POINTS:
        return _count;
      default:
        return 0;
    }
  }

  /// Draws the indexed geometry using the current rendering context.
  void draw({int instanceCount = 1}) {
    if (_indexBuffer == null) {
      _indexBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ELEMENT_ARRAY_BUFFER, _indexBuffer);
      gl.bufferData(WebGL.ELEMENT_ARRAY_BUFFER, _pendingIndices, WebGL.STATIC_DRAW);
      _pendingIndices = null;
    }
    gl.bindBuffer(WebGL.ELEMENT_ARRAY_BUFFER, _indexBuffer);
    if (instanceCount == 1) {
      gl.drawElements(_primitiveType, _count, _indexType, 0);
    } else {
      gl.drawElementsInstanced(_primitiveType, _count, _indexType, 0, instanceCount);
    }
  }

  /// Releases GPU resources associated with this index buffer.
  void dispose() {
    if (_indexBuffer != null) gl.deleteBuffer(_indexBuffer!);
    _indexBuffer = null;
    _pendingIndices = null;
  }
}

/// Bounding box and sphere for geometry.
class M3Bounding {
  Aabb3 aabb = Aabb3();
  Sphere sphere = Sphere();
}

typedef BindFunc = void Function({int instanceOffset});

/// Abstract base class for all 3D geometry primitives.
///
/// Provides vertex buffer management, rendering methods, and support for
/// positions, normals, UV coordinates, colors, and skeletal animation data.
abstract class M3Geom {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;
  static const int radialSegments = 16;

  String name = "Noname";
  M3Bounding localBounding = M3Bounding();

  int _vertexCount = 0;
  Vector3List? _vertices; // vertex positions
  Vector3List? _normals; // vertex normals
  Vector2List? _uvs; // vertex texture coordinates(u,v)
  Vector4List? _tangents; // vertex tangents (for normal mapping)
  Vector3List? _colors; // vertex colors
  Uint16List? _joints; // vertex bone indices (4 per vertex)
  Float32List? _weights; // vertex bone weights (4 per vertex)

  // VBO: vertex buffer object
  Buffer? _vertexBuffer;
  Buffer? _normalBuffer;
  Buffer? _tangentBuffer; // buffer for tangents
  Buffer? _uvBuffer;
  Buffer? _colorBuffer;
  Buffer? _jointBuffer;
  Buffer? _weightBuffer;

  VertexArrayObject? _vao;
  static final VertexArrayObject _nullVao = VertexArrayObject(kIsWeb ? null : 0);

  // list of indices for faces and edges
  final List<_M3Indices> _faceIndices = []; // solid faces
  final List<_M3Indices> _edgeIndices = []; // wireframe edges
  // Triangle indices queued for wireframe generation, built only
  // on first wireframe draw/count instead of at load time.
  final List<List<int>> _pendingEdgeSources = [];

  void _ensureEdgeIndices() {
    if (_pendingEdgeSources.isEmpty) return;
    final sources = List.of(_pendingEdgeSources);
    _pendingEdgeSources.clear();
    for (final indices in sources) {
      _buildEdgeIndices(indices);
    }
  }

  int get vertexCount => _vertexCount;
  int getTriangleCount({M3FillMode fillMode = .solid}) {
    int count = 0;
    if (fillMode == .wireframe) _ensureEdgeIndices();
    final indices = fillMode == .solid ? _faceIndices : _edgeIndices;
    for (var surface in indices) {
      count += surface.primitiveCount;
    }
    return count;
  }

  @override
  String toString() {
    return 'M3Geom{vertexCount: $_vertexCount, name: $name}';
  }

  void _init({
    required int vertexCount,
    bool withNormals = false,
    bool withUV = false,
    bool withColors = false,
    bool withSkinning = false,
  }) {
    assert(vertexCount >= 0, 'indexCount must be non-negative');
    _vertexCount = vertexCount;
    _vertices = Vector3List(vertexCount);
    if (withNormals) {
      _normals = Vector3List(vertexCount);
    }
    if (withUV) {
      _uvs = Vector2List(vertexCount);
    }
    if (withNormals && withUV) {
      _tangents = Vector4List(vertexCount);
    }
    if (withColors) {
      _colors = Vector3List(vertexCount);
    }
    if (withSkinning && vertexCount > 0) {
      // Joint and weights are usually 4 per vertex
      _joints = Uint16List(vertexCount * 4);
      _weights = Float32List(vertexCount * 4);
    }
  }

  bool _pendingUpload = false;

  /// Finalizes geometry: bounds computed on CPU now; GL upload is
  /// deferred to first draw so constructing geometry needs no GL
  /// context (unit tests, pre-init loading).
  void _createVBO() {
    if (_vertices == null) {
      return;
    }
    // calculate AABB, boundingSphere
    if (_vertexCount > 0) {
      final v = Vector3.zero();
      _vertices!.load(0, v);
      localBounding.aabb.min.setFrom(v);
      localBounding.aabb.max.setFrom(v);
      for (int i = 1; i < _vertexCount; i++) {
        _vertices!.load(i, v);
        localBounding.aabb.hullPoint(v);
      }

      // Update bounding sphere
      localBounding.aabb.copyCenter(localBounding.sphere.center);
      localBounding.sphere.radius = localBounding.aabb.min.distanceTo(localBounding.aabb.max) * 0.5;
    }

    _pendingUpload = true;
  }

  void _ensureUploaded() {
    if (!_pendingUpload) return;
    _pendingUpload = false;
    if (_vertices == null) return;
    _vertexBuffer = gl.createBuffer();
    gl.bindBuffer(WebGL.ARRAY_BUFFER, _vertexBuffer);
    gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_vertices!.buffer), WebGL.STATIC_DRAW);
    _vertices = null;

    if (_normals != null) {
      _normalBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _normalBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_normals!.buffer), WebGL.STATIC_DRAW);
      _normals = null;
    }

    if (_uvs != null) {
      _uvBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _uvBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_uvs!.buffer), WebGL.STATIC_DRAW);
      _uvs = null;
    }

    if (_tangents != null) {
      _tangentBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _tangentBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_tangents!.buffer), WebGL.STATIC_DRAW);
      _tangents = null;
    }

    if (_colors != null) {
      _colorBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _colorBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_colors!.buffer), WebGL.STATIC_DRAW);
      _colors = null;
    }

    if (_joints != null) {
      _jointBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _jointBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toU16List(_joints!), WebGL.STATIC_DRAW);
      _joints = null;
    }

    if (_weights != null) {
      _weightBuffer = gl.createBuffer();
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _weightBuffer);
      gl.bufferData(WebGL.ARRAY_BUFFER, toF32List(_weights!), WebGL.STATIC_DRAW);
      _weights = null;
    }

    // M3Log.h('M3Geom: $name ', 'VBO created $_vertexCount');
    _createVAO();
  }

  /// Create the Vertex Array Object (VAO) with standard attribute bindings.
  void _createVAO() {
    _vao = gl.createVertexArray();
    gl.bindVertexArray(_vao!);

    _bindVertexAttributes();

    gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
    gl.bindVertexArray(_nullVao);
    // M3Log.i('M3Geom: $name ', 'VAO created');
  }

  /// Computes vertex normals automatically based on triangle geometry.
  ///
  /// This method should be called after filling [_vertices] and providing [indices],
  /// but before calling [_createVBO()].
  void computeNormals(List<int> indices) {
    if (_vertices == null || _vertexCount == 0 || indices.isEmpty) return;

    // 1. Initialize normals if not already present
    _normals ??= Vector3List(_vertexCount);
    for (int i = 0; i < _vertexCount; i++) {
      _normals!.setValues(i, 0.0, 0.0, 0.0);
    }

    final vA = Vector3.zero();
    final vB = Vector3.zero();
    final vC = Vector3.zero();
    final edge1 = Vector3.zero();
    final edge2 = Vector3.zero();
    final triNormal = Vector3.zero();

    // 2. Accumulate face normals for each vertex
    for (int i = 0; i < indices.length - 2; i += 3) {
      final i1 = indices[i];
      final i2 = indices[i + 1];
      final i3 = indices[i + 2];

      _vertices!.load(i1, vA);
      _vertices!.load(i2, vB);
      _vertices!.load(i3, vC);

      edge1.setFrom(vB);
      edge1.sub(vA);
      edge2.setFrom(vC);
      edge2.sub(vA);

      edge1.crossInto(edge2, triNormal);
      if (triNormal.length2 < 1e-10) continue; // Skip degenerate triangles
      triNormal.normalize();

      // Accumulate into vertex normals
      for (final idx in [i1, i2, i3]) {
        _normals!.load(idx, vA);
        vA.add(triNormal);
        _normals!.setValues(idx, vA.x, vA.y, vA.z);
      }
    }

    // 3. Normalize all vertex normals for smooth shading
    for (int i = 0; i < _vertexCount; i++) {
      _normals!.load(i, vA);
      if (vA.length2 > 0) {
        vA.normalize();
        _normals!.setValues(i, vA.x, vA.y, vA.z);
      }
    }

    // 4. Auto-compute tangents when UVs are available
    if (_uvs != null) {
      _computeTangents(indices);
    }
  }

  /// Computes vertex tangents using positions, normals, and UVs.
  ///
  /// Uses the Lengyel algorithm: accumulates tangent/bitangent per triangle,
  /// then Gram–Schmidt orthogonalises against the vertex normal and stores the
  /// handedness (±1) in tangent.w so the shader can reconstruct the bitangent.
  ///
  /// Must be called **after** [_vertices], [_normals] and [_uvs] are filled
  /// and **before** [_createVBO].
  void _computeTangents(List<int> indices) {
    if (_vertices == null || _normals == null || _uvs == null) return;
    if (_vertexCount == 0 || indices.isEmpty) return;

    // Accumulator arrays – tan1 (sdir) and tan2 (tdir) per vertex
    final tan1 = List<Vector3>.generate(_vertexCount, (_) => Vector3.zero());
    final tan2 = List<Vector3>.generate(_vertexCount, (_) => Vector3.zero());

    final vA = Vector3.zero(), vB = Vector3.zero(), vC = Vector3.zero();
    final uvA = Vector2.zero(), uvB = Vector2.zero(), uvC = Vector2.zero();
    final sdir = Vector3.zero(), tdir = Vector3.zero();

    for (int i = 0; i < indices.length - 2; i += 3) {
      final i1 = indices[i], i2 = indices[i + 1], i3 = indices[i + 2];

      _vertices!.load(i1, vA);
      _vertices!.load(i2, vB);
      _vertices!.load(i3, vC);

      _uvs!.load(i1, uvA);
      _uvs!.load(i2, uvB);
      _uvs!.load(i3, uvC);

      final double x1 = vB.x - vA.x, x2 = vC.x - vA.x;
      final double y1 = vB.y - vA.y, y2 = vC.y - vA.y;
      final double z1 = vB.z - vA.z, z2 = vC.z - vA.z;

      final double s1 = uvB.x - uvA.x, s2 = uvC.x - uvA.x;
      final double t1 = uvB.y - uvA.y, t2 = uvC.y - uvA.y;

      final double denom = s1 * t2 - s2 * t1;
      if (denom.abs() < 1e-10) continue; // degenerate UV triangle
      final double r = 1.0 / denom;

      sdir.setValues((t2 * x1 - t1 * x2) * r, (t2 * y1 - t1 * y2) * r, (t2 * z1 - t1 * z2) * r);
      tdir.setValues((s1 * x2 - s2 * x1) * r, (s1 * y2 - s2 * y1) * r, (s1 * z2 - s2 * z1) * r);

      for (final idx in [i1, i2, i3]) {
        tan1[idx].add(sdir);
        tan2[idx].add(tdir);
      }
    }

    // Gram–Schmidt orthogonalise and store handedness in w
    _tangents ??= Vector4List(_vertexCount);

    final n = Vector3.zero();
    final t = Vector3.zero();
    final tmp = Vector3.zero();

    for (int i = 0; i < _vertexCount; i++) {
      _normals!.load(i, n);
      t.setFrom(tan1[i]);

      // Gram–Schmidt: t = normalize(t - n * dot(n, t))
      tmp.setFrom(n);
      tmp.scale(n.dot(t));
      t.sub(tmp);
      if (t.length2 > 1e-10) t.normalize();

      // Handedness: w = (dot(cross(n, t), tan2[i]) > 0) ? -1 : 1
      n.crossInto(t, tmp);
      final double hand = tmp.dot(tan2[i]) > 0.0 ? -1.0 : 1.0;

      _tangents!.setValues(i, t.x, t.y, t.z, hand);
    }
  }

  /// Generates wireframe edge indices from triangle indices.
  ///
  /// Optimized to add each edge only once.
  void _generateEdgeIndices(List<int> indices) {
    if (indices.isEmpty) return;
    _pendingEdgeSources.add(List.of(indices));
  }

  void _buildEdgeIndices(List<int> indices) {

    final Set<int> edges = {};
    final List<int> lineIndices = [];

    void addEdge(int i1, int i2) {
      final int a = i1 < i2 ? i1 : i2;
      final int b = i1 < i2 ? i2 : i1;
      final int key = (a << 16) | b;
      if (edges.add(key)) {
        lineIndices.add(a);
        lineIndices.add(b);
      }
    }

    for (int i = 0; i < indices.length - 2; i += 3) {
      addEdge(indices[i], indices[i + 1]);
      addEdge(indices[i + 1], indices[i + 2]);
      addEdge(indices[i + 2], indices[i]);
    }

    if (lineIndices.isNotEmpty) {
      final indices = (_vertexCount > 65535) ? Uint32List.fromList(lineIndices) : Uint16List.fromList(lineIndices);
      _edgeIndices.add(_M3Indices(WebGL.LINES, indices));
    }
  }

  /// Releases all GPU resources associated with this geometry.
  void dispose() {
    if (_vertexBuffer != null) {
      gl.deleteBuffer(_vertexBuffer!);
      _vertexBuffer = null;
    }
    if (_normalBuffer != null) {
      gl.deleteBuffer(_normalBuffer!);
      _normalBuffer = null;
    }
    if (_uvBuffer != null) {
      gl.deleteBuffer(_uvBuffer!);
      _uvBuffer = null;
    }
    if (_tangentBuffer != null) {
      gl.deleteBuffer(_tangentBuffer!);
      _tangentBuffer = null;
    }
    if (_colorBuffer != null) {
      gl.deleteBuffer(_colorBuffer!);
      _colorBuffer = null;
    }
    if (_jointBuffer != null) {
      gl.deleteBuffer(_jointBuffer!);
      _jointBuffer = null;
    }
    if (_weightBuffer != null) {
      gl.deleteBuffer(_weightBuffer!);
      _weightBuffer = null;
    }
    if (_vao != null) {
      gl.deleteVertexArray(_vao!);
      _vao = null;
    }
    _vertices = null;
    _normals = null;
    _uvs = null;
    _tangents = null;
    _colors = null;
    _joints = null;
    _weights = null;

    // dispose indices
    for (var surface in _faceIndices) {
      surface.dispose();
    }
    for (var wireframe in _edgeIndices) {
      wireframe.dispose();
    }
    _faceIndices.clear();
    _edgeIndices.clear();
    _pendingEdgeSources.clear();
  }

  /// Binds all existing vertex attribute buffers and configures their attribute pointers.
  void _bindVertexAttributes() {
    if (_vertexBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _vertexBuffer);
      gl.enableVertexAttribArray(M3Program.locVertex);
      gl.vertexAttribPointer(M3Program.locVertex, 3, WebGL.FLOAT, false, 0, 0);
    }
    if (_colorBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _colorBuffer);
      gl.enableVertexAttribArray(M3Program.locColor);
      gl.vertexAttribPointer(M3Program.locColor, 3, WebGL.FLOAT, false, 0, 0);
    }
    if (_normalBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _normalBuffer);
      gl.enableVertexAttribArray(M3Program.locNormal);
      gl.vertexAttribPointer(M3Program.locNormal, 3, WebGL.FLOAT, false, 0, 0);
    }
    if (_uvBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _uvBuffer);
      gl.enableVertexAttribArray(M3Program.locUV);
      gl.vertexAttribPointer(M3Program.locUV, 2, WebGL.FLOAT, false, 0, 0);
    }
    if (_tangentBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _tangentBuffer);
      gl.enableVertexAttribArray(M3Program.locTangent);
      gl.vertexAttribPointer(M3Program.locTangent, 4, WebGL.FLOAT, false, 0, 0);
    }
    if (_jointBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _jointBuffer);
      gl.enableVertexAttribArray(M3Program.locBoneIndex);
      if (kIsWeb) {
        gl.vertexAttribIPointer(M3Program.locBoneIndex, 4, WebGL.UNSIGNED_SHORT, 0, 0);
      } else {
        M3AngleNative.vertexAttribIPointer(M3Program.locBoneIndex, 4, WebGL.UNSIGNED_SHORT, 0, 0);
      }
    }
    if (_weightBuffer != null) {
      gl.bindBuffer(WebGL.ARRAY_BUFFER, _weightBuffer);
      gl.enableVertexAttribArray(M3Program.locBoneWeight);
      gl.vertexAttribPointer(M3Program.locBoneWeight, 4, WebGL.FLOAT, false, 0, 0);
    }
  }

  /// Disables all vertex attributes that were enabled by [_bindVertexAttributes].
  void _unbindVertexAttributes() {
    if (_vertexBuffer != null) gl.disableVertexAttribArray(M3Program.locVertex);
    if (_colorBuffer != null) gl.disableVertexAttribArray(M3Program.locColor);
    if (_normalBuffer != null) gl.disableVertexAttribArray(M3Program.locNormal);
    if (_uvBuffer != null) gl.disableVertexAttribArray(M3Program.locUV);
    if (_tangentBuffer != null) gl.disableVertexAttribArray(M3Program.locTangent);
    if (_jointBuffer != null) gl.disableVertexAttribArray(M3Program.locBoneIndex);
    if (_weightBuffer != null) gl.disableVertexAttribArray(M3Program.locBoneWeight);
    gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
  }

  void setInstanceBuffer(BindFunc bindAttributes, {int instanceOffset = 0}) {
    _ensureUploaded();
    // If VAO is used, bind instance attributes into the VAO (3 vec4: locations 7..9)
    if (_vao != null) {
      gl.bindVertexArray(_vao!);
      bindAttributes(instanceOffset: instanceOffset);
      gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
      gl.bindVertexArray(_nullVao);
    } else {
      bindAttributes(instanceOffset: instanceOffset);
      gl.bindBuffer(WebGL.ARRAY_BUFFER, null);
    }
  }

  /// Renders the geometry.
  ///
  /// In the unified VBO instancing model, this draws 1 instance by default.
  /// If [worldMatrix] is provided, it configures the single-instance model matrix.
  void draw({required Matrix4 worldMatrix, Vector4? color, M3FillMode fillMode = .solid}) {
    M3InstanceBuffer.single.setSingleMatrix(worldMatrix, color);
    setInstanceBuffer(M3InstanceBuffer.single.bindAttributes);
    drawInstanced(instanceCount: 1, fillMode: fillMode);
    if (_vao == null) {
      M3InstanceBuffer.single.unbindAttributes();
    }
    // M3Log.h('M3Geom single Draw', 'Single Draw');
  }

  /// Renders multiple instances of the geometry using instanced rendering.
  ///
  /// If [instanceCount] is null, defaults to 1.
  void drawInstanced({int instanceCount = 1, M3FillMode fillMode = .solid}) {
    if (instanceCount <= 0) return;
    _ensureUploaded();

    if (_vao != null) {
      gl.bindVertexArray(_vao!);
    } else {
      _bindVertexAttributes();
    }

    if (fillMode == .wireframe) _ensureEdgeIndices();
    List<_M3Indices> drawSurfaces = fillMode == .solid ? _faceIndices : _edgeIndices;
    for (var surface in drawSurfaces) {
      surface.draw(instanceCount: instanceCount);
    }

    if (_vao != null) {
      gl.bindVertexArray(_nullVao);
    } else {
      _unbindVertexAttributes();
    }
  }
}
