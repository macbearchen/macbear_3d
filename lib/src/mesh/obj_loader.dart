import 'package:flutter/services.dart' show rootBundle;
import 'package:vector_math/vector_math.dart';
import '../geom/geom.dart';

/// Parsed OBJ buffers, before GPU upload. Returned by
/// [M3ObjLoader.parseData] so parsing is testable without a GL
/// context.
class M3ObjData {
  final List<double> vertices;
  final List<double> normals;
  final List<double> uvs;
  final List<int> indices;

  const M3ObjData(this.vertices, this.normals, this.uvs, this.indices);

  int get vertexCount => vertices.length ~/ 3;
}

/// Loader for Wavefront (.obj) 3D model files.
///
/// Handles `v`/`vn`/`vt`/`f`, negative (relative) indices, polygon
/// faces triangulated by ear clipping (concave polygons included),
/// and smooth-normal computation when the file has no `vn`.
/// Materials/groups (`mtllib`/`usemtl`/`o`/`g`) are ignored: the
/// result is a single geometry with one material.
class M3ObjLoader {
  /// Loads an OBJ file from the assets folder.
  ///
  /// Note: This method is primarily used for local assets. For unified loading,
  /// use [M3Mesh.load] instead.
  static Future<M3Geom> load(String path) async {
    final data = await rootBundle.loadString('assets/$path');
    return parse(data, path);
  }

  /// Parses raw OBJ string data into an [M3Geom] object.
  static M3Geom parse(String data, String name) {
    final parsed = parseData(data, name);
    final geom = M3ObjGeom(parsed.vertices, parsed.normals, parsed.uvs, parsed.indices);
    geom.name = name;
    return geom;
  }

  /// Parses raw OBJ string data into plain buffers (no GL).
  ///
  /// Throws a [FormatException] naming the line for malformed
  /// vertices/faces or out-of-range indices.
  static M3ObjData parseData(String data, String name) {
    final vertices = <Vector3>[];
    final normals = <Vector3>[];
    final uvs = <Vector2>[];

    final indices = <int>[];
    final finalVertices = <double>[];
    final finalNormals = <double>[];
    final finalUvs = <double>[];
    final uniqueVertices = <(int, int, int), int>{};
    var anyMissingNormal = false;

    int resolveIndex(String token, int count, String kind, int lineNo) {
      final raw = int.tryParse(token);
      if (raw == null || raw == 0) {
        throw FormatException('OBJ "$name" line $lineNo: invalid $kind index "$token".');
      }
      // Negative indices are relative to the most recent element.
      final index = raw > 0 ? raw - 1 : count + raw;
      if (index < 0 || index >= count) {
        throw FormatException(
          'OBJ "$name" line $lineNo: $kind index $raw out of range ($count defined).',
        );
      }
      return index;
    }

    int processVertex(String vertexData, int lineNo) {
      final parts = vertexData.split('/');
      final vIndex = resolveIndex(parts[0], vertices.length, 'vertex', lineNo);
      final vtIndex = parts.length > 1 && parts[1].isNotEmpty
          ? resolveIndex(parts[1], uvs.length, 'uv', lineNo)
          : -1;
      final vnIndex = parts.length > 2 && parts[2].isNotEmpty
          ? resolveIndex(parts[2], normals.length, 'normal', lineNo)
          : -1;

      final key = (vIndex, vtIndex, vnIndex);
      final existing = uniqueVertices[key];
      if (existing != null) return existing;

      final v = vertices[vIndex];
      finalVertices.addAll([v.x, v.y, v.z]);
      if (vnIndex >= 0) {
        final vn = normals[vnIndex];
        finalNormals.addAll([vn.x, vn.y, vn.z]);
      } else {
        anyMissingNormal = true;
        finalNormals.addAll([0, 0, 0]); // filled by smooth-normal pass
      }
      if (vtIndex >= 0) {
        final vt = uvs[vtIndex];
        finalUvs.addAll([vt.x, vt.y]);
      } else {
        finalUvs.addAll([0, 0]);
      }
      final newIndex = uniqueVertices.length;
      uniqueVertices[key] = newIndex;
      return newIndex;
    }

    double parseDouble(String token, int lineNo) {
      final value = double.tryParse(token);
      if (value == null) {
        throw FormatException('OBJ "$name" line $lineNo: invalid number "$token".');
      }
      return value;
    }

    // Join backslash line continuations.
    final logical = data.replaceAll('\\\r\n', ' ').replaceAll('\\\n', ' ');
    final lines = logical.split('\n');
    for (int lineNo = 1; lineNo <= lines.length; lineNo++) {
      var line = lines[lineNo - 1].trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final hash = line.indexOf(' #');
      if (hash >= 0) line = line.substring(0, hash).trim();

      final parts = line.split(RegExp(r'\s+'));
      switch (parts[0]) {
        case 'v':
          if (parts.length < 4) {
            throw FormatException('OBJ "$name" line $lineNo: vertex needs 3 coordinates.');
          }
          vertices.add(Vector3(
            parseDouble(parts[1], lineNo),
            parseDouble(parts[2], lineNo),
            parseDouble(parts[3], lineNo),
          ));
        case 'vn':
          if (parts.length < 4) {
            throw FormatException('OBJ "$name" line $lineNo: normal needs 3 components.');
          }
          normals.add(Vector3(
            parseDouble(parts[1], lineNo),
            parseDouble(parts[2], lineNo),
            parseDouble(parts[3], lineNo),
          ));
        case 'vt':
          if (parts.length < 2) {
            throw FormatException('OBJ "$name" line $lineNo: uv needs at least 1 component.');
          }
          uvs.add(Vector2(
            parseDouble(parts[1], lineNo),
            parts.length > 2 ? parseDouble(parts[2], lineNo) : 0,
          ));
        case 'f':
          if (parts.length < 4) {
            throw FormatException('OBJ "$name" line $lineNo: face needs at least 3 vertices.');
          }
          final face = [for (int i = 1; i < parts.length; i++) processVertex(parts[i], lineNo)];
          indices.addAll(_triangulate(face, finalVertices));
        default:
          // mtllib/usemtl/o/g/s and anything else: single-geometry
          // loader, ignored by design.
          break;
      }
    }

    if (anyMissingNormal) {
      _computeSmoothNormals(finalVertices, finalNormals, indices);
    }
    return M3ObjData(finalVertices, finalNormals, finalUvs, indices);
  }

