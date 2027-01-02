// Macbear3D engine
import '../m3_internal.dart';

/// Alpha blending modes for materials.
enum M3AlphaMode {
  /// Standard opaque rendering.
  opaque,

  /// Semi-transparent rendering with alpha blending.
  blend,

  /// Binary transparency (pixel is either visible or discarded).
  mask,
}

/// Material properties for rendering (diffuse color, specular, shininess, textures).
class M3Material {
  Vector4 diffuse = Vector4(1.0, 1.0, 1.0, 1.0);
  Vector3 specular = Vector3(0.3, 0.3, 0.3);
  double shininess = 16; // glossiness [1 ~ 128]
  double reflection = 0.0;
  double metallic = 0.0;
  double roughness = 0.8;
  int mipLevel = 7; // max mipmap level for reflection roughness
  M3AlphaMode alphaMode = M3AlphaMode.opaque;
  double alphaCutoff = 0.5; // alpha test threshold for M3AlphaMode.mask
  bool doubleSided = false;
  bool receiveShadow = true;
  bool unlit = false; // KHR_materials_unlit: ignore all lighting and shadows
  int renderOrder = 0; // manual override for fine-tuned sorting

  // textures
  // Lazily defaults to the shared white texture on first access, so
  // constructing a material does not require a live GL context
  // (unit tests, asset parsing, headless tooling).
  M3Texture? _diffuseTexture;

  /// Diffuse (base color) texture; defaults to shared white.
  M3Texture get diffuseTexture => _diffuseTexture ??= M3Resources.texWhite;
  set diffuseTexture(M3Texture texture) => _diffuseTexture = texture;
  M3Texture? normalTexture;
  double normalScale = 1.0;
  M3Texture? ormTexture; // AmbientOcclusion(R), Roughness(G), Metallic(B)
  double occlusionStrength = 1.0;
  Vector3 emissive = Vector3.zero();

  /// KHR_materials_emissive_strength multiplier (default 1.0).
  /// The final emissive value sent to the shader is [emissive] × [emissiveStrength].
  double emissiveStrength = 1.0;
  M3Texture? emissiveTexture;

  /// KHR_materials_transmission: transmission factor [0..1] and optional R-channel texture.
  double transmission = 0.0;
  M3Texture? transmissionTexture;

  /// KHR_materials_ior: index of refraction (default 1.5).
  double ior = 1.5;

  /// KHR_materials_volume: thickness factor (0 = thin-walled), optional G-channel texture, and Beer-Lambert attenuation.
  double thicknessFactor = 0.0;
  M3Texture? thicknessTexture;
  double attenuationDistance = double.infinity;
  Vector3 attenuationColor = Vector3(1.0, 1.0, 1.0);

  /// KHR_materials_sheen: microfiber sheen layer (velvet/fabric) color, roughness, and optional textures.
  Vector3 sheenColor = Vector3.zero();
  double sheenRoughness = 0.0;
  M3Texture? sheenColorTexture;
  M3Texture? sheenRoughnessTexture;

  /// True if this material uses screen-space transmission.
  bool get hasTransmission => transmission > 0.0 || transmissionTexture != null;

  /// True if this material uses microfiber sheen.
  bool get hasSheen => sheenColor.r > 0.0 || sheenColor.g > 0.0 || sheenColor.b > 0.0 || sheenColorTexture != null;
  Matrix3 texMatrix = Matrix3.identity();

  M3PlanarReflection? planarReflection; // planar reflection
  M3Texture? reflectionCubemap; // reflection by probe

  M3Material();

  /// Sets the material to a matte (diffuse-only) state.
  /// No reflection, no specular highlights, and full roughness.
  void setMatte() {
    metallic = 0.0;
    roughness = 1.0;
    reflection = 0.0;
    specular.setZero();
    shininess = 1.0;
  }

  /// Sets the material to a glossy (reflective) state.
  void setGlossy() {
    metallic = 1.0;
    roughness = 0.0;
    reflection = 1.0;
    specular.setValues(1.0, 1.0, 1.0);
    shininess = 128.0;
  }

  /// Creates a deep copy of this material.
  /// Vector and Matrix properties are cloned, while texture references are shared.
  M3Material clone() {
    return M3Material()..setFrom(this);
  }

