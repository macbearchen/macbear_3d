import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';

void main() {
  group('extensionsRequired gate', () {
    test('no extensionsRequired loads fine', () {
      expect(() => M3GltfLoader.checkExtensionsRequired({}, 'plain.gltf'), returnsNormally);
    });

    test('supported extension loads fine', () {
      expect(
        () => M3GltfLoader.checkExtensionsRequired({
          'extensionsRequired': ['KHR_materials_emissive_strength'],
        }, 'emissive.gltf'),
        returnsNormally,
      );
    });

    test('Draco throws a descriptive FormatException', () {
      expect(
        () => M3GltfLoader.checkExtensionsRequired({
          'extensionsRequired': ['KHR_draco_mesh_compression'],
        }, 'compressed.glb'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('KHR_draco_mesh_compression'), contains('compressed.glb')),
          ),
        ),
      );
    });

    test('only the unsupported extensions are named', () {
      expect(
        () => M3GltfLoader.checkExtensionsRequired({
          'extensionsRequired': ['KHR_materials_emissive_strength', 'EXT_meshopt_compression'],
        }, 'mixed.glb'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            allOf(contains('EXT_meshopt_compression'), isNot(contains('required by "mixed.glb": KHR'))),
          ),
        ),
      );
    });

    test('malformed extensionsRequired throws', () {
      expect(
        () => M3GltfLoader.checkExtensionsRequired({'extensionsRequired': 'KHR_draco_mesh_compression'}, 'bad.gltf'),
        throwsFormatException,
      );
    });
  });
}
