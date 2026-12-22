import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/mesh/obj_loader.dart';

const _quad = '''
v 0 0 0
v 1 0 0
v 1 1 0
v 0 1 0
vt 0 0
vt 1 0
vt 1 1
vt 0 1
vn 0 0 1
f 1/1/1 2/2/1 3/3/1 4/4/1
''';

void main() {
  group('M3ObjLoader.parseData', () {
    test('quad triangulates to 2 triangles, no degenerate first triangle', () {
      final data = M3ObjLoader.parseData(_quad, 'quad.obj');
      expect(data.vertexCount, 4);
      expect(data.indices.length, 6);
      for (int i = 0; i < data.indices.length; i += 3) {
        final tri = data.indices.sublist(i, i + 3).toSet();
        expect(tri.length, 3, reason: 'triangle $i must not repeat a vertex');
      }
    });

    test('negative relative indices resolve like positive ones', () {
      final data = M3ObjLoader.parseData('''
v 0 0 0
v 1 0 0
v 0 1 0
f -3 -2 -1
''', 'neg.obj');
      expect(data.indices, [0, 1, 2]);
      expect(data.vertices, [0, 0, 0, 1, 0, 0, 0, 1, 0]);
    });

    test('missing normals get computed smooth normals, not +Z default', () {
      // Triangle in the XZ plane: normal should be -Y or +Y, never +Z.
      final data = M3ObjLoader.parseData('''
v 0 0 0
v 1 0 0
v 0 0 1
f 1 2 3
''', 'flat.obj');
      for (int i = 0; i < 3; i++) {
        expect(data.normals[i * 3], closeTo(0, 1e-9));
        expect(data.normals[i * 3 + 1].abs(), closeTo(1, 1e-9));
        expect(data.normals[i * 3 + 2], closeTo(0, 1e-9));
      }
    });

    test('concave polygon triangulates inside the polygon', () {
      // Arrow/chevron shape: fan from vertex 0 would cover the notch.
      final data = M3ObjLoader.parseData('''
v 0 0 0
v 2 0 0
v 2 2 0
v 1 1 0
v 0 2 0
f 1 2 3 4 5
''', 'concave.obj');
      expect(data.indices.length, 9); // 3 triangles
      // Total triangle area must equal polygon area (3.0), not the
      // fan's larger coverage.
      double area = 0;
      for (int i = 0; i < data.indices.length; i += 3) {
        final a = data.indices[i], b = data.indices[i + 1], c = data.indices[i + 2];
        final ax = data.vertices[a * 3], ay = data.vertices[a * 3 + 1];
        final bx = data.vertices[b * 3], by = data.vertices[b * 3 + 1];
        final cx = data.vertices[c * 3], cy = data.vertices[c * 3 + 1];
        area += ((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)).abs() / 2;
      }
      expect(area, closeTo(3.0, 1e-9));
    });

    test('dedup by resolved indices, not by raw string', () {
      final data = M3ObjLoader.parseData('''
v 0 0 0
v 1 0 0
v 0 1 0
v 1 1 0
f 1 2 3
f -4 -2 -1
''', 'dedup.obj');
      // Second face reuses vertices 1 and 3 via negative indices.
      expect(data.vertexCount, 4);
      expect(data.indices, [0, 1, 2, 0, 2, 3]);
    });

    test('out-of-range index throws FormatException with line number', () {
      expect(
        () => M3ObjLoader.parseData('v 0 0 0\nf 1 2 3\n', 'bad.obj'),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('line 2'))),
      );
    });

    test('groups/materials lines are ignored, faces still parse', () {
      final data = M3ObjLoader.parseData('''
mtllib thing.mtl
o Cube
v 0 0 0
v 1 0 0
v 0 1 0
usemtl Material
s off
f 1 2 3
''', 'grouped.obj');
      expect(data.indices, [0, 1, 2]);
    });
  });

  group('mtllib/usemtl groups', () {
    test('faces split by usemtl, mtllib recorded', () {
      final data = M3ObjLoader.parseData('''
mtllib mats.mtl
v 0 0 0
v 1 0 0
v 0 1 0
v 2 0 0
v 3 0 0
v 2 1 0
usemtl red
f 1 2 3
usemtl blue
f 4 5 6
''', 'two.obj');
      expect(data.materialLibraries, ['mats.mtl']);
      expect(data.groups.length, 2);
      expect(data.groups[0].materialName, 'red');
      expect(data.groups[1].materialName, 'blue');
      expect(data.groups[0].indices.length, 3);
      expect(data.indices.length, 6);
    });

    test('MTL parses Kd/Ks/Ns/d/map_Kd and Tr', () {
      final mtl = M3ObjLoader.parseMtlData('''
newmtl red
Kd 1 0 0
Ks 0.5 0.5 0.5
Ns 64
d 0.5
map_Kd textures/red.png
newmtl ghost
Tr 0.25
''', 'mats.mtl');
      expect(mtl['red']!.diffuse, [1, 0, 0]);
      expect(mtl['red']!.shininess, 64);
      expect(mtl['red']!.opacity, 0.5);
      expect(mtl['red']!.diffuseMap, 'textures/red.png');
      expect(mtl['ghost']!.opacity, 0.75);
    });
  });
}
