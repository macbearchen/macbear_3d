import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/gltf/glb_container.dart';
import 'package:macbear_3d/src/gltf/gltf_accessor.dart';
import 'package:macbear_3d/src/gltf/gltf_loader.dart';

Uint8List _chunk(int type, List<int> data) {
  final padded = [...data];
  while (padded.length % 4 != 0) {
    padded.add(type == 0x4E4F534A ? 0x20 : 0);
  }
  final out = BytesBuilder();
  final header = ByteData(8)
    ..setUint32(0, padded.length, Endian.little)
    ..setUint32(4, type, Endian.little);
  out.add(header.buffer.asUint8List());
  out.add(padded);
  return out.toBytes();
}

Uint8List _glb(List<Uint8List> chunks, {int version = 2, int? totalLength}) {
  final body = chunks.expand((c) => c).toList();
  final header = ByteData(12)
    ..setUint32(0, 0x46546C67, Endian.little)
    ..setUint32(4, version, Endian.little)
    ..setUint32(8, totalLength ?? 12 + body.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...body]);
}

void main() {
  final jsonChunk = _chunk(0x4E4F534A, utf8.encode('{"asset":{"version":"2.0"}}'));
  final binChunk = _chunk(0x004E4942, [1, 2, 3, 4]);

  group('M3GlbContainer.parse', () {
    test('parses JSON + BIN', () {
      final c = M3GlbContainer.parse(_glb([jsonChunk, binChunk]), 'a.glb');
      expect(jsonDecode(c.json)['asset']['version'], '2.0');
      expect(c.bin, [1, 2, 3, 4]);
    });

    test('BIN is optional and unknown chunks are skipped', () {
      final unknown = _chunk(0x12345678, [9, 9, 9, 9]);
      final c = M3GlbContainer.parse(_glb([jsonChunk, unknown]), 'a.glb');
      expect(c.bin, isNull);
    });

    test('rejects bad version', () {
      expect(() => M3GlbContainer.parse(_glb([jsonChunk], version: 1), 'a.glb'), throwsFormatException);
    });

    test('rejects truncated file (declared length past end)', () {
      final bytes = _glb([jsonChunk, binChunk], totalLength: 9999);
      expect(() => M3GlbContainer.parse(bytes, 'a.glb'), throwsFormatException);
    });

    test('rejects non-JSON first chunk', () {
      expect(() => M3GlbContainer.parse(_glb([binChunk]), 'a.glb'), throwsFormatException);
    });

    test('rejects duplicate BIN chunks', () {
      expect(() => M3GlbContainer.parse(_glb([jsonChunk, binChunk, binChunk]), 'a.glb'), throwsFormatException);
    });

    test('rejects chunk length past container end', () {
      final bad = _chunk(0x004E4942, [1, 2, 3, 4]);
      ByteData.sublistView(bad).setUint32(0, 9999, Endian.little);
      expect(() => M3GlbContainer.parse(_glb([jsonChunk, bad]), 'a.glb'), throwsFormatException);
    });
  });

  group('accessor over GLB BIN view', () {
    test('indices read from BIN chunk, not from container start', () {
      // Regression: BIN is a sublistView with non-zero offsetInBytes;
      // GltfAccessor used .buffer.asUint16List without the view
      // offset, reading JSON bytes as indices (RangeError downstream).
      final bin = ByteData(6)
        ..setUint16(0, 0, Endian.little)
        ..setUint16(2, 1, Endian.little)
        ..setUint16(4, 2, Endian.little);
      final json = jsonEncode({
        'asset': {'version': '2.0'},
        'bufferViews': [
          {'buffer': 0, 'byteOffset': 0, 'byteLength': 6},
        ],
        'accessors': [
          {'bufferView': 0, 'componentType': 5123, 'count': 3, 'type': 'SCALAR'},
        ],
      });
      final c = M3GlbContainer.parse(
        _glb([_chunk(0x4E4F534A, utf8.encode(json)), _chunk(0x004E4942, bin.buffer.asUint8List())]),
        'a.glb',
      );
      expect(c.bin!.offsetInBytes, greaterThan(0));
      expect(GltfAccessor.getUint16List(jsonDecode(c.json), [c.bin!], 0), [0, 1, 2]);
    });
  });

  group('M3GltfLoader.resolveUri', () {
    test('absolute http(s) passes through', () {
      expect(M3GltfLoader.resolveUri('assets/', 'https://example.com/tex.png'), 'https://example.com/tex.png');
    });

    test('relative URI is percent-decoded and joined', () {
      expect(M3GltfLoader.resolveUri('assets/models/', 'my%20texture.png'), 'assets/models/my texture.png');
    });
  });
}
