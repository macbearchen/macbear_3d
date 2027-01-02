import 'dart:math' as math;
import 'package:vector_math/vector_math.dart';

/// glTF Image
class GltfImage {
  final String? uri;
  final int? bufferView;
  final String? mimeType;
  final String? name;

  GltfImage({this.uri, this.bufferView, this.mimeType, this.name});

  static GltfImage parse(Map<String, dynamic> json) {
    return GltfImage(
      uri: json['uri'] as String?,
      bufferView: json['bufferView'] as int?,
      mimeType: json['mimeType'] as String?,
      name: json['name'] as String?,
    );
  }
}

/// glTF Sampler
class GltfSampler {
  final int? magFilter;
  final int? minFilter;
  final int wrapS;
  final int wrapT;
  final String? name;

  GltfSampler({this.magFilter, this.minFilter, this.wrapS = 10497, this.wrapT = 10497, this.name});

  static GltfSampler parse(Map<String, dynamic> json) {
    return GltfSampler(
      magFilter: json['magFilter'] as int?,
      minFilter: json['minFilter'] as int?,
      wrapS: json['wrapS'] as int? ?? 10497,
      wrapT: json['wrapT'] as int? ?? 10497,
      name: json['name'] as String?,
    );
  }
}

/// glTF Texture
class GltfTexture {
  final int? sampler;
  final int? source; // index of images
  final String? name;

  GltfTexture({this.sampler, this.source, this.name});

  static GltfTexture parse(Map<String, dynamic> json) {
    return GltfTexture(sampler: json['sampler'] as int?, source: json['source'] as int?, name: json['name'] as String?);
  }
}

/// KHR_texture_transform extension data for a glTF textureInfo.
class GltfTextureTransform {
  final Vector2 offset;
  final double rotation;
  final Vector2 scale;
  final int? texCoord;

  GltfTextureTransform({Vector2? offset, this.rotation = 0.0, Vector2? scale, this.texCoord})
    : offset = offset ?? Vector2.zero(),
      scale = scale ?? Vector2(1.0, 1.0);

  static GltfTextureTransform? parseFromTextureInfo(Map<String, dynamic> texInfo) {
    final extensions = texInfo['extensions'] as Map<String, dynamic>?;
    if (extensions == null || !extensions.containsKey('KHR_texture_transform')) {
      return null;
    }
    final ext = extensions['KHR_texture_transform'] as Map<String, dynamic>;

    Vector2 offset = Vector2.zero();
    if (ext.containsKey('offset')) {
      final list = ext['offset'] as List<dynamic>;
      if (list.length >= 2) {
        offset = Vector2((list[0] as num).toDouble(), (list[1] as num).toDouble());
      }
    }

    final rotation = (ext['rotation'] as num?)?.toDouble() ?? 0.0;

    Vector2 scale = Vector2(1.0, 1.0);
    if (ext.containsKey('scale')) {
      final list = ext['scale'] as List<dynamic>;
      if (list.length >= 2) {
        scale = Vector2((list[0] as num).toDouble(), (list[1] as num).toDouble());
      }
    }

    final texCoord = ext['texCoord'] as int?;
    return GltfTextureTransform(offset: offset, rotation: rotation, scale: scale, texCoord: texCoord);
  }

  /// Computes the 3x3 affine UV transform matrix: T * R * S (column-major).
  ///
  /// Uses UV-space (Y-down) counter-clockwise rotation:
  /// col0 = (sx * cos, -sx * sin, 0), col1 = (sy * sin, sy * cos, 0), col2 = (tx, ty, 1).
  Matrix3 toMatrix3() {
    final c = math.cos(rotation);
    final s = math.sin(rotation);
    return Matrix3(scale.x * c, -scale.x * s, 0.0, scale.y * s, scale.y * c, 0.0, offset.x, offset.y, 1.0);
  }
}

