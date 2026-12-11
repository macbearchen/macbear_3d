import 'dart:convert';

// Macbear3D engine
import '../m3_internal.dart';

/// Loader for glTF and GLB 3D model files from assets or binary data.
///
/// This loader supports parsing the main glTF JSON structure, handling
/// embedded or external binary data (GLB), and loading associated textures.
class M3GltfLoader {
  /// glTF extensions this loader actually implements.
  ///
  /// A model listing anything else in `extensionsRequired` cannot be
  /// rendered correctly (e.g. Draco/meshopt-compressed geometry would
  /// decode as garbage), so loading fails fast instead. Keep this in
  /// sync when adding extension support.
  static const Set<String> supportedExtensions = {
    'KHR_materials_emissive_strength',
  };

  /// Throws a [FormatException] if [json] requires an extension that
  /// is not in [supportedExtensions].
  static void checkExtensionsRequired(Map<String, dynamic> json, String name) {
    final required = json['extensionsRequired'];
    if (required == null) return;
    if (required is! List || required.any((e) => e is! String)) {
      throw FormatException('Invalid extensionsRequired in glTF model "$name": expected a list of extension names.');
    }
    final unsupported = required.cast<String>().where((e) => !supportedExtensions.contains(e)).toList();
    if (unsupported.isNotEmpty) {
      throw FormatException(
        'Unsupported glTF extension(s) required by "$name": ${unsupported.join(', ')}. '
        'Macbear 3D supports: ${supportedExtensions.join(', ')}. '
        'Re-export the model without these extensions '
        '(e.g. disable Draco/meshopt compression in Blender).',
      );
    }
  }

  /// Loads a glTF or GLB file from the assets folder or URL.
  static Future<GltfDocument> load(String path, {M3DownloadProgressCallback? onProgress}) async {
    final bytes = await M3ResourceManager.loadBuffer(path, onProgress: onProgress);
    return loadFromBytes(bytes.asUint8List(), path);
  }

  /// Entry point for parsing glTF/GLB data from raw bytes.
  ///
  /// Automatically detects if the data is in binary GLB format via its [magic] header.
  static Future<GltfDocument> loadFromBytes(Uint8List bytes, String name) async {
    if (_isGlb(bytes)) {
      return _parseGlb(bytes, name);
    } else {
      // Treat as standard JSON-based glTF
      final jsonStr = utf8.decode(bytes);
      return _parseGltf(jsonStr, name, null);
    }
  }

  /// Checks for the GLB binary magic header ("glTF" in ASCII).
  static bool _isGlb(Uint8List bytes) {
    if (bytes.length < 12) return false;
    final magic = bytes.buffer.asByteData().getUint32(0, Endian.little);
    return magic == 0x46546C67; // "glTF"
  }

  /// Parses the GLB binary format.
  ///
  /// GLB consists of a header followed by chunks.
  /// Chunk 0 is always JSON, Chunk 1 is typically binary data (BIN).
  static Future<GltfDocument> _parseGlb(Uint8List bytes, String name) async {
    final byteData = bytes.buffer.asByteData(bytes.offsetInBytes, bytes.lengthInBytes);

    // GLB Header (12 bytes)
    // byte 0-3: magic (0x46546C67)
    // byte 4-7: version
    // byte 8-11: total length

    // --- Chunk 0: JSON ---
    final jsonChunkLength = byteData.getUint32(12, Endian.little);
    // byte 16-19: chunkType (0x4E4F534A -> JSON)
    final jsonBytes = bytes.sublist(20, 20 + jsonChunkLength);
    final jsonStr = utf8.decode(jsonBytes);

    // --- Chunk 1: BIN (optional) ---
    Uint8List? binData;
    final binChunkOffset = 20 + jsonChunkLength;
    if (binChunkOffset + 8 <= bytes.length) {
      final binChunkLength = byteData.getUint32(binChunkOffset, Endian.little);
      // byte +4: chunkType (0x004E4942 -> BIN)
      binData = bytes.sublist(binChunkOffset + 8, binChunkOffset + 8 + binChunkLength);
    }

    return _parseGltf(jsonStr, name, binData);
  }

