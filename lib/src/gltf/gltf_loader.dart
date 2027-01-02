import 'dart:convert';

// Macbear3D engine
import '../m3_internal.dart';
import 'glb_container.dart';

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
    'KHR_materials_ior',
    'KHR_materials_sheen',
    'KHR_materials_transmission',
    'KHR_materials_unlit',
    'KHR_materials_volume',
    'KHR_lights_punctual',
    'KHR_texture_transform',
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

  /// Resolves a buffer/image URI against the model file's directory.
  ///
  /// Absolute http(s) URIs pass through untouched; relative URIs are
  /// percent-decoded (glTF URIs are percent-encoded, asset paths are
  /// not) and joined onto [dir].
  static String resolveUri(String dir, String uri) {
    if (uri.startsWith('http://') || uri.startsWith('https://')) return uri;
    String decoded;
    try {
      decoded = Uri.decodeComponent(uri);
    } on ArgumentError {
      decoded = uri;
    }
    return '$dir$decoded';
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
    if (M3GlbContainer.isGlb(bytes)) {
      final container = M3GlbContainer.parse(bytes, name);
      return _parseGltf(container.json, name, container.bin);
    } else {
      // Treat as standard JSON-based glTF
      final jsonStr = utf8.decode(bytes);
      return _parseGltf(jsonStr, name, null);
    }
  }

  /// Parses the main glTF JSON structure and initializes resource loading.
  static Future<GltfDocument> _parseGltf(String jsonStr, String name, Uint8List? embeddedBin) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Invalid glTF model "$name": top-level JSON must be an object.');
    }
    final json = decoded;

    // Fail fast on required extensions we don't implement, before
    // downloading buffers/textures or building garbage geometry.
    checkExtensionsRequired(json, name);

    // Resolve every entry in the glTF buffers array: the GLB BIN
    // chunk fills the buffer without a uri (buffers[0] in a GLB);
    // data: URIs decode inline; other URIs load relative to the
    // model. A buffer that fails to load stays null and accessors
    // referencing it throw a descriptive FormatException.
    final dir = name.contains('/') ? name.substring(0, name.lastIndexOf('/') + 1) : '';
    final bufferDefs = json['buffers'] as List<dynamic>? ?? const [];
    final buffers = List<Uint8List?>.filled(bufferDefs.length, null);
    for (int i = 0; i < bufferDefs.length; i++) {
      final def = bufferDefs[i] as Map<String, dynamic>;
      final uri = def['uri'] as String?;
      if (uri == null) {
        buffers[i] = embeddedBin;
      } else if (uri.startsWith('data:')) {
        final commaIdx = uri.indexOf(',');
        if (commaIdx != -1) {
          buffers[i] = base64Decode(uri.substring(commaIdx + 1));
        }
      } else {
        final binPath = resolveUri(dir, uri);
        try {
          final binBuffer = await M3ResourceManager.loadBuffer(binPath);
          buffers[i] = binBuffer.asUint8List();
        } catch (e) {
          M3Log.w('M3GltfLoader', 'Failed to load buffer $i "$binPath": $e');
        }
      }
    }
    // No buffers array but a BIN chunk present: keep it reachable.
    if (buffers.isEmpty && embeddedBin != null) buffers.add(embeddedBin);

    final doc = GltfDocument.parse(json, name, buffers);

    // Load and initialize textures defined in the document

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
      if (mat.sheenColorTextureIndex != null) {
        srgbTexIndices.add(mat.sheenColorTextureIndex!);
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
              final path = resolveUri(dir, uri);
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
      if (tex is M3Texture && texDef.sampler != null && texDef.sampler! < doc.samplers.length) {
        final sampler = doc.samplers[texDef.sampler!];
        tex.setParameters(wrapS: sampler.wrapS, wrapT: sampler.wrapT);
      }
      doc.runtimeTextures.add(tex);
    }

    return doc;
  }
}
