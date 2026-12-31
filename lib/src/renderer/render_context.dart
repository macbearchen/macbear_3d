// Macbear3D engine
import '../m3_internal.dart';

/// rendering mode: solid - triangle, wireframe - edges
enum M3FillMode { solid, wireframe }

class M3RenderContext {
  late M3Scene _scene;
  late M3Camera _viewer; // scene camera or light (light for shadow map)

  final M3InstanceBuffer instanceBuffer = M3InstanceBuffer();

  // render queue: opaque, masked, transmission, transparent
  final M3RenderQueue queueOpaque = M3RenderQueue(); // M3AlphaMode.opaque
  final M3RenderQueue queueMasked = M3RenderQueue(); // M3AlphaMode.mask
  final M3RenderQueue queueTransmission = M3RenderQueue(); // KHR_materials_transmission
  final M3RenderQueue queueTransparent = M3RenderQueue(); // M3AlphaMode.blend

  // reflection queue
  final M3RenderQueue queuePlanarReflection = M3RenderQueue();
  final M3RenderQueue queueReflectionProbe = M3RenderQueue();

  /// Lights whose sphere of influence intersects the camera frustum.
  /// Computed once per [prepareRenderQueue] call and shared by all render items.
  List<M3PointLight> visiblePointLights = [];
  List<M3SpotLight> visibleSpotLights = [];

