// ignore_for_file: constant_identifier_names, non_constant_identifier_names, unused_local_variable

// Macbear3D engine
import '../m3_internal.dart';

abstract class M3GL {
  /* Compressed Texture Format */
  static const int COMPRESSED_RGBA_ASTC_4x4_KHR = 0x93B0;
  static const int COMPRESSED_RGBA_ASTC_5x4_KHR = 0x93B1;
  static const int COMPRESSED_RGBA_ASTC_5x5_KHR = 0x93B2;
  static const int COMPRESSED_RGBA_ASTC_6x5_KHR = 0x93B3;
  static const int COMPRESSED_RGBA_ASTC_6x6_KHR = 0x93B4;
  static const int COMPRESSED_RGBA_ASTC_8x5_KHR = 0x93B5;
  static const int COMPRESSED_RGBA_ASTC_8x6_KHR = 0x93B6;
  static const int COMPRESSED_RGBA_ASTC_8x8_KHR = 0x93B7;
  static const int COMPRESSED_RGBA_ASTC_10x5_KHR = 0x93B8;
  static const int COMPRESSED_RGBA_ASTC_10x6_KHR = 0x93B9;
  static const int COMPRESSED_RGBA_ASTC_10x8_KHR = 0x93BA;
  static const int COMPRESSED_RGBA_ASTC_10x10_KHR = 0x93BB;
  static const int COMPRESSED_RGBA_ASTC_12x10_KHR = 0x93BC;
  static const int COMPRESSED_RGBA_ASTC_12x12_KHR = 0x93BD;

  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR = 0x93D0;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_5x4_KHR = 0x93D1;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_5x5_KHR = 0x93D2;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_6x5_KHR = 0x93D3;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_6x6_KHR = 0x93D4;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_8x5_KHR = 0x93D5;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_8x6_KHR = 0x93D6;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_8x8_KHR = 0x93D7;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_10x5_KHR = 0x93D8;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_10x6_KHR = 0x93D9;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_10x8_KHR = 0x93DA;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_10x10_KHR = 0x93DB;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_12x10_KHR = 0x93DC;
  static const int COMPRESSED_SRGB8_ALPHA8_ASTC_12x12_KHR = 0x93DD;
}

class KtxInfo {
  final bool isKtx2;
  final int width;
  final int height;
  final int mipCount;
  final int vkFormat;
  final String formatName;
  final int glFormat;

  /// Level 0 image data (== levelData.first).
  final Uint8List texData;

  /// Image data per mip level, level 0 first. Length == mipCount.
  /// For cubemaps each level holds all 6 faces concatenated in
  /// +X, -X, +Y, -Y, +Z, -Z order; use [faceSlice] to split.
  final List<Uint8List> levelData;

  /// 1 for 2D textures, 6 for cubemaps.
  final int faceCount;

  bool get isCubemap => faceCount == 6;

  /// The [face] (0..5) slice of mip [level] of a cubemap.
  Uint8List faceSlice(int level, int face) {
    final data = levelData[level];
    final faceSize = data.length ~/ faceCount;
    return Uint8List.sublistView(data, face * faceSize, (face + 1) * faceSize);
  }

  KtxInfo({
    required this.isKtx2,
    required this.width,
    required this.height,
    required this.mipCount,
    required this.vkFormat,
    required this.formatName,
    required this.glFormat,
    required this.texData,
    required this.levelData,
    this.faceCount = 1,
  });

  static Future<KtxInfo> parseKtx(String assetPath, {bool isSrgb = false}) async {
    final buffer = await M3ResourceManager.loadBuffer(assetPath);
    return parseBytes(buffer.asUint8List(), name: assetPath, isSrgb: isSrgb);
  }

  /// Parses KTX1/KTX2/ASTC data already in memory.
  static KtxInfo parseBytes(Uint8List u8List, {String name = '<bytes>', bool isSrgb = false}) {
    final ByteData data = ByteData.sublistView(u8List);
    final idAstc = Uint8List.fromList([0x13, 0xAB, 0xA1, 0x5C]);
    final idKtx = Uint8List.fromList([0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A]);
    final idKtx2 = Uint8List.fromList([0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A]);

    if (listEquals(u8List.sublist(0, 4), idAstc)) {
      return _parseAstc(data, isSrgb: isSrgb); // parse ASTC
    } else if (listEquals(u8List.sublist(0, 12), idKtx)) {
      return _parseKtx1(data); // parse KTX
    } else if (listEquals(u8List.sublist(0, 12), idKtx2)) {
      return _parseKtx2(data); // parse KTX2
    } else {
      throw FormatException('Unsupported texture file (not KTX1/KTX2/ASTC): $name');
    }
  }
}

