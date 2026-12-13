import 'dart:convert';
import 'dart:typed_data';

/// Parsed GLB container: the JSON chunk text and the optional BIN chunk.
class M3GlbContainer {
  final String json;
  final Uint8List? bin;

  const M3GlbContainer(this.json, this.bin);

  static const int _magic = 0x46546C67; // "glTF"
  static const int _chunkJson = 0x4E4F534A; // "JSON"
  static const int _chunkBin = 0x004E4942; // "BIN\0"

  /// Whether [bytes] starts with the GLB magic header.
  static bool isGlb(Uint8List bytes) {
    if (bytes.length < 12) return false;
    final magic = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    return magic == _magic;
  }

  /// Validates and splits a GLB container.
  ///
  /// Throws a descriptive [FormatException] for a bad version,
  /// truncated header/chunks, a non-JSON first chunk, or duplicate
  /// BIN chunks, instead of leaking raw [RangeError]s. Unknown chunk
  /// types are skipped, per spec.
  static M3GlbContainer parse(Uint8List bytes, String name) {
    FormatException fail(String reason) => FormatException('Invalid GLB model "$name": $reason');

    if (bytes.length < 12) {
      throw fail('file is ${bytes.length} bytes, shorter than the 12-byte GLB header.');
    }
    final byteData = ByteData.sublistView(bytes);
    if (byteData.getUint32(0, Endian.little) != _magic) {
      throw fail('missing "glTF" magic header.');
    }
    final version = byteData.getUint32(4, Endian.little);
    if (version != 2) {
      throw fail('unsupported GLB version $version (expected 2).');
    }
    final totalLength = byteData.getUint32(8, Endian.little);
    if (totalLength > bytes.length) {
      throw fail('header declares $totalLength bytes but the file has ${bytes.length} (truncated?).');
    }
    if (totalLength < 20) {
      throw fail('header declares $totalLength bytes, too short to hold a JSON chunk.');
    }

    String? json;
    Uint8List? bin;
    var offset = 12;
    var chunkIndex = 0;
    while (offset < totalLength) {
      if (offset + 8 > totalLength) {
        throw fail('chunk $chunkIndex header at byte $offset is truncated.');
      }
      final chunkLength = byteData.getUint32(offset, Endian.little);
      final chunkType = byteData.getUint32(offset + 4, Endian.little);
      final dataStart = offset + 8;
      if (dataStart + chunkLength > totalLength) {
        throw fail(
          'chunk $chunkIndex declares $chunkLength bytes at byte $dataStart, '
          'past the container length $totalLength (truncated?).',
        );
      }
      final chunkData = Uint8List.sublistView(bytes, dataStart, dataStart + chunkLength);
      if (chunkIndex == 0) {
        if (chunkType != _chunkJson) {
          throw fail('first chunk must be JSON, got type 0x${chunkType.toRadixString(16)}.');
        }
        try {
          json = utf8.decode(chunkData);
        } on FormatException {
          throw fail('JSON chunk is not valid UTF-8.');
        }
      } else if (chunkType == _chunkBin) {
        if (bin != null) {
          throw fail('duplicate BIN chunk.');
        }
        bin = chunkData;
      }
      // Unknown chunk types are skipped, per spec.
      offset = dataStart + chunkLength;
      chunkIndex++;
    }
    if (json == null) {
      throw fail('no JSON chunk found.');
    }
    return M3GlbContainer(json, bin);
  }
}
