// Macbear3D engine
import '../m3_internal.dart';

abstract final class M3ShaderVariantBits {
  // 影響深度（shadow caster 保留）
  // static const int enableSkinning = 1 << 0; // 0b0001
  static const int enableAlphaTest = 1 << 1; // 0b0010

  // 只影響著色（shadow caster 去除）
  static const int enableNormalMap = 1 << 2; // 0b0100
  static const int enableShadowReceive = 1 << 3; // 0b1000

  static const int casterMask = enableAlphaTest; // 0b0010
}

/// Represents a single sub-mesh draw call data for sorting and batching.
class M3RenderItem {
  final M3Entity entity;
  final M3SubMesh subMesh;
  final Matrix4 worldMatrix;
  // late Matrix4 worldMatrixInv;
  final double depth;
  int variantKey = 0;
  List<M3PointLight> pointLights = [];
  List<M3SpotLight> spotLights = [];

  M3RenderItem({required this.entity, required this.subMesh, required this.worldMatrix, required this.depth}) {
    // worldMatrixInv = Matrix4.inverted(worldMatrix);
    variantKey = buildVariantKey();
  }

  /// Priority for sorting opaque objects.
  /// Group by Material (program + texture) then by proximity.
  int get opaqueSortKey {
    // We could use program.id and texture.id if they were available
    // For now, we use material hash or just basic distance.
    return subMesh.mtr.renderOrder;
  }

  int buildVariantKey() {
    int bits = 0;

    if (subMesh.mtr.alphaMode == M3AlphaMode.mask) {
      bits |= M3ShaderVariantBits.enableAlphaTest;
    }

    // check normal map
    final frameUseNormalMap = M3AppEngine.instance.renderEngine.options.useNormalMap;
    if (subMesh.mtr.normalTexture != null && frameUseNormalMap) {
      bits |= M3ShaderVariantBits.enableNormalMap;
    }

    final frameUseShadow = M3AppEngine.instance.renderEngine.isShadowEnabled;
    if (subMesh.mtr.receiveShadow && frameUseShadow) {
      bits |= M3ShaderVariantBits.enableShadowReceive;
    }

    return bits;
  }
}

/// batch items for instance
class M3RenderBatch {
  final List<M3RenderItem> items = [];
  final M3Material mtr;
  final M3Geom geom;
  final int variantKey;

  /// Merged affecting lights across all items in this batch (max 8 + 8).
  final List<M3PointLight> pointLights = [];
  final List<M3SpotLight> spotLights = [];

  M3RenderBatch({required this.geom, required this.mtr, required this.variantKey});

  int get instanceCount => items.length;

  /// Add an item to this batch and merge its affecting lights (up to 8 + 8).
  void addItem(M3RenderItem item) {
    items.add(item);
    _mergeLights(pointLights, item.pointLights, M3PointLightManager.maxActiveLights);
    _mergeLights(spotLights, item.spotLights, M3SpotLightManager.maxActiveLights);
  }

  static void _mergeLights<T extends M3PointLight>(List<T> target, List<T> source, int maxCount) {
    for (final light in source) {
      if (target.contains(light)) continue;
      if (target.length < maxCount) {
        target.add(light);
      } else if (light.castShadow) {
        final nonShadowIdx = target.indexWhere((l) => !l.castShadow);
        if (nonShadowIdx != -1) {
          target[nonShadowIdx] = light;
        }
      }
    }
  }
}

/// A queue of render items to be processed in a specific order.
class M3RenderQueue {
  final List<M3RenderItem> items = [];
  final List<M3RenderBatch> batches = [];

  void clear() {
    items.clear();
    batches.clear();
  }

  void add(M3RenderItem item) => items.add(item);

  bool get isEmpty => items.isEmpty;

  /// Sort opaque items:
  /// 1. User specified render order
  /// 2. Variant key (group by shader variant: normalmap, shadow, etc. to minimize state changes)
  /// 3. Proximity (Front-to-Back for Early-Z optimization)
  void sortOpaque() {
    items.sort((a, b) {
      // 1. User specified render order
      if (a.subMesh.mtr.renderOrder != b.subMesh.mtr.renderOrder) {
        return a.subMesh.mtr.renderOrder.compareTo(b.subMesh.mtr.renderOrder);
      }
      // 2. Shader variant key (batch by program variant)
      if (a.variantKey != b.variantKey) {
        return a.variantKey.compareTo(b.variantKey);
      }
      // 3. Proximity (Front-to-Back)
      return a.depth.compareTo(b.depth);
    });
  }

  /// Sort transparent items:
  /// 1. User specified render order
  /// 2. Proximity (Back-to-Front for correct alpha blending)
  /// 3. Variant key (secondary batching if at the same depth)
  void sortTransparent() {
    items.sort((a, b) {
      // 1. User specified render order
      if (a.subMesh.mtr.renderOrder != b.subMesh.mtr.renderOrder) {
        return a.subMesh.mtr.renderOrder.compareTo(b.subMesh.mtr.renderOrder);
      }
      // 2. Proximity (Back-to-Front)
      final depthCompare = b.depth.compareTo(a.depth);
      if (depthCompare != 0) {
        return depthCompare;
      }
      // 3. Shader variant key
      return a.variantKey.compareTo(b.variantKey);
    });
  }

  /// Build batches for instanced rendering.
  /// Items sharing the same [M3Geom], [M3Material], and [variantKey] are grouped together into [M3RenderBatch].
  /// Skinned meshes and pre-instanced meshes remain in their own individual batch.
  ///
  /// When [preserveOrder] is true, an item is only merged into the
  /// immediately preceding batch (consecutive-only merging), so the
  /// current item order is kept. Use this for the transparent queue,
  /// where back-to-front draw order matters more than draw-call count.
  void buildBatches({bool preserveOrder = false}) {
    batches.clear();
    if (items.isEmpty) return;

    final Map<(M3Geom, M3Material, int), M3RenderBatch> batchMap = {};
    bool lastBatchCanMerge = false;

    for (final item in items) {
      final sub = item.subMesh;

      // Items that cannot be batched with others:
      // - Skinned meshes (animated bones)
      // - Already pre-instanced mesh entities (e.g. M3InstancedMesh)
      final bool canBatch = sub.skin == null && !item.entity.isInstanced;

      if (!canBatch) {
        final singleBatch = M3RenderBatch(geom: sub.geom, mtr: sub.mtr, variantKey: item.variantKey)..addItem(item);
        batches.add(singleBatch);
        lastBatchCanMerge = false;
        continue;
      }

      if (preserveOrder) {
        // Consecutive-only merging: never pull an item forward past
        // items of another material, or the sorted draw order breaks.
        if (lastBatchCanMerge &&
            batches.last.geom == sub.geom &&
            batches.last.mtr == sub.mtr &&
            batches.last.variantKey == item.variantKey) {
          batches.last.addItem(item);
        } else {
          batches.add(M3RenderBatch(geom: sub.geom, mtr: sub.mtr, variantKey: item.variantKey)..addItem(item));
        }
        lastBatchCanMerge = true;
        continue;
      }

      // Group by (geom, material, variantKey)
      final key = (sub.geom, sub.mtr, item.variantKey);
      var batch = batchMap[key];
      if (batch == null) {
        batch = M3RenderBatch(geom: sub.geom, mtr: sub.mtr, variantKey: item.variantKey);
        batchMap[key] = batch;
        batches.add(batch);
      }
      batch.addItem(item);
    }
  }
}
