import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/gltf/gltf_accessor.dart';

Map<String, dynamic> _gltf(List<Map<String, dynamic>> bufferViews, List<Map<String, dynamic>> accessors) {
  return {'bufferViews': bufferViews, 'accessors': accessors};
}

void main() {
  group('GltfAccessor', () {
    test('tightly-packed float returns correct values', () {
      final floats = Float32List.fromList([1, 2, 3, 4, 5, 6]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 24},
        ],
        [
          {'bufferView': 0, 'componentType': 5126, 'count': 2, 'type': 'VEC3'},
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [floats.buffer.asUint8List()], 0), [1, 2, 3, 4, 5, 6]);
    });

    test('interleaved byteStride is deinterleaved', () {
      // Two vertices: position VEC3 + normal VEC3 interleaved, stride 24.
      final floats = Float32List.fromList([
        1, 2, 3, 0, 0, 1, // vertex 0 pos, normal
        4, 5, 6, 0, 1, 0, // vertex 1 pos, normal
      ]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 48, 'byteStride': 24},
        ],
        [
          {'bufferView': 0, 'byteOffset': 0, 'componentType': 5126, 'count': 2, 'type': 'VEC3'},
          {'bufferView': 0, 'byteOffset': 12, 'componentType': 5126, 'count': 2, 'type': 'VEC3'},
        ],
      );
      final buffers = [floats.buffer.asUint8List()];
      expect(GltfAccessor.getFloatList(gltf, buffers, 0), [1, 2, 3, 4, 5, 6]);
      expect(GltfAccessor.getFloatList(gltf, buffers, 1), [0, 0, 1, 0, 1, 0]);
    });

    test('normalized unsigned byte converts to [0, 1]', () {
      final bytes = Uint8List.fromList([0, 127, 255, 64]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 4},
        ],
        [
          {'bufferView': 0, 'componentType': 5121, 'count': 1, 'type': 'VEC4', 'normalized': true},
        ],
      );
      final out = GltfAccessor.getFloatList(gltf, [bytes], 0);
      expect(out[0], 0);
      expect(out[1], closeTo(127 / 255, 1e-6));
      expect(out[2], 1);
      expect(out[3], closeTo(64 / 255, 1e-6));
    });

    test('normalized signed short clamps -32768 to -1', () {
      final data = ByteData(4)
        ..setInt16(0, -32768, Endian.little)
        ..setInt16(2, 32767, Endian.little);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 4},
        ],
        [
          {'bufferView': 0, 'componentType': 5122, 'count': 2, 'type': 'SCALAR', 'normalized': true},
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [data.buffer.asUint8List()], 0), [-1, 1]);
    });

    test('non-normalized integer accessor converts to float', () {
      final data = ByteData(4)
        ..setUint16(0, 1000, Endian.little)
        ..setUint16(2, 2000, Endian.little);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 4},
        ],
        [
          {'bufferView': 0, 'componentType': 5123, 'count': 2, 'type': 'SCALAR'},
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [data.buffer.asUint8List()], 0), [1000, 2000]);
    });

    test('accessor without bufferView is all zeros', () {
      final gltf = _gltf([], [
        {'componentType': 5126, 'count': 3, 'type': 'VEC3'},
      ]);
      expect(GltfAccessor.getFloatList(gltf, [null], 0), List.filled(9, 0.0));
    });

    test('sparse overrides apply over base values', () {
      // Base: 4 scalars [1,1,1,1]; sparse: index 2 -> 9.
      final base = Float32List.fromList([1, 1, 1, 1]);
      final sparseIdx = Uint8List.fromList([2]);
      final sparseVal = Float32List.fromList([9]);
      final buffer = Uint8List.fromList([
        ...base.buffer.asUint8List(),
        ...sparseIdx,
        0, 0, 0, // padding to 4-byte alignment
        ...sparseVal.buffer.asUint8List(),
      ]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 16},
          {'buffer': 0, 'byteOffset': 16, 'byteLength': 1},
          {'buffer': 0, 'byteOffset': 20, 'byteLength': 4},
        ],
        [
          {
            'bufferView': 0,
            'componentType': 5126,
            'count': 4,
            'type': 'SCALAR',
            'sparse': {
              'count': 1,
              'indices': {'bufferView': 1, 'componentType': 5121},
              'values': {'bufferView': 2},
            },
          },
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [buffer], 0), [1, 1, 9, 1]);
    });

    test('sparse without bufferView starts from zeros', () {
      final sparseIdx = Uint16List.fromList([1]);
      final sparseVal = Float32List.fromList([7, 8, 9]);
      final buffer = Uint8List.fromList([
        ...sparseIdx.buffer.asUint8List(),
        0, 0,
        ...sparseVal.buffer.asUint8List(),
      ]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 2},
          {'buffer': 0, 'byteOffset': 4, 'byteLength': 12},
        ],
        [
          {
            'componentType': 5126,
            'count': 2,
            'type': 'VEC3',
            'sparse': {
              'count': 1,
              'indices': {'bufferView': 0, 'componentType': 5123},
              'values': {'bufferView': 1},
            },
          },
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [buffer], 0), [0, 0, 0, 7, 8, 9]);
    });

    test('bufferView can reference buffers[1]', () {
      final wrong = Float32List.fromList([99, 99, 99]);
      final right = Float32List.fromList([1, 2, 3]);
      final gltf = _gltf(
        [
          {'buffer': 1, 'byteOffset': 0, 'byteLength': 12},
        ],
        [
          {'bufferView': 0, 'componentType': 5126, 'count': 1, 'type': 'VEC3'},
        ],
      );
      expect(
        GltfAccessor.getFloatList(gltf, [wrong.buffer.asUint8List(), right.buffer.asUint8List()], 0),
        [1, 2, 3],
      );
    });

    test('missing buffer throws FormatException, not RangeError', () {
      final gltf = _gltf(
        [
          {'buffer': 1, 'byteOffset': 0, 'byteLength': 12},
        ],
        [
          {'bufferView': 0, 'componentType': 5126, 'count': 1, 'type': 'VEC3'},
        ],
      );
      expect(() => GltfAccessor.getFloatList(gltf, [Uint8List(12)], 0), throwsFormatException);
      expect(() => GltfAccessor.getFloatList(gltf, [Uint8List(12), null], 0), throwsFormatException);
    });

    test('accessor overrunning its bufferView throws FormatException', () {
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 12},
        ],
        [
          {'bufferView': 0, 'componentType': 5126, 'count': 10, 'type': 'VEC3'},
        ],
      );
      expect(() => GltfAccessor.getFloatList(gltf, [Uint8List(120)], 0), throwsFormatException);
    });

    test('uint16 from unsigned byte and interleaved ushort', () {
      final bytes = Uint8List.fromList([0, 1, 2, 255]);
      var gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 4},
        ],
        [
          {'bufferView': 0, 'componentType': 5121, 'count': 4, 'type': 'SCALAR'},
        ],
      );
      expect(GltfAccessor.getUint16List(gltf, [bytes], 0), [0, 1, 2, 255]);

      // Interleaved JOINTS_0-style: ushort VEC4 with 4 padding bytes.
      final data = ByteData(24);
      for (int i = 0; i < 4; i++) {
        data.setUint16(i * 2, i, Endian.little);
        data.setUint16(12 + i * 2, 10 + i, Endian.little);
      }
      gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 24, 'byteStride': 12},
        ],
        [
          {'bufferView': 0, 'componentType': 5123, 'count': 2, 'type': 'VEC4'},
        ],
      );
      expect(GltfAccessor.getUint16List(gltf, [data.buffer.asUint8List()], 0), [0, 1, 2, 3, 10, 11, 12, 13]);
    });

    test('uint32 from ushort; uint16 rejects uint values that overflow', () {
      final data = ByteData(8)
        ..setUint32(0, 70000, Endian.little)
        ..setUint32(4, 3, Endian.little);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 8},
        ],
        [
          {'bufferView': 0, 'componentType': 5125, 'count': 2, 'type': 'SCALAR'},
        ],
      );
      expect(GltfAccessor.getUint32List(gltf, [data.buffer.asUint8List()], 0), [70000, 3]);
      expect(() => GltfAccessor.getUint16List(gltf, [data.buffer.asUint8List()], 0), throwsFormatException);
    });

    test('view into a larger buffer respects offsetInBytes', () {
      // BIN-chunk-style view: accessor data starts at a non-zero
      // offset in the backing buffer (PR #13 regression class).
      final backing = Uint8List.fromList([...List.filled(20, 0xFF), 0, 0, 1, 0, 2, 0]);
      final view = Uint8List.sublistView(backing, 20);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 6},
        ],
        [
          {'bufferView': 0, 'componentType': 5123, 'count': 3, 'type': 'SCALAR'},
        ],
      );
      expect(GltfAccessor.getUint16List(gltf, [view], 0), [0, 1, 2]);
    });
    test('MAT3 SHORT column padding (6 -> 8 bytes/col)', () {
      // 1 MAT3 of UNSIGNED_SHORT: columns [1,2,3] pad [4,5,6] pad [7,8,9] pad
      final data = ByteData(24);
      final vals = [1, 2, 3, 4, 5, 6, 7, 8, 9];
      for (var col = 0; col < 3; col++) {
        for (var row = 0; row < 3; row++) {
          data.setUint16(col * 8 + row * 2, vals[col * 3 + row], Endian.little);
        }
      }
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 24},
        ],
        [
          {'bufferView': 0, 'componentType': 5123, 'count': 1, 'type': 'MAT3'},
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [data.buffer.asUint8List()], 0),
          [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    });

    test('MAT2 UNSIGNED_BYTE column padding (2 -> 4 bytes/col)', () {
      final bytes = Uint8List.fromList([1, 2, 0, 0, 3, 4, 0, 0]);
      final gltf = _gltf(
        [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 8},
        ],
        [
          {'bufferView': 0, 'componentType': 5121, 'count': 1, 'type': 'MAT2'},
        ],
      );
      expect(GltfAccessor.getFloatList(gltf, [bytes], 0), [1, 2, 3, 4]);
    });
  });
}