  /// prepare render queue: collect renderItems for opaque, masked, transparent...
  void prepareRenderQueue(
    M3Scene scene,
    M3Camera viewer, {
    bool bOnlyOpaque = false,
    bool collectLights = true,
    M3PlanarReflection? excludeReflection,
    M3Texture? excludeCubemap,
  }) {
    // reset queues
    queueOpaque.clear();
    queueMasked.clear();
    queueTransmission.clear();
    queueTransparent.clear();

    queuePlanarReflection.clear();
    queueReflectionProbe.clear();

    // store scene, viewer
    _scene = scene;
    _viewer = viewer;

    // --- Light frustum culling ---
    // Point lights: sphere test (center + range).
    // Spot lights: cone frustum test via lightViewer — tighter than a sphere,
    // correctly rejects narrow cones pointing away from the camera.
    // The resulting lists are shared by every render item so the culling cost
    // is paid only once per prepareRenderQueue call.
    if (collectLights) {
      visiblePointLights = [
        for (final light in scene.pointLights)
          if (viewer.isPointLightVisible(light)) light,
      ];
      if (visiblePointLights.length > M3PointLightManager.maxSceneLights) {
        final camPos = viewer.position;
        visiblePointLights.sort((a, b) {
          if (a.castShadow != b.castShadow) return a.castShadow ? -1 : 1;
          final da = a.worldMatrix.getTranslation().distanceToSquared(camPos);
          final db = b.worldMatrix.getTranslation().distanceToSquared(camPos);
          return da.compareTo(db);
        });
        visiblePointLights = visiblePointLights.sublist(0, M3PointLightManager.maxSceneLights);
      }

      visibleSpotLights = [
        for (final light in scene.spotLights)
          if (viewer.isSpotLightVisible(light)) light,
      ];
      if (visibleSpotLights.length > M3SpotLightManager.maxSceneLights) {
        final camPos = viewer.position;
        visibleSpotLights.sort((a, b) {
          if (a.castShadow != b.castShadow) return a.castShadow ? -1 : 1;
          final da = a.worldMatrix.getTranslation().distanceToSquared(camPos);
          final db = b.worldMatrix.getTranslation().distanceToSquared(camPos);
          return da.compareTo(db);
        });
        visibleSpotLights = visibleSpotLights.sublist(0, M3SpotLightManager.maxSceneLights);
      }
    } else {
      visiblePointLights = [];
      visibleSpotLights = [];
    }

    final stats = M3AppEngine.instance.renderEngine.stats;

    // statistics: light counts (visible = frustum-culled, total = scene list)
    if (stats.enabled) {
      stats.visiblePointLights = visiblePointLights.length;
      stats.totalPointLights = scene.pointLights.length;
      stats.visibleSpotLights = visibleSpotLights.length;
      stats.totalSpotLights = scene.spotLights.length;
    }

    // 1. Collect phase: Cull and categorize into queues
    for (final entity in scene.entities) {
      // exclude specific entities
      if (excludeCubemap != null && entity.mesh.subMeshes.any((sub) => sub.mtr.reflectionCubemap == excludeCubemap)) {
        continue;
      }

      // statistics: total entities
      if (stats.enabled) {
        stats.totalEntities++;
        stats.totalSubmeshes += entity.mesh.subMeshes.length;
      }

      // culling
      if (!viewer.isVisible(entity.worldBounding)) {
        continue;
      }

      // statistics: visible entities
      if (stats.enabled) stats.entities++;

      final meshMatrix = entity.worldMatrix * entity.mesh.initMatrix;
      final subMeshCount = entity.mesh.subMeshes.length;
      for (final sub in entity.mesh.subMeshes) {
        // submesh culling check (skipped for single-submesh meshes)
        if (subMeshCount > 1 && !viewer.isVisible(sub.worldBounding)) {
          continue;
        }

        // statistics: visible sub-meshes, vertices, triangles
        if (stats.enabled) {
          stats.submeshes++;
          stats.vertices += sub.geom.vertexCount;
          stats.triangles += sub.geom.getTriangleCount();
          if (sub.mtr.alphaMode == M3AlphaMode.mask) stats.maskedSubmeshes++;
          if (sub.mtr.normalTexture != null && M3AppEngine.instance.renderEngine.options.useNormalMap) {
            stats.normalmapSubmeshes++;
          }
          if (sub.mtr.ormTexture != null && M3AppEngine.instance.renderEngine.options.useOcclusion) {
            stats.occlusionSubmeshes++;
          }
        }

        // skip planar reflection surface
        if (excludeReflection != null && sub.mtr.planarReflection == excludeReflection) {
          continue;
        }

        final worldMat = meshMatrix * sub.localMatrix;
        final viewPos = viewer.viewMatrix * worldMat.getTranslation();
        // Depth for sorting: positive distance in front of the camera
        // (view-space Z is negative forward, so negate it).
        // Larger = farther. sortTransparent sorts descending
        // (far-to-near, correct for alpha blending); sortOpaque sorts
        // ascending (near-to-far, front-to-back for Early-Z).
        final depth = -viewPos.z;

        // Collects a sub-mesh into the appropriate queue based on its material.
        final item = M3RenderItem(entity: entity, subMesh: sub, worldMatrix: worldMat, depth: depth);
        if (collectLights && !sub.mtr.unlit) {
          final bounds = entity.isInstanced ? entity.worldBounding : sub.worldBounding;
          _collectItemLights(item, bounds);
        }

        // 1-1. Collect for opacity / masked / transmission / transparency
        final useTransmission = M3AppEngine.instance.renderEngine.options.useTransmission;
        if (useTransmission && sub.mtr.hasTransmission && !sub.mtr.unlit) {
          if (!bOnlyOpaque) {
            queueTransmission.add(item);
          }
        } else if (sub.mtr.alphaMode == M3AlphaMode.blend) {
          if (!bOnlyOpaque) {
            queueTransparent.add(item);
          }
        } else if (sub.mtr.alphaMode == M3AlphaMode.mask) {
          queueMasked.add(item);
        } else {
          queueOpaque.add(item);
        }

        // 1-2. Collect for reflection
        if (sub.mtr.reflection > 0.0) {
          if (sub.mtr.planarReflection != null) {
            queuePlanarReflection.add(item); // planar mode: for mirror
          } else {
            queueReflectionProbe.add(item); // cubemap mode: for reflection probe
          }
        }
      }
    }
    // 2. Sort opaque and masked (Front-to-Back for Early-Z)
    // Macbear note: For Instancing, NOT call sortOpaque() to improve performance.
    // queueOpaque.sortOpaque();
    // queueMasked.sortOpaque();

    // Build instanced batches for opaque and masked queues
    queueOpaque.buildBatches();
    queueMasked.buildBatches();

    if (bOnlyOpaque) {
      return; // remark it: produce some shore effect
    }

    // 3. Sort transmission & transparent (back-to-front)
    queueTransmission.sortTransparent();
    queueTransmission.buildBatches(preserveOrder: true);

    queueTransparent.sortTransparent();
    // Preserve sorted order: batching transparents globally by
    // material would undo the back-to-front sort.
    queueTransparent.buildBatches(preserveOrder: true);

    // 4. reflection batch
    queuePlanarReflection.buildBatches();
    queueReflectionProbe.buildBatches();

    if (stats.enabled) {
      stats.batchDrawCalls += queueOpaque.batches.length;
      stats.batchDrawCalls += queueMasked.batches.length;
      stats.batchDrawCalls += queueTransmission.batches.length;
      stats.batchDrawCalls += queueTransparent.batches.length;
      stats.batchDrawCalls += queuePlanarReflection.batches.length;
      stats.batchDrawCalls += queueReflectionProbe.batches.length;
    }
  }