/// glTF Material
class GltfMaterial {
  final String name;
  final Vector4 baseColorFactor;
  final int? baseColorTextureIndex; // index of textures
  final int baseColorTexCoord;
  final GltfTextureTransform? baseColorTextureTransform;
  final int? normalTextureIndex; // index of normal map texture
  final int normalTexCoord;
  final GltfTextureTransform? normalTextureTransform;
  final double normalTextureScale;
  final int? metallicRoughnessTextureIndex; // index of metallic/roughness texture (G=roughness, B=metallic)
  final int metallicRoughnessTexCoord;
  final GltfTextureTransform? metallicRoughnessTextureTransform;
  final int? occlusionTextureIndex; // index of occlusion texture (R=AO)
  final int occlusionTexCoord;
  final GltfTextureTransform? occlusionTextureTransform;
  final double occlusionStrength;
  final Vector3 emissiveFactor;
  final int? emissiveTextureIndex; // index of emissive texture
  final int emissiveTexCoord;
  final GltfTextureTransform? emissiveTextureTransform;

  /// KHR_materials_emissive_strength: multiplier applied on top of emissiveFactor.
  final double emissiveStrength;

  /// KHR_materials_transmission: percentage of light transmitted through the surface [0..1].
  final double transmissionFactor;
  final int? transmissionTextureIndex;
  final int transmissionTexCoord;
  final GltfTextureTransform? transmissionTextureTransform;

  /// KHR_materials_ior: index of refraction (default 1.5).
  final double ior;

  /// KHR_materials_volume: thickness [0..] (0 = thin-walled), optional G-channel texture, and Beer-Lambert attenuation.
  final double thicknessFactor;
  final int? thicknessTextureIndex;
  final int thicknessTexCoord;
  final GltfTextureTransform? thicknessTextureTransform;
  final double attenuationDistance;
  final Vector3 attenuationColor;

  /// KHR_materials_sheen: microfiber sheen layer (velvet/fabric) color and roughness.
  final Vector3 sheenColorFactor;
  final int? sheenColorTextureIndex;
  final int sheenColorTexCoord;
  final GltfTextureTransform? sheenColorTextureTransform;
  final double sheenRoughnessFactor;
  final int? sheenRoughnessTextureIndex;
  final int sheenRoughnessTexCoord;
  final GltfTextureTransform? sheenRoughnessTextureTransform;
  final double metallicFactor;
  final double roughnessFactor;
  final bool unlit;
  final String alphaMode; // "OPAQUE", "MASK", "BLEND"
  final double alphaCutoff;
  final bool doubleSided;

  /// Returns the index of the ORM texture (packed Occlusion/Roughness/Metallic).
  int? get ormTextureIndex => metallicRoughnessTextureIndex ?? occlusionTextureIndex;

  /// Returns the active texture transform for the material's primary UV channel.
  GltfTextureTransform? get effectiveTextureTransform =>
      baseColorTextureTransform ??
      normalTextureTransform ??
      metallicRoughnessTextureTransform ??
      occlusionTextureTransform ??
      emissiveTextureTransform;

  /// Returns the active TEXCOORD_n index for the material's primary UV channel.
  int get effectiveTexCoord {
    if (baseColorTextureIndex != null) return baseColorTexCoord;
    if (normalTextureIndex != null) return normalTexCoord;
    if (metallicRoughnessTextureIndex != null) return metallicRoughnessTexCoord;
    if (occlusionTextureIndex != null) return occlusionTexCoord;
    if (emissiveTextureIndex != null) return emissiveTexCoord;
    return 0;
  }

  GltfMaterial({
    required this.name,
    required this.baseColorFactor,
    this.baseColorTextureIndex,
    this.baseColorTexCoord = 0,
    this.baseColorTextureTransform,
    this.normalTextureIndex,
    this.normalTexCoord = 0,
    this.normalTextureTransform,
    this.normalTextureScale = 1.0,
    this.metallicRoughnessTextureIndex,
    this.metallicRoughnessTexCoord = 0,
    this.metallicRoughnessTextureTransform,
    this.occlusionTextureIndex,
    this.occlusionTexCoord = 0,
    this.occlusionTextureTransform,
    this.occlusionStrength = 1.0,
    Vector3? emissiveFactor,
    this.emissiveTextureIndex,
    this.emissiveTexCoord = 0,
    this.emissiveTextureTransform,
    this.emissiveStrength = 1.0,
    this.transmissionFactor = 0.0,
    this.transmissionTextureIndex,
    this.transmissionTexCoord = 0,
    this.transmissionTextureTransform,
    this.ior = 1.5,
    this.thicknessFactor = 0.0,
    this.thicknessTextureIndex,
    this.thicknessTexCoord = 0,
    this.thicknessTextureTransform,
    this.attenuationDistance = double.infinity,
    Vector3? attenuationColor,
    Vector3? sheenColorFactor,
    this.sheenColorTextureIndex,
    this.sheenColorTexCoord = 0,
    this.sheenColorTextureTransform,
    this.sheenRoughnessFactor = 0.0,
    this.sheenRoughnessTextureIndex,
    this.sheenRoughnessTexCoord = 0,
    this.sheenRoughnessTextureTransform,
    this.metallicFactor = 1.0,
    this.roughnessFactor = 1.0,
    this.unlit = false,
    this.alphaMode = 'OPAQUE',
    this.alphaCutoff = 0.5,
    this.doubleSided = false,
  }) : emissiveFactor = emissiveFactor ?? Vector3.zero(),
       attenuationColor = attenuationColor ?? Vector3(1.0, 1.0, 1.0),
       sheenColorFactor = sheenColorFactor ?? Vector3.zero();