  /// Ear-clipping triangulation of a simple polygon (possibly
  /// concave), projected onto its dominant plane. [face] holds
  /// indices into the deduplicated vertex buffer.
  static List<int> _triangulate(List<int> face, List<double> positions) {
    if (face.length == 3) return List.of(face);

    Vector3 pos(int index) => Vector3(
          positions[index * 3],
          positions[index * 3 + 1],
          positions[index * 3 + 2],
        );

    // Polygon normal (Newell) picks the projection plane.
    final normal = Vector3.zero();
    for (int i = 0; i < face.length; i++) {
      final a = pos(face[i]);
      final b = pos(face[(i + 1) % face.length]);
      normal.x += (a.y - b.y) * (a.z + b.z);
      normal.y += (a.z - b.z) * (a.x + b.x);
      normal.z += (a.x - b.x) * (a.y + b.y);
    }
    final absNormal = [normal.x.abs(), normal.y.abs(), normal.z.abs()];
    final dropAxis = absNormal.indexOf(absNormal.reduce((a, b) => a > b ? a : b));
    Vector2 project(Vector3 p) => switch (dropAxis) {
          0 => Vector2(p.y, p.z),
          1 => Vector2(p.z, p.x),
          _ => Vector2(p.x, p.y),
        };
    final points = [for (final index in face) project(pos(index))];
    var area2 = 0.0;
    for (int i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      area2 += a.x * b.y - b.x * a.y;
    }
    final orientation = area2 >= 0 ? 1.0 : -1.0;

    double cross(Vector2 a, Vector2 b, Vector2 c) =>
        (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);

    bool pointInTriangle(Vector2 p, Vector2 a, Vector2 b, Vector2 c) {
      final d1 = cross(a, b, p) * orientation;
      final d2 = cross(b, c, p) * orientation;
      final d3 = cross(c, a, p) * orientation;
      // Boundary counts: a vertex on the ear edge would make
      // the diagonal pass through it and overlap later ears.
      return d1 >= 0 && d2 >= 0 && d3 >= 0;
    }

    final remaining = List<int>.generate(face.length, (i) => i);
    final result = <int>[];
    var guard = face.length * face.length;
    while (remaining.length > 3 && guard-- > 0) {
      var clipped = false;
      for (int i = 0; i < remaining.length; i++) {
        final prev = remaining[(i - 1 + remaining.length) % remaining.length];
        final curr = remaining[i];
        final next = remaining[(i + 1) % remaining.length];
        if (cross(points[prev], points[curr], points[next]) * orientation <= 0) continue;
        var empty = true;
        for (final other in remaining) {
          if (other == prev || other == curr || other == next) continue;
          if (pointInTriangle(points[other], points[prev], points[curr], points[next])) {
            empty = false;
            break;
          }
        }
        if (!empty) continue;
        result.addAll([face[prev], face[curr], face[next]]);
        remaining.removeAt(i);
        clipped = true;
        break;
      }
      if (!clipped) break; // Degenerate polygon; fall through to fan.
    }
    if (remaining.length == 3) {
      result.addAll([face[remaining[0]], face[remaining[1]], face[remaining[2]]]);
    } else {
      // Fallback fan for degenerate input rather than dropping faces.
      for (int i = 1; i + 1 < face.length; i++) {
        result.addAll([face[0], face[i], face[i + 1]]);
      }
    }
    return result;
  }

  /// Area-weighted smooth normals for vertices that had no `vn`.
  /// Vertices with file normals keep them.
  static void _computeSmoothNormals(List<double> positions, List<double> normals, List<int> indices) {
    final accumulated = List<double>.filled(normals.length, 0);
    for (int i = 0; i + 2 < indices.length; i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      final ax = positions[a * 3], ay = positions[a * 3 + 1], az = positions[a * 3 + 2];
      final e1x = positions[b * 3] - ax, e1y = positions[b * 3 + 1] - ay, e1z = positions[b * 3 + 2] - az;
      final e2x = positions[c * 3] - ax, e2y = positions[c * 3 + 1] - ay, e2z = positions[c * 3 + 2] - az;
      final nx = e1y * e2z - e1z * e2y;
      final ny = e1z * e2x - e1x * e2z;
      final nz = e1x * e2y - e1y * e2x;
      for (final index in [a, b, c]) {
        accumulated[index * 3] += nx;
        accumulated[index * 3 + 1] += ny;
        accumulated[index * 3 + 2] += nz;
      }
    }
    for (int i = 0; i < normals.length; i += 3) {
      if (normals[i] != 0 || normals[i + 1] != 0 || normals[i + 2] != 0) continue;
      final x = accumulated[i], y = accumulated[i + 1], z = accumulated[i + 2];
      final length = Vector3(x, y, z).length;
      if (length > 0) {
        normals[i] = x / length;
        normals[i + 1] = y / length;
        normals[i + 2] = z / length;
      } else {
        normals[i + 2] = 1; // Isolated/degenerate vertex.
      }
    }
  }
}