  bool get needsTransmissionPass => !queueTransmission.isEmpty;

  bool needsPlanarReflectionPass() {
    return queuePlanarReflection.items.any((item) => item.subMesh.mtr.planarReflection != null);
  }

  bool needsReflectionProbePass() {
    return queueReflectionProbe.items.any((item) => item.subMesh.mtr.reflectionCubemap != null);
  }

  /// Render opaque and masked queues (no blending, depth write enabled).
  void renderOpaquePass(M3Program prog) {
    final renderEngine = M3AppEngine.instance.renderEngine;
    final gl = renderEngine.gl;
    final bool useVariant = prog is M3ProgramLighting;

    gl.disable(WebGL.BLEND);
    gl.blendFunc(WebGL.ONE, WebGL.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(true);

    // (1/2) Opaque objects
    _executeQueue(queueOpaque, prog, useVariant: useVariant);

    // (2/2) Masked objects (alpha test / cutoff)
    _executeQueue(queueMasked, prog, useVariant: useVariant);
  }

  /// Render transmissive objects (KHR_materials_transmission).
  /// Samples the post-opaque sceneColor snapshot in-shader; blending is disabled.
  void renderTransmissionPass(M3Program prog) {
    if (queueTransmission.isEmpty) return;

    final renderEngine = M3AppEngine.instance.renderEngine;
    final gl = renderEngine.gl;
    final bool useVariant = prog is M3ProgramLighting;

    gl.disable(WebGL.BLEND);
    gl.depthMask(true);
    _executeQueue(queueTransmission, prog, useVariant: useVariant);
  }

  /// Render alpha-blended transparent objects (back-to-front, depth write disabled).
  void renderTransparentPass(M3Program prog) {
    if (queueTransparent.isEmpty) return;

    final renderEngine = M3AppEngine.instance.renderEngine;
    final gl = renderEngine.gl;
    final bool useVariant = prog is M3ProgramLighting;

    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    _executeQueue(queueTransparent, prog, useVariant: useVariant);
    gl.depthMask(true);
    gl.disable(WebGL.BLEND);
  }

  /// render all render queues: solid color pass
  void renderColorPass(M3Program prog) {
    renderOpaquePass(prog);
    renderTransmissionPass(prog);
    renderTransparentPass(prog);
  }

  /// render all render queues: wireframe pass
  void renderWireframePass() {
    final renderEngine = M3AppEngine.instance.renderEngine;
    final M3Program prog = renderEngine.programs.programSimple;
    final gl = renderEngine.gl;

    // 1. Opaque & Masked: Disable blending, enable depth writing
    gl.disable(WebGL.BLEND);
    gl.blendFunc(WebGL.ONE, WebGL.ONE);
    gl.depthMask(true);

    // (1/3) Opaque objects
    _executeQueue(queueOpaque, prog, fillMode: .wireframe, useVariant: false);

    // (2/4) Masked objects (alpha test / cutoff)
    _executeQueue(queueMasked, prog, fillMode: .wireframe, useVariant: false);

    // (3/4) Transmission objects
    _executeQueue(queueTransmission, prog, fillMode: .wireframe, useVariant: false);

    // 2. Transparent objects: Enable alpha blending, disable depth writing
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    // (4/4) Transparent objects
    _executeQueue(queueTransparent, prog, fillMode: .wireframe, useVariant: false);
    gl.depthMask(true);
    gl.disable(WebGL.BLEND);
  }

  /// Depth-only pass: opaque + masked with skinning + alpha test.
  /// Used by shadow map rendering — transparent objects are intentionally excluded.
  void renderDepthPass() {
    final progs = M3AppEngine.instance.renderEngine.programs;
    // Opaque: write depth, no blending
    _executeQueue(queueOpaque, progs.programDepth, useVariant: false);
    // Masked: same depth shader but with alpha cutoff
    _executeQueue(queueMasked, progs.programDepthMasked, useVariant: false);
    // transparent: intentionally skipped for shadow depth
  }

  /// composited 2-pass reflection rendering
  void renderReflectionPass() {
    final renderEngine = M3AppEngine.instance.renderEngine;
    final progManager = renderEngine.programs;
    final gl = renderEngine.gl;

    gl.depthFunc(WebGL.EQUAL); // Match exactly from 1st pass
    gl.depthMask(false); // Don't write to depth buffer in blending pass
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.ONE, WebGL.ONE_MINUS_SRC_ALPHA); // alpha blending

    final stats = renderEngine.stats;
    // (1/2) render reflection probe objects
    M3Program progProbe = progManager.programSkyboxReflect;
    final options = renderEngine.options;
    if (!options.shader.ibl) {
      _executeQueue(queueReflectionProbe, progProbe, useVariant: false); // reflection cubemap
      stats.reflection += queueReflectionProbe.items.length;
    }

    // (2/2) render planar reflection objects
    M3Program progPlanar = progManager.programMirror;
    _executeQueue(queuePlanarReflection, progPlanar, useVariant: false); // planar reflection
    stats.reflection += queuePlanarReflection.items.length;

    // Restore depth state
    gl.depthMask(true);
    gl.depthFunc(WebGL.LEQUAL);
    gl.disable(WebGL.BLEND);
  }