  static GltfMaterial parse(Map<String, dynamic> json) {
    final pbr = json['pbrMetallicRoughness'] as Map<String, dynamic>? ?? {};

    // Base Color Factor
    Vector4 color = Vector4(1.0, 1.0, 1.0, 1.0);
    if (pbr.containsKey('baseColorFactor')) {
      final list = (pbr['baseColorFactor'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
      if (list.length == 4) {
        color = Vector4(list[0], list[1], list[2], list[3]);
      }
    }

    // Base Color Texture
    int? texIndex;
    int baseColorTexCoord = 0;
    GltfTextureTransform? baseColorTransform;
    if (pbr.containsKey('baseColorTexture')) {
      final tex = pbr['baseColorTexture'] as Map<String, dynamic>;
      texIndex = tex['index'] as int?;
      baseColorTransform = GltfTextureTransform.parseFromTextureInfo(tex);
      baseColorTexCoord = baseColorTransform?.texCoord ?? (tex['texCoord'] as int? ?? 0);
    }

    // Normal Texture
    int? normalTexIndex;
    int normalTexCoord = 0;
    GltfTextureTransform? normalTransform;
    double normalScale = 1.0;
    if (json.containsKey('normalTexture')) {
      final normalTex = json['normalTexture'] as Map<String, dynamic>;
      normalTexIndex = normalTex['index'] as int?;
      normalTransform = GltfTextureTransform.parseFromTextureInfo(normalTex);
      normalTexCoord = normalTransform?.texCoord ?? (normalTex['texCoord'] as int? ?? 0);
      if (normalTex.containsKey('scale')) {
        normalScale = (normalTex['scale'] as num).toDouble();
      }
    }

    // Metallic-Roughness Texture
    int? mrTexIndex;
    int mrTexCoord = 0;
    GltfTextureTransform? mrTransform;
    if (pbr.containsKey('metallicRoughnessTexture')) {
      final mrTex = pbr['metallicRoughnessTexture'] as Map<String, dynamic>;
      mrTexIndex = mrTex['index'] as int?;
      mrTransform = GltfTextureTransform.parseFromTextureInfo(mrTex);
      mrTexCoord = mrTransform?.texCoord ?? (mrTex['texCoord'] as int? ?? 0);
    }

    // Occlusion Texture
    int? occlusionTexIndex;
    int occlusionTexCoord = 0;
    GltfTextureTransform? occlusionTransform;
    double occlusionStrength = 1.0;
    if (json.containsKey('occlusionTexture')) {
      final occTex = json['occlusionTexture'] as Map<String, dynamic>;
      occlusionTexIndex = occTex['index'] as int?;
      occlusionTransform = GltfTextureTransform.parseFromTextureInfo(occTex);
      occlusionTexCoord = occlusionTransform?.texCoord ?? (occTex['texCoord'] as int? ?? 0);
      if (occTex.containsKey('strength')) {
        occlusionStrength = (occTex['strength'] as num).toDouble();
      }
    }

    // Emissive Factor
    Vector3 emissiveFactor = Vector3.zero();
    if (json.containsKey('emissiveFactor')) {
      final list = (json['emissiveFactor'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
      if (list.length >= 3) {
        emissiveFactor = Vector3(list[0], list[1], list[2]);
      }
    }

    // Emissive Texture
    int? emissiveTexIndex;
    int emissiveTexCoord = 0;
    GltfTextureTransform? emissiveTransform;
    if (json.containsKey('emissiveTexture')) {
      final emTex = json['emissiveTexture'] as Map<String, dynamic>;
      emissiveTexIndex = emTex['index'] as int?;
      emissiveTransform = GltfTextureTransform.parseFromTextureInfo(emTex);
      emissiveTexCoord = emissiveTransform?.texCoord ?? (emTex['texCoord'] as int? ?? 0);
    }

    // Metallic/Roughness
    double metallic = 1.0;
    double roughness = 1.0;
    if (pbr.containsKey('metallicFactor')) {
      metallic = (pbr['metallicFactor'] as num).toDouble();
    }
    if (pbr.containsKey('roughnessFactor')) {
      roughness = (pbr['roughnessFactor'] as num).toDouble();
    }

    // KHR_materials_emissive_strength
    double emissiveStrength = 1.0;
    final extensions = json['extensions'] as Map<String, dynamic>?;
    if (extensions != null && extensions.containsKey('KHR_materials_emissive_strength')) {
      final ext = extensions['KHR_materials_emissive_strength'] as Map<String, dynamic>;
      if (ext.containsKey('emissiveStrength')) {
        emissiveStrength = (ext['emissiveStrength'] as num).toDouble();
      }
    }

    // KHR_materials_transmission
    double transmissionFactor = 0.0;
    int? transmissionTexIndex;
    int transmissionTexCoord = 0;
    GltfTextureTransform? transmissionTransform;
    if (extensions != null && extensions.containsKey('KHR_materials_transmission')) {
      final ext = extensions['KHR_materials_transmission'] as Map<String, dynamic>;
      if (ext.containsKey('transmissionFactor')) {
        transmissionFactor = (ext['transmissionFactor'] as num).toDouble();
      }
      if (ext.containsKey('transmissionTexture')) {
        final transTex = ext['transmissionTexture'] as Map<String, dynamic>;
        transmissionTexIndex = transTex['index'] as int?;
        transmissionTransform = GltfTextureTransform.parseFromTextureInfo(transTex);
        transmissionTexCoord = transmissionTransform?.texCoord ?? (transTex['texCoord'] as int? ?? 0);
      }
    }

    // KHR_materials_ior
    double ior = 1.5;
    if (extensions != null && extensions.containsKey('KHR_materials_ior')) {
      final ext = extensions['KHR_materials_ior'] as Map<String, dynamic>;
      if (ext.containsKey('ior')) {
        ior = (ext['ior'] as num).toDouble();
      }
    }

    // KHR_materials_volume
    double thicknessFactor = 0.0;
    int? thicknessTexIndex;
    int thicknessTexCoord = 0;
    GltfTextureTransform? thicknessTransform;
    double attenuationDistance = double.infinity;
    Vector3 attenuationColor = Vector3(1.0, 1.0, 1.0);
    if (extensions != null && extensions.containsKey('KHR_materials_volume')) {
      final ext = extensions['KHR_materials_volume'] as Map<String, dynamic>;
      if (ext.containsKey('thicknessFactor')) {
        thicknessFactor = (ext['thicknessFactor'] as num).toDouble();
      }
      if (ext.containsKey('thicknessTexture')) {
        final thickTex = ext['thicknessTexture'] as Map<String, dynamic>;
        thicknessTexIndex = thickTex['index'] as int?;
        thicknessTransform = GltfTextureTransform.parseFromTextureInfo(thickTex);
        thicknessTexCoord = thicknessTransform?.texCoord ?? (thickTex['texCoord'] as int? ?? 0);
      }
      if (ext.containsKey('attenuationDistance')) {
        attenuationDistance = (ext['attenuationDistance'] as num).toDouble();
      }
      if (ext.containsKey('attenuationColor')) {
        final list = (ext['attenuationColor'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
        if (list.length == 3) {
          attenuationColor = Vector3(list[0], list[1], list[2]);
        }
      }
    }

    // KHR_materials_sheen
    Vector3 sheenColorFactor = Vector3.zero();
    int? sheenColorTexIndex;
    int sheenColorTexCoord = 0;
    GltfTextureTransform? sheenColorTransform;
    double sheenRoughnessFactor = 0.0;
    int? sheenRoughnessTexIndex;
    int sheenRoughnessTexCoord = 0;
    GltfTextureTransform? sheenRoughnessTransform;
    if (extensions != null && extensions.containsKey('KHR_materials_sheen')) {
      final ext = extensions['KHR_materials_sheen'] as Map<String, dynamic>;
      if (ext.containsKey('sheenColorFactor')) {
        final list = (ext['sheenColorFactor'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
        if (list.length >= 3) {
          sheenColorFactor = Vector3(list[0], list[1], list[2]);
        }
      }
      if (ext.containsKey('sheenColorTexture')) {
        final scTex = ext['sheenColorTexture'] as Map<String, dynamic>;
        sheenColorTexIndex = scTex['index'] as int?;
        sheenColorTransform = GltfTextureTransform.parseFromTextureInfo(scTex);
        sheenColorTexCoord = sheenColorTransform?.texCoord ?? (scTex['texCoord'] as int? ?? 0);
      }
      if (ext.containsKey('sheenRoughnessFactor')) {
        sheenRoughnessFactor = (ext['sheenRoughnessFactor'] as num).toDouble();
      }
      if (ext.containsKey('sheenRoughnessTexture')) {
        final srTex = ext['sheenRoughnessTexture'] as Map<String, dynamic>;
        sheenRoughnessTexIndex = srTex['index'] as int?;
        sheenRoughnessTransform = GltfTextureTransform.parseFromTextureInfo(srTex);
        sheenRoughnessTexCoord = sheenRoughnessTransform?.texCoord ?? (srTex['texCoord'] as int? ?? 0);
      }
    }

    // KHR_materials_unlit
    final bool unlit = extensions != null && extensions.containsKey('KHR_materials_unlit');

    return GltfMaterial(
      name: json['name'] as String? ?? 'Material',
      baseColorFactor: color,
      baseColorTextureIndex: texIndex,
      baseColorTexCoord: baseColorTexCoord,
      baseColorTextureTransform: baseColorTransform,
      normalTextureIndex: normalTexIndex,
      normalTexCoord: normalTexCoord,
      normalTextureTransform: normalTransform,
      normalTextureScale: normalScale,
      metallicRoughnessTextureIndex: mrTexIndex,
      metallicRoughnessTexCoord: mrTexCoord,
      metallicRoughnessTextureTransform: mrTransform,
      occlusionTextureIndex: occlusionTexIndex,
      occlusionTexCoord: occlusionTexCoord,
      occlusionTextureTransform: occlusionTransform,
      occlusionStrength: occlusionStrength,
      emissiveFactor: emissiveFactor,
      emissiveTextureIndex: emissiveTexIndex,
      emissiveTexCoord: emissiveTexCoord,
      emissiveTextureTransform: emissiveTransform,
      emissiveStrength: emissiveStrength,
      transmissionFactor: transmissionFactor,
      transmissionTextureIndex: transmissionTexIndex,
      transmissionTexCoord: transmissionTexCoord,
      transmissionTextureTransform: transmissionTransform,
      ior: ior,
      thicknessFactor: thicknessFactor,
      thicknessTextureIndex: thicknessTexIndex,
      thicknessTexCoord: thicknessTexCoord,
      thicknessTextureTransform: thicknessTransform,
      attenuationDistance: attenuationDistance,
      attenuationColor: attenuationColor,
      sheenColorFactor: sheenColorFactor,
      sheenColorTextureIndex: sheenColorTexIndex,
      sheenColorTexCoord: sheenColorTexCoord,
      sheenColorTextureTransform: sheenColorTransform,
      sheenRoughnessFactor: sheenRoughnessFactor,
      sheenRoughnessTextureIndex: sheenRoughnessTexIndex,
      sheenRoughnessTexCoord: sheenRoughnessTexCoord,
      sheenRoughnessTextureTransform: sheenRoughnessTransform,
      metallicFactor: metallic,
      roughnessFactor: roughness,
      unlit: unlit,
      alphaMode: json['alphaMode'] as String? ?? 'OPAQUE',
      alphaCutoff: (json['alphaCutoff'] as num?)?.toDouble() ?? 0.5,
      doubleSided: json['doubleSided'] as bool? ?? false,
    );
  }
}
