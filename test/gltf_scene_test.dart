import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/gltf/gltf_document.dart';

Map<String, dynamic> _doc({bool withScenes = true}) => {
      'nodes': [
        {'name': 'charA', 'mesh': 0, 'skin': 0},
        {'name': 'charB', 'mesh': 0, 'skin': 1},
        {'name': 'orphan'},
      ],
      'meshes': [
        {'primitives': []},
      ],
      'skins': [
        {'joints': [0]},
        {'joints': [1]},
      ],
      if (withScenes) ...{
        'scenes': [
          {
            'nodes': [0]
          },
          {
            'nodes': [1]
          },
        ],
        'scene': 1,
      },
    };

void main() {
  group('GltfDocument scenes', () {
    test('parses scenes and default scene', () {
      final doc = GltfDocument.parse(_doc(), 't.gltf', []);
      expect(doc.scenes, [
        [0],
        [1],
      ]);
      expect(doc.defaultScene, 1);
      expect(doc.sceneRoots(), [1]); // default scene, not all roots
      expect(doc.sceneRoots(0), [0]);
    });

    test('out-of-range scene throws ArgumentError', () {
      final doc = GltfDocument.parse(_doc(), 't.gltf', []);
      expect(() => doc.sceneRoots(2), throwsArgumentError);
      expect(() => doc.sceneRoots(-1), throwsArgumentError);
    });

    test('no scenes declared falls back to inferred roots', () {
      final doc = GltfDocument.parse(_doc(withScenes: false), 't.gltf', []);
      expect(doc.scenes, isEmpty);
      expect(doc.sceneRoots(), doc.rootNodes);
      expect(doc.rootNodes, containsAll([0, 1, 2]));
    });

    test('scenes without default use first scene', () {
      final json = _doc()..remove('scene');
      final doc = GltfDocument.parse(json, 't.gltf', []);
      expect(doc.sceneRoots(), [0]);
    });
  });
}