  /// execute queue with shader, switching among the 8 variant keys when [useVariant] is true.
  void _executeQueue(M3RenderQueue queue, M3Program prog, {M3FillMode fillMode = .solid, bool useVariant = true}) {
    if (queue.isEmpty) return;

    final renderEngine = M3AppEngine.instance.renderEngine;
    final progManager = renderEngine.programs;
    final gl = renderEngine.gl;

    M3Program? currentProg;
    int currentVariantKey = -1;

    void bindProgram(M3Program p) {
      if (currentProg == p) return;
      currentProg = p;
      gl.useProgram(p.program);
      if (p is M3ProgramLighting) {
        p.applyFrameUniforms(_viewer, uploadPointSpot: false);
        p.applyFog(_scene); // fog supported
        p.setVisibleLights(visiblePointLights, visibleSpotLights);
      } else {
        p.applyFrameUniforms(_viewer);
      }
    }

    // override material to apply entity color and reflection
    final mtrOverride = M3Material();
    final colorOverride = Vector4.all(1.0);
    // apply reflection cubemap
    final M3Texture defaultCubemap = _scene.skybox?.cubemapTexture ?? M3Resources.texDefaultCubemap;
    M3Texture currentCubemap = defaultCubemap;

    // If not using dynamic variants, bind default program upfront
    if (!useVariant) {
      bindProgram(prog);
      prog.setEnvironmentMap(currentCubemap);
    }

    // Reset dynamic instance buffer and accumulate instance matrices
    instanceBuffer.reset();
    final List<int> batchOffsets = [];
    final List<int> batchCounts = [];

    for (final batch in queue.batches) {
      final firstItem = batch.items.first;
      if (firstItem.entity.isInstanced && firstItem.entity is M3InstancedMesh) {
        final instMesh = firstItem.entity as M3InstancedMesh;
        final count = instMesh.instanceCount;
        final tint = Vector4.copy(instMesh.color)..multiply(batch.mtr.diffuse);
        if (prog.reflectionType != M3ReflectionType.none) {
          tint.a *= batch.mtr.reflection;
        }
        batchOffsets.add(
          instanceBuffer.appendMatricesAndColors(
            instMesh.matricesData,
            instMesh.colorsData,
            count,
            tint: tint,
            pointLightIndices: firstItem.pointLightIndices,
            spotLightIndices: firstItem.spotLightIndices,
          ),
        );
        batchCounts.add(count);
      } else {
        int firstOffset = -1;
        double alpha = 1.0;
        Vector4 colorItem = Vector4.all(1.0);
        if (prog.reflectionType != M3ReflectionType.none) {
          alpha = batch.mtr.reflection;
        }

        for (final item in batch.items) {
          if (fillMode == .wireframe && item.subMesh.geom is M3TerrainTileGeom) {
            colorItem.setFrom((item.subMesh.geom as M3TerrainTileGeom).lodColor);
          } else {
            colorItem.setFrom(item.entity.color);
            colorItem.multiply(batch.mtr.diffuse);
          }
          colorItem.a *= alpha;
          final offset = instanceBuffer.appendMatrix(
            item.worldMatrix,
            color: colorItem,
            pointLightIndices: item.pointLightIndices,
            spotLightIndices: item.spotLightIndices,
          );
          if (firstOffset == -1) firstOffset = offset;
        }
        batchOffsets.add(firstOffset);
        batchCounts.add(batch.items.length);
      }
    }
    instanceBuffer.upload();

    // track cull face state (default is cull face enabled)
    bool cullFaceEnabled = true;

    for (int i = 0; i < queue.batches.length; i++) {
      final batch = queue.batches[i];
      final instOffset = batchOffsets[i];
      final instCount = batchCounts[i];
      final representativeItem = batch.items.first;

      // Switch program when variant key changes
      if (useVariant) {
        if (batch.variantKey != currentVariantKey || currentProg == null) {
          currentVariantKey = batch.variantKey;
          final prog = progManager.getLightingProgramByVariant(currentVariantKey);
          bindProgram(prog);
          prog.setEnvironmentMap(currentCubemap);
        }
      }

      final prog = currentProg!;
      final sub = representativeItem.subMesh;
      final entity = representativeItem.entity;
      final nextCubemap = sub.mtr.reflectionCubemap ?? defaultCubemap;

      // toggle CULL_FACE per material
      final shouldCull = !sub.mtr.doubleSided;
      if (shouldCull != cullFaceEnabled) {
        if (shouldCull) {
          gl.enable(WebGL.CULL_FACE);
        } else {
          gl.disable(WebGL.CULL_FACE);
        }
        cullFaceEnabled = shouldCull;
      }

      // copy material from sub
      mtrOverride.setFrom(sub.mtr);
      mtrOverride.mipLevel = nextCubemap.maxMipLevel;
      colorOverride.setFrom(entity.color);
      if (prog.reflectionType != M3ReflectionType.none) {
        // for reflection pass
        // scale diffuse by reflection, and use planar reflection texture if available
        final f = mtrOverride.reflection;
        // colorOverride.setValues(f, f, f, f);
        colorOverride.setFrom(mtrOverride.diffuse);
        colorOverride.a *= f;
        // planar reflection
        if (prog.reflectionType == M3ReflectionType.planar && mtrOverride.planarReflection != null) {
          mtrOverride.diffuseTexture = mtrOverride.planarReflection!.texture;
          mtrOverride.mipLevel = mtrOverride.diffuseTexture.maxMipLevel;
        }
      }

      prog.setMatrices(_viewer, representativeItem.worldMatrix);
      prog.setMaterial(mtrOverride, colorOverride);
      prog.setSkinning(sub.skin);

      if (currentCubemap != nextCubemap) {
        currentCubemap = nextCubemap;
        prog.setEnvironmentMap(currentCubemap);
      }

      // Bind instance attributes with the proper buffer offset for this batch
      batch.geom.setInstanceBuffer(instanceBuffer.bindAttributes, instanceOffset: instOffset);
      batch.geom.drawInstanced(instanceCount: instCount, fillMode: fillMode);
    }

    instanceBuffer.unbindAttributes();

    // restore default cull face state
    if (!cullFaceEnabled) {
      gl.enable(WebGL.CULL_FACE);
    }
  }