// ─────────────────────────────────────────────────────────────
// ASTC parser
// Magic number: 13 AB A1 5C
// ─────────────────────────────────────────────────────────────
KtxInfo _parseAstc(ByteData data, {bool isSrgb = false}) {
  final block_x = data.getUint8(0x04); // 4, 5, 6, 8, 10, 12
  final block_y = data.getUint8(0x05); // 4, 5, 6, 8, 10, 12
  final block_z = data.getUint8(0x06); // 1
  final dim_x = data.getUint16(0x07, Endian.little);
  final dim_y = data.getUint16(0x0A, Endian.little);
  final dim_z = data.getUint16(0x0D, Endian.little);
  final texData = Uint8List.sublistView(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), 16);
  int glInternalFormat = 0;

  if (block_x == 4 && block_y == 4) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR : M3GL.COMPRESSED_RGBA_ASTC_4x4_KHR;
  } else if (block_x == 6 && block_y == 6) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_6x6_KHR : M3GL.COMPRESSED_RGBA_ASTC_6x6_KHR;
  } else if (block_x == 8 && block_y == 6) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_8x6_KHR : M3GL.COMPRESSED_RGBA_ASTC_8x6_KHR;
  } else if (block_x == 8 && block_y == 8) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_8x8_KHR : M3GL.COMPRESSED_RGBA_ASTC_8x8_KHR;
  } else if (block_x == 10 && block_y == 10) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_10x10_KHR : M3GL.COMPRESSED_RGBA_ASTC_10x10_KHR;
  } else if (block_x == 12 && block_y == 12) {
    glInternalFormat = isSrgb ? M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_12x12_KHR : M3GL.COMPRESSED_RGBA_ASTC_12x12_KHR;
  } else {
    throw Exception('Unsupported ASTC block size: $block_x x $block_y');
  }

  final formatName = _glFormatName(glInternalFormat);

  return KtxInfo(
    isKtx2: false,
    width: dim_x,
    height: dim_y,
    mipCount: 1,
    vkFormat: glInternalFormat,
    formatName: formatName,
    glFormat: glInternalFormat,
    texData: texData,
    levelData: [texData],
  );
}

// ─────────────────────────────────────────────────────────────
// KTX1 parser
// KTX1 Header Structure (64 bytes)
// identifier(0): AB 4B 54 58 20 31 31 BB 0D 0A 1A 0A
// endianess(12): 0x04030201 indicates little-endian
// ─────────────────────────────────────────────────────────────
KtxInfo _parseKtx1(ByteData data) {
  // ─────────────────────────────────────────────
  // 驗證 magic number
  // ─────────────────────────────────────────────
  final magic = List.generate(12, (i) => data.getUint8(i));
  final isKtx = magic.toString() == [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A].toString();
  if (!isKtx) throw Exception('Invalid KTX1 magic number');

  // ─────────────────────────────────────────────
  // Header fields
  // ─────────────────────────────────────────────
  final endianness = data.getUint32(0x0C, Endian.little);
  final littleEndian = endianness == 0x04030201;
  final e = littleEndian ? Endian.little : Endian.big;

  final glType = data.getUint32(0x10, e);
  final glTypeSize = data.getUint32(0x14, e);
  final glFormat = data.getUint32(0x18, e);
  final glInternalFormat = data.getUint32(0x1C, e);
  final glBaseInternalFormat = data.getUint32(0x20, e);
  final pixelWidth = data.getUint32(0x24, e);
  final pixelHeight = data.getUint32(0x28, e);
  final pixelDepth = data.getUint32(0x2C, e);
  final numberOfArrayElements = data.getUint32(0x30, e);
  final numberOfFaces = data.getUint32(0x34, e);
  final numberOfMipmapLevels = data.getUint32(0x38, e);
  final bytesOfKeyValueData = data.getUint32(0x3C, e);

  // Image data blocks, one per mip level, each prefixed by its
  // size and padded to a multiple of 4 bytes.
  final full = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final levelData = <Uint8List>[];
  int offset = 64 + bytesOfKeyValueData;
  final levels = numberOfMipmapLevels == 0 ? 1 : numberOfMipmapLevels;
  for (int level = 0; level < levels; level++) {
    if (offset + 4 > full.length) {
      throw FormatException('KTX1 level $level size field is out of bounds (file ${full.length} bytes).');
    }
    final imageSize = data.getUint32(offset, e);
    offset += 4;
    // Cubemaps store 6 faces per level, each imageSize bytes with
    // padding to a multiple of 4 between faces.
    final faces = numberOfFaces == 6 ? 6 : 1;
    final faceStride = imageSize + ((4 - (imageSize % 4)) % 4);
    final totalSize = faces == 6 ? faceStride * 5 + imageSize : imageSize;
    if (offset + totalSize > full.length) {
      throw FormatException(
        'KTX1 level $level ($totalSize bytes at $offset) overruns the file (${full.length} bytes).',
      );
    }
    if (faces == 6 && faceStride != imageSize) {
      // Strip inter-face padding so faces are tightly concatenated.
      final joined = Uint8List(imageSize * 6);
      for (int f = 0; f < 6; f++) {
        joined.setRange(f * imageSize, (f + 1) * imageSize, full, offset + f * faceStride);
      }
      levelData.add(joined);
    } else {
      levelData.add(Uint8List.sublistView(full, offset, offset + totalSize));
    }
    offset += faces == 6 ? faceStride * 6 : faceStride;
  }

  final formatName = _glFormatName(glInternalFormat);

  return KtxInfo(
    isKtx2: false,
    width: pixelWidth,
    height: pixelHeight,
    mipCount: levels,
    vkFormat: glInternalFormat,
    formatName: formatName,
    glFormat: glInternalFormat,
    texData: levelData.first,
    levelData: levelData,
    faceCount: numberOfFaces == 6 ? 6 : 1,
  );
}