  /// Parses the main glTF JSON structure and initializes resource loading.
  static Future<GltfDocument> _parseGltf(String jsonStr, String name, Uint8List? embeddedBin) async {
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;

    // Fail fast on required extensions we don't implement, before
    // downloading buffers/textures or building garbage geometry.
    checkExtensionsRequired(json, name);

    // For plain .gltf files the caller passes embeddedBin = null.
    // Resolve the binary buffer from the glTF buffers array when possible.
    if (embeddedBin == null) {
      final buffers = json['buffers'] as List<dynamic>?;
      if (buffers != null && buffers.isNotEmpty) {
        final firstBuffer = buffers[0] as Map<String, dynamic>;
        final uri = firstBuffer['uri'] as String?;
        if (uri != null) {
          if (uri.startsWith('data:')) {
            // Inline base64-encoded buffer (data URI)
            final commaIdx = uri.indexOf(',');
            if (commaIdx != -1) {
              embeddedBin = base64Decode(uri.substring(commaIdx + 1));
            }
          } else {
            // External .bin file – load it relative to the .gltf file
            final dir = name.contains('/') ? name.substring(0, name.lastIndexOf('/') + 1) : '';
            final binPath = '$dir$uri';
            try {
              final binBuffer = await M3ResourceManager.loadBuffer(binPath);
              embeddedBin = binBuffer.asUint8List();
            } catch (e) {
              M3Log.w('M3GltfLoader', 'Failed to load external bin "$binPath": $e');
            }
          }
        }
      }
    }

    final doc = GltfDocument.parse(json, name, embeddedBin);

    // Load and initialize textures defined in the document
    final dir = name.contains('/') ? name.substring(0, name.lastIndexOf('/') + 1) : '';

    // Collect all texture indices that should be decoded/sampled in sRGB
    // ex: baseColor, emissive
    final srgbTexIndices = <int>{};
    for (final mat in doc.materials) {
      if (mat.baseColorTextureIndex != null) {
        srgbTexIndices.add(mat.baseColorTextureIndex!);
      }
      if (mat.emissiveTextureIndex != null) {
        srgbTexIndices.add(mat.emissiveTextureIndex!);
      }
    }

    for (int texIndex = 0; texIndex < doc.textures.length; texIndex++) {
      final texDef = doc.textures[texIndex];
      final isSrgb = srgbTexIndices.contains(texIndex);
      dynamic tex; // M3Texture?
      try {
        if (texDef.source != null && texDef.source! < doc.images.length) {
          final imgDef = doc.images[texDef.source!];

          if (imgDef.bufferView != null) {
            // Internal Reference: Load texture from a GLB bufferView
            final bytes = doc.getBufferViewData(imgDef.bufferView!);
            final texName = imgDef.name ?? '${name}_tex_${texDef.source}';
            tex = await M3Texture.fromBytes(bytes, texName, isSrgb: isSrgb);
          } else if (imgDef.uri != null) {
            // External Reference: Load texture from a URI
            var uri = imgDef.uri!;
            if (!uri.startsWith('data:')) {
              // Path is relative to the glTF file
              final path = '$dir$uri';
              tex = await M3Texture.fromPath(path, isSrgb: isSrgb);
            } else {
              // Data URI format: data:[<media_type>][;base64],<data>
              // Example: data:image/png;base64,iVBORw0KGgoAAAANSUhEUg...
              final dataUri = imgDef.uri!;
              List<String> base64s = ['data:image/png;base64,', 'data:image/jpeg;base64,'];
              for (final base64Prefix in base64s) {
                if (dataUri.startsWith(base64Prefix)) {
                  final base64Data = dataUri.substring(base64Prefix.length);
                  final bytes = base64Decode(base64Data);
                  final texName = imgDef.name ?? '${name}_tex_${texDef.source}';
                  tex = await M3Texture.fromBytes(bytes, texName, isSrgb: isSrgb);
                  break;
                }
              }
            }
          }
        }
      } catch (e, st) {
        // Silent fail for textures to allow model loading even if some textures fail
        M3Log.e('M3GltfLoader', 'Failed to load texture[$texIndex]: $e\n$st');
      }
      doc.runtimeTextures.add(tex);
    }

    return doc;
  }
}