  final List<double> _lightDistSqScratch = List<double>.filled(8, 0.0);

  void _collectItemLights(M3RenderItem item, M3Bounding bounds) {
    final aabb = bounds.aabb;
    _selectAffectingLights(
      visiblePointLights,
      aabb,
      item.pointLights,
      item.pointLightIndices,
      M3PointLightManager.maxActiveLights,
    );
    _selectAffectingLights(
      visibleSpotLights,
      aabb,
      item.spotLights,
      item.spotLightIndices,
      M3SpotLightManager.maxActiveLights,
    );
  }

  void _selectAffectingLights<T extends M3PointLight>(
    List<T> candidates,
    Aabb3 aabb,
    List<T> out,
    Uint8List outIndices,
    int maxCount,
  ) {
    out.clear();
    outIndices.fillRange(0, maxCount, M3InstanceBuffer.unusedLightIndex);
    for (int idx = 0; idx < candidates.length; idx++) {
      final light = candidates[idx];
      final rangeSq = light.range * light.range;
      final distSq = _distSqPointToAabb(light.worldMatrix.getTranslation(), aabb);
      if (distSq >= rangeSq) continue;

      if (out.length < maxCount) {
        _lightDistSqScratch[out.length] = distSq;
        outIndices[out.length] = idx;
        out.add(light);
      } else {
        // Replace the least-important entry (non-shadow farthest first, then shadow farthest).
        int replaceIdx = -1;
        double worstDistSq = -1.0;
        bool worstIsShadow = true;

        for (int i = 0; i < maxCount; i++) {
          final existingShadow = out[i].castShadow;
          final existingDistSq = _lightDistSqScratch[i];
          if (!existingShadow && (worstIsShadow || existingDistSq > worstDistSq)) {
            worstIsShadow = false;
            worstDistSq = existingDistSq;
            replaceIdx = i;
          } else if (light.castShadow && existingShadow && worstIsShadow && existingDistSq > worstDistSq) {
            worstDistSq = existingDistSq;
            replaceIdx = i;
          }
        }

        if (replaceIdx != -1 && (light.castShadow && worstIsShadow == false || distSq < worstDistSq)) {
          out[replaceIdx] = light;
          outIndices[replaceIdx] = idx;
          _lightDistSqScratch[replaceIdx] = distSq;
        }
      }
    }
  }

  static double _distSqPointToAabb(Vector3 p, Aabb3 aabb) {
    double distSq = 0.0;
    if (p.x < aabb.min.x) {
      final d = aabb.min.x - p.x;
      distSq += d * d;
    } else if (p.x > aabb.max.x) {
      final d = p.x - aabb.max.x;
      distSq += d * d;
    }
    if (p.y < aabb.min.y) {
      final d = aabb.min.y - p.y;
      distSq += d * d;
    } else if (p.y > aabb.max.y) {
      final d = p.y - aabb.max.y;
      distSq += d * d;
    }
    if (p.z < aabb.min.z) {
      final d = aabb.min.z - p.z;
      distSq += d * d;
    } else if (p.z > aabb.max.z) {
      final d = p.z - aabb.max.z;
      distSq += d * d;
    }
    return distSq;
  }
}