// ─────────────────────────────────────────────────────────────
// KTX2 parser
// KTX2 Header Structure (76 bytes)
// identifier: AB 4B 54 58 20 32 30 BB 0D 0A 1A 0A
// ─────────────────────────────────────────────────────────────
KtxInfo _parseKtx2(ByteData data) {
  // KTX2 header is 80 bytes: identifier(12) + 9x u32 fields,
  // dfd/kvd offset+length as u32 pairs, sgd offset+length as u64.
  // The level index (24 bytes per level) follows at offset 80.
  if (data.lengthInBytes < 80) {
    throw FormatException('KTX2 file too small for its 80-byte header (${data.lengthInBytes} bytes).');
  }
  final e = Endian.little;
  final vkFormat = data.getUint32(0x0C, e);
  final pixelWidth = data.getUint32(0x14, e);
  final pixelHeight = data.getUint32(0x18, e);
  final pixelDepth = data.getUint32(0x1C, e);
  final layerCount = data.getUint32(0x20, e);
  final faceCount = data.getUint32(0x24, e);
  final levelCount = data.getUint32(0x28, e);
  if (faceCount != 1 && faceCount != 6) {
    throw FormatException('KTX2 faceCount $faceCount is invalid (1 or 6).');
  }
  if (layerCount > 0) {
    throw FormatException('KTX2 texture arrays (layerCount $layerCount) are not supported.');
  }
  if (pixelDepth > 0) {
    throw FormatException('KTX2 3D textures (pixelDepth $pixelDepth) are not supported.');
  }
  if (faceCount == 6 && pixelWidth != pixelHeight) {
    throw FormatException('KTX2 cubemap faces must be square (${pixelWidth}x$pixelHeight).');
  }
  final supercompressionScheme = data.getUint32(0x2C, e);
  if (supercompressionScheme != 0) {
    const schemes = {1: 'BasisLZ', 2: 'Zstandard', 3: 'zlib'};
    throw FormatException(
      'KTX2 supercompression ${schemes[supercompressionScheme] ?? supercompressionScheme} '
      'is not supported; re-encode without supercompression.',
    );
  }
  if (vkFormat == 0) {
    throw const FormatException(
      'KTX2 vkFormat is VK_FORMAT_UNDEFINED (Basis Universal); transcoding is not supported.',
    );
  }
  final levels = levelCount == 0 ? 1 : levelCount;
  final full = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final levelData = <Uint8List>[];
  for (int i = 0; i < levels; i++) {
    final indexOffset = 80 + i * 24;
    if (indexOffset + 24 > full.length) {
      throw FormatException('KTX2 level index $i is out of bounds (file ${full.length} bytes).');
    }
    final byteOffset = data.getUint64(indexOffset, e);
    final byteLength = data.getUint64(indexOffset + 8, e);
    if (byteOffset + byteLength > full.length) {
      throw FormatException(
        'KTX2 level $i ($byteLength bytes at $byteOffset) overruns the file (${full.length} bytes).',
      );
    }
    if (faceCount == 6 && byteLength % 6 != 0) {
      throw FormatException('KTX2 cubemap level $i length $byteLength is not divisible by 6 faces.');
    }
    levelData.add(Uint8List.sublistView(full, byteOffset, byteOffset + byteLength));
  }
  return KtxInfo(
    isKtx2: true,
    width: pixelWidth,
    height: pixelHeight,
    mipCount: levels,
    vkFormat: vkFormat,
    formatName: _vkFormatName(vkFormat),
    glFormat: _mapVkToGL(vkFormat),
    texData: levelData.first,
    levelData: levelData,
    faceCount: faceCount,
  );
}

