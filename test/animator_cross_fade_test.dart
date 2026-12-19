import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/gltf/gltf_document.dart';
import 'package:macbear_3d/src/mesh/animator.dart';

/// One node at the bind pose, three constant clips:
/// A animates translation.x = 10, B animates scale = 3 (no translation
/// channel), C animates translation.x = 20.
GltfDocument _buildDoc() {
  final floats = Float32List.fromList([
    0, 1, // accessor 0: times
    10, 0, 0, 10, 0, 0, // accessor 1: A translation
    3, 3, 3, 3, 3, 3, // accessor 2: B scale
    20, 0, 0, 20, 0, 0, // accessor 3: C translation
  ]);
  Map<String, dynamic> accessor(int view, int count, String type) => {
    'bufferView': view,
    'componentType': 5126,
    'count': count,
    'type': type,
  };
  Map<String, dynamic> animation(String name, int output, String path) => {
    'name': name,
    'samplers': [
      {'input': 0, 'output': output},
    ],
    'channels': [
      {
        'sampler': 0,
        'target': {'node': 0, 'path': path},
      },
    ],
  };
  return GltfDocument.parse(
    {
      'nodes': [<String, dynamic>{}],
      'bufferViews': [
        {'buffer': 0, 'byteOffset': 0, 'byteLength': 8},
        {'buffer': 0, 'byteOffset': 8, 'byteLength': 24},
        {'buffer': 0, 'byteOffset': 32, 'byteLength': 24},
        {'buffer': 0, 'byteOffset': 56, 'byteLength': 24},
      ],
      'accessors': [accessor(0, 2, 'SCALAR'), accessor(1, 2, 'VEC3'), accessor(2, 2, 'VEC3'), accessor(3, 2, 'VEC3')],
      'animations': [animation('A', 1, 'translation'), animation('B', 2, 'scale'), animation('C', 3, 'translation')],
    },
    'test',
    [floats.buffer.asUint8List()],
  );
}

M3Animator _animator(GltfDocument doc) => M3Animator(doc.animations, {0: doc.nodes[0]});

void main() {
  group('cross-fade', () {
    test('channels missing from the incoming clip fade to bind pose', () {
      final doc = _buildDoc();
      final animator = _animator(doc);
      animator.play(0);
      animator.update(0);
      expect(doc.nodes[0].translation.x, 10);

      animator.crossFade(1, 1.0);
      animator.update(0.5);
      // Halfway: translation 10 -> bind 0, scale bind 1 -> 3.
      expect(doc.nodes[0].translation.x, closeTo(5, 1e-6));
      expect(doc.nodes[0].scale.x, closeTo(2, 1e-6));

      animator.update(0.5);
      expect(doc.nodes[0].translation.x, closeTo(0, 1e-6));
      expect(doc.nodes[0].scale.x, closeTo(3, 1e-6));
    });

    test('result does not depend on frame rate', () {
      final docA = _buildDoc();
      final a = _animator(docA);
      a.play(0);
      a.update(0);
      a.crossFade(1, 1.0);
      a.update(0.5);

      final docB = _buildDoc();
      final b = _animator(docB);
      b.play(0);
      b.update(0);
      b.crossFade(1, 1.0);
      for (var i = 0; i < 5; i++) {
        b.update(0.1);
      }

      expect(docB.nodes[0].translation.x, closeTo(docA.nodes[0].translation.x, 1e-6));
      expect(docB.nodes[0].scale.x, closeTo(docA.nodes[0].scale.x, 1e-6));
    });

    test('fade to bind pose', () {
      final doc = _buildDoc();
      final animator = _animator(doc);
      animator.play(1);
      animator.update(0);
      expect(doc.nodes[0].scale.x, 3);

      animator.crossFade(-1, 1.0);
      animator.update(0.5);
      expect(doc.nodes[0].scale.x, closeTo(2, 1e-6));

      animator.update(0.5);
      expect(doc.nodes[0].scale.x, closeTo(1, 1e-6));
      expect(animator.isPlaying, isFalse);
    });

    test('interrupted fade blends from the current blended pose', () {
      final doc = _buildDoc();
      final animator = _animator(doc);
      animator.play(0);
      animator.update(0);
      animator.crossFade(1, 1.0);
      animator.update(0.5); // x = 5, scale = 2

      animator.crossFade(2, 1.0);
      animator.update(0.5);
      // From the snapshot (x 5, scale 2) toward C (x 20, bind scale 1).
      expect(doc.nodes[0].translation.x, closeTo(12.5, 1e-6));
      expect(doc.nodes[0].scale.x, closeTo(1.5, 1e-6));
    });
  });
}
