import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/texture/ktx_info.dart';

/// Builds a spec-layout KTX2: 80-byte header, level index at 80,
/// DFD/KVD after the index, level data last (smallest level first
/// in the file, as real encoders write it).
Uint8List _ktx2({
  int vkFormat = 157, // ASTC 4x4 UNORM
  int width = 64,
  int height = 64,
  int supercompression = 0,
  int faceCount = 1,
  int layerCount = 0,
  int pixelDepth = 0,
  List<List<int>> levels = const [
    [1, 2, 3, 4],
    [5, 6],
  ],
}) {
  final headerSize = 80;
  final indexSize = levels.length * 24;
  final dfdOffset = headerSize + indexSize;
  final dfdLength = 44;
  final kvdOffset = dfdOffset + dfdLength;
  final kvdLength = 0;
  var dataOffset = kvdOffset + kvdLength;
  // Level data stored smallest-first; index entries point at them.
  final offsets = List<int>.filled(levels.length, 0);
  for (int i = levels.length - 1; i >= 0; i--) {
    offsets[i] = dataOffset;
    dataOffset += levels[i].length;
  }
  final bytes = Uint8List(dataOffset);
  bytes.setAll(0, [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A]);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0x0C, vkFormat, Endian.little);
  data.setUint32(0x10, 1, Endian.little); // typeSize
  data.setUint32(0x14, width, Endian.little);
  data.setUint32(0x18, height, Endian.little);
  data.setUint32(0x1C, pixelDepth, Endian.little);
  data.setUint32(0x20, layerCount, Endian.little);
  data.setUint32(0x24, faceCount, Endian.little);
  data.setUint32(0x28, levels.length, Endian.little);
  data.setUint32(0x2C, supercompression, Endian.little);
  data.setUint32(0x30, dfdOffset, Endian.little);
  data.setUint32(0x34, dfdLength, Endian.little);
  data.setUint32(0x38, kvdOffset, Endian.little);
  data.setUint32(0x3C, kvdLength, Endian.little);
  // sgd offset/length (u64) stay 0.
  for (int i = 0; i < levels.length; i++) {
    data.setUint64(80 + i * 24, offsets[i], Endian.little);
    data.setUint64(80 + i * 24 + 8, levels[i].length, Endian.little);
    data.setUint64(80 + i * 24 + 16, levels[i].length, Endian.little);
    bytes.setAll(offsets[i], levels[i]);
  }
  return bytes;
}

void main() {
  group('KTX2', () {
    test('parses spec layout: header, level index at 80, all levels', () {
      final info = KtxInfo.parseBytes(_ktx2());
      expect(info.isKtx2, isTrue);
      expect(info.width, 64);
      expect(info.height, 64);
      expect(info.mipCount, 2);
      expect(info.glFormat, M3GL.COMPRESSED_RGBA_ASTC_4x4_KHR);
      expect(info.levelData[0], [1, 2, 3, 4]);
      expect(info.levelData[1], [5, 6]);
      expect(info.texData, [1, 2, 3, 4]);
    });

    test('sRGB ASTC vkFormat maps to sRGB GL format', () {
      final info = KtxInfo.parseBytes(_ktx2(vkFormat: 171)); // ASTC 4x4 SRGB
      expect(info.glFormat, M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR);
    });

    test('supercompressed KTX2 fails descriptively', () {
      expect(() => KtxInfo.parseBytes(_ktx2(supercompression: 2)), throwsFormatException);
      expect(() => KtxInfo.parseBytes(_ktx2(supercompression: 1)), throwsFormatException);
    });

    test('Basis vkFormat=0 fails descriptively', () {
      expect(() => KtxInfo.parseBytes(_ktx2(vkFormat: 0)), throwsFormatException);
    });

    test('unknown vkFormat fails instead of defaulting to ASTC 4x4', () {
      expect(() => KtxInfo.parseBytes(_ktx2(vkFormat: 999)), throwsFormatException);
    });

    test('cubemap: faceCount 6, faces split in order', () {
      final level0 = [
        for (int f = 0; f < 6; f++) ...[f, f],
      ];
      final info = KtxInfo.parseBytes(_ktx2(faceCount: 6, levels: [level0]));
      expect(info.isCubemap, isTrue);
      expect(info.faceCount, 6);
      expect(info.faceSlice(0, 0), [0, 0]);
      expect(info.faceSlice(0, 5), [5, 5]);
    });

    test('array and 3D KTX2 fail descriptively', () {
      expect(() => KtxInfo.parseBytes(_ktx2(layerCount: 4)), throwsFormatException);
      expect(() => KtxInfo.parseBytes(_ktx2(pixelDepth: 8)), throwsFormatException);
    });

    test('truncated level data fails descriptively', () {
      final bytes = _ktx2();
      expect(() => KtxInfo.parseBytes(Uint8List.sublistView(bytes, 0, bytes.length - 3)), throwsFormatException);
    });
  });

  group('KTX1', () {
    test('parses all mip levels with 4-byte padding', () {
      // 64-byte header + level0 (size 5, padded to 8) + level1 (size 2)
      final bytes = Uint8List(64 + 4 + 8 + 4 + 4);
      bytes.setAll(0, [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A]);
      final data = ByteData.sublistView(bytes);
      data.setUint32(0x0C, 0x04030201, Endian.little); // endianness
      data.setUint32(0x1C, M3GL.COMPRESSED_RGBA_ASTC_4x4_KHR, Endian.little);
      data.setUint32(0x24, 32, Endian.little); // width
      data.setUint32(0x28, 32, Endian.little); // height
      data.setUint32(0x34, 1, Endian.little); // faces
      data.setUint32(0x38, 2, Endian.little); // mip levels
      data.setUint32(64, 5, Endian.little);
      bytes.setAll(68, [1, 2, 3, 4, 5]);
      data.setUint32(76, 2, Endian.little);
      bytes.setAll(80, [6, 7]);

      final info = KtxInfo.parseBytes(bytes);
      expect(info.mipCount, 2);
      expect(info.levelData[0], [1, 2, 3, 4, 5]);
      expect(info.levelData[1], [6, 7]);
    });
  });
}