// ─────────────────────────────────────────────────────────────
// Format mapping helpers
// ─────────────────────────────────────────────────────────────
String _vkFormatName(int f) {
  const map = {
    157: 'ASTC_4x4_UNORM_BLOCK',
    162: 'ASTC_8x8_UNORM_BLOCK',
    147: 'ETC2_RGB8_UNORM_BLOCK',
    150: 'ETC2_RGBA8_UNORM_BLOCK',
    135: 'PVRTC1_4BPP_UNORM_BLOCK_IMG',
    70: 'BC1_RGB_UNORM_BLOCK',
    72: 'BC3_UNORM_BLOCK',
    79: 'BC7_UNORM_BLOCK',
    36: 'RGBA8_UNORM',
  };
  return map[f] ?? 'Unknown($f)';
}

String _glFormatName(int f) {
  const map = {
    M3GL.COMPRESSED_RGBA_ASTC_4x4_KHR: 'ASTC_4x4',
    M3GL.COMPRESSED_RGBA_ASTC_6x6_KHR: 'ASTC_6x6',
    M3GL.COMPRESSED_RGBA_ASTC_8x6_KHR: 'ASTC_8x6',
    M3GL.COMPRESSED_RGBA_ASTC_8x8_KHR: 'ASTC_8x8',
    M3GL.COMPRESSED_RGBA_ASTC_10x10_KHR: 'ASTC_10x10',
    M3GL.COMPRESSED_RGBA_ASTC_12x12_KHR: 'ASTC_12x12',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR: 'ASTC_4x4_sRGB',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_6x6_KHR: 'ASTC_6x6_sRGB',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_8x6_KHR: 'ASTC_8x6_sRGB',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_8x8_KHR: 'ASTC_8x8_sRGB',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_10x10_KHR: 'ASTC_10x10_sRGB',
    M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_12x12_KHR: 'ASTC_12x12_sRGB',
    0x9274: 'ETC2_RGB8',
    0x9278: 'ETC2_RGBA8',
    0x8C02: 'PVRTC1_4BPP',
    0x83F0: 'BC1',
    0x83F2: 'BC3',
    0x8E8C: 'BC7',
    0x1908: 'RGBA8',
  };
  return map[f] ?? 'Unknown($f)';
}

int _mapVkToGL(int vkFormat) {
  // VK_FORMAT_ASTC_*_UNORM_BLOCK 157..170 and *_SRGB_BLOCK 171..184
  // map onto the contiguous GL ASTC ranges in the same block order.
  if (vkFormat >= 157 && vkFormat <= 170) {
    return M3GL.COMPRESSED_RGBA_ASTC_4x4_KHR + (vkFormat - 157);
  }
  if (vkFormat >= 171 && vkFormat <= 184) {
    return M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR + (vkFormat - 171);
  }
  const vkToGL = {
    147: 0x9274, // ETC2 RGB8
    148: 0x9275, // ETC2 SRGB8
    149: 0x9276, // ETC2 RGB8 punchthrough alpha
    150: 0x9278, // ETC2 RGBA8
    151: 0x9279, // ETC2 SRGB8 alpha8
    152: 0x9270, // EAC R11
    154: 0x9272, // EAC RG11
    135: 0x8C02, // PVRTC 4bpp
    70: 0x83F0, // BC1 RGB
    71: 0x8C4C, // BC1 SRGB
    72: 0x83F2, // BC3
    73: 0x8C4F, // BC3 SRGB
    79: 0x8E8C, // BC7
    80: 0x8E8D, // BC7 SRGB
    36: 0x1908, // RGBA8
  };
  final gl = vkToGL[vkFormat];
  if (gl == null) {
    throw FormatException('Unsupported KTX2 vkFormat $vkFormat; no GL mapping.');
  }
  return gl;
}