  /// Copies all properties from another material.
  void setFrom(M3Material other) {
    diffuse.setFrom(other.diffuse);
    specular.setFrom(other.specular);
    shininess = other.shininess;
    reflection = other.reflection;
    metallic = other.metallic;
    roughness = other.roughness;
    mipLevel = other.mipLevel;
    alphaMode = other.alphaMode;
    alphaCutoff = other.alphaCutoff;
    doubleSided = other.doubleSided;
    receiveShadow = other.receiveShadow;
    unlit = other.unlit;
    renderOrder = other.renderOrder;
    diffuseTexture = other.diffuseTexture;
    normalTexture = other.normalTexture;
    normalScale = other.normalScale;
    ormTexture = other.ormTexture;
    occlusionStrength = other.occlusionStrength;
    emissive.setFrom(other.emissive);
    emissiveStrength = other.emissiveStrength;
    emissiveTexture = other.emissiveTexture;
    transmission = other.transmission;
    transmissionTexture = other.transmissionTexture;
    ior = other.ior;
    thicknessFactor = other.thicknessFactor;
    thicknessTexture = other.thicknessTexture;
    attenuationDistance = other.attenuationDistance;
    attenuationColor.setFrom(other.attenuationColor);
    sheenColor.setFrom(other.sheenColor);
    sheenRoughness = other.sheenRoughness;
    sheenColorTexture = other.sheenColorTexture;
    sheenRoughnessTexture = other.sheenRoughnessTexture;
    texMatrix.setFrom(other.texMatrix);
    planarReflection = other.planarReflection;
    reflectionCubemap = other.reflectionCubemap;
  }

  factory M3Material.fromGltf(GltfMaterial gltfMat, GltfDocument doc) {
    final mtr = M3Material();
    // Base Color
    mtr.diffuse.setFrom(gltfMat.baseColorFactor);
    mtr.metallic = gltfMat.metallicFactor;
    mtr.roughness = gltfMat.roughnessFactor;
    mtr.doubleSided = gltfMat.doubleSided;
    mtr.unlit = gltfMat.unlit;
    mtr.alphaCutoff = gltfMat.alphaCutoff;
    mtr.emissive.setFrom(gltfMat.emissiveFactor);
    mtr.emissiveStrength = gltfMat.emissiveStrength;
    if (gltfMat.alphaMode == 'BLEND') {
      mtr.alphaMode = M3AlphaMode.blend;
    } else if (gltfMat.alphaMode == 'MASK') {
      mtr.alphaMode = M3AlphaMode.mask;
    }

    // Base Color Texture
    if (gltfMat.baseColorTextureIndex != null) {
      final texIndex = gltfMat.baseColorTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.diffuseTexture = tex;
        }
      }
    }

    // Normal Texture
    if (gltfMat.normalTextureIndex != null) {
      final texIndex = gltfMat.normalTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.normalTexture = tex;
          mtr.normalScale = gltfMat.normalTextureScale;
          // mtr.diffuseTexture = tex;
        }
      }
    }

    // ORM Texture (Occlusion / Roughness / Metallic)
    if (gltfMat.ormTextureIndex != null) {
      final texIndex = gltfMat.ormTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.ormTexture = tex;
          mtr.occlusionStrength = gltfMat.occlusionStrength;
        }
      }
    }

    // Emissive Texture
    if (gltfMat.emissiveTextureIndex != null) {
      final texIndex = gltfMat.emissiveTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.emissiveTexture = tex;
        }
      }
    }

    // KHR_materials_transmission & KHR_materials_ior
    mtr.transmission = gltfMat.transmissionFactor;
    mtr.ior = gltfMat.ior;
    if (gltfMat.transmissionTextureIndex != null) {
      final texIndex = gltfMat.transmissionTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.transmissionTexture = tex;
        }
      }
    }

    // KHR_materials_volume
    mtr.thicknessFactor = gltfMat.thicknessFactor;
    mtr.attenuationDistance = gltfMat.attenuationDistance;
    mtr.attenuationColor.setFrom(gltfMat.attenuationColor);
    if (gltfMat.thicknessTextureIndex != null) {
      final texIndex = gltfMat.thicknessTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.thicknessTexture = tex;
        }
      }
    }

    // KHR_materials_sheen
    mtr.sheenColor.setFrom(gltfMat.sheenColorFactor);
    mtr.sheenRoughness = gltfMat.sheenRoughnessFactor;
    if (gltfMat.sheenColorTextureIndex != null) {
      final texIndex = gltfMat.sheenColorTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.sheenColorTexture = tex;
        }
      }
    }
    if (gltfMat.sheenRoughnessTextureIndex != null) {
      final texIndex = gltfMat.sheenRoughnessTextureIndex!;
      if (texIndex < doc.runtimeTextures.length) {
        final tex = doc.runtimeTextures[texIndex];
        if (tex is M3Texture) {
          mtr.sheenRoughnessTexture = tex;
        }
      }
    }
    // KHR_texture_transform
    final transform = gltfMat.effectiveTextureTransform;
    if (transform != null) {
      mtr.texMatrix.setFrom(transform.toMatrix3());
    }

    return mtr;
  }
}
