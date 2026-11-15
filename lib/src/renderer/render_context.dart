// Macbear3D engine
import '../m3_internal.dart';

/// rendering mode: solid - triangle, wireframe - edges
enum M3FillMode { solid, wireframe }

class M3RenderContext {
  late M3Scene _scene;
  late M3Camera _viewer; // scene camera or light (light for shadow map)

  final M3InstanceBuffer instanceBuffer = M3InstanceBuffer();

  // opaque, masked, transparent
  final M3RenderQueue opaque = M3RenderQueue(); // M3AlphaMode.opaque
  final M3RenderQueue masked = M3RenderQueue(); // M3AlphaMode.mask
  final M3RenderQueue transparent = M3RenderQueue(); // M3AlphaMode.blend

  // reflection queue
  final M3RenderQueue planarReflection = M3RenderQueue();
  final M3RenderQueue reflectionProbe = M3RenderQueue();

  /// Lights whose sphere of influence intersects the camera frustum.
  /// Computed once per [prepareRenderQueue] call and shared by all render items.
  List<M3PointLight> visiblePointLights = [];
  List<M3SpotLight> visibleSpotLights = [];

  /// prepare render queue: collect renderItems for opaque, masked, transparent...
  void prepareRenderQueue(
    M3Scene scene,
    M3Camera viewer, {
    bool bOnlyOpaque = false,
    M3PlanarReflection? excludeReflection,
    Set<M3Entity>? excludeEntities,
  }) {
    // reset queues
    opaque.clear();
    masked.clear();
    transparent.clear();

    planarReflection.clear();
    reflectionProbe.clear();

    // store scene, viewer
    _scene = scene;
    _viewer = viewer;

    // --- Light frustum culling ---
    // Point lights: sphere test (center + range).
    // Spot lights: cone frustum test via lightViewer — tighter than a sphere,
    // correctly rejects narrow cones pointing away from the camera.
    // The resulting lists are shared by every render item so the culling cost
    // is paid only once per prepareRenderQueue call.
    visiblePointLights = [
      for (final light in scene.pointLights)
        if (viewer.isPointLightVisible(light)) light,
    ];
    visibleSpotLights = [
      for (final light in scene.spotLights)
        if (viewer.isSpotLightVisible(light)) light,
    ];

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
      if (excludeEntities != null && excludeEntities.contains(entity)) {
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
        // Depth for sorting (negative Z in view space is forward)
        final depth = viewPos.z;

        // Collects a sub-mesh into the appropriate queue based on its material.
        final item = M3RenderItem(entity: entity, subMesh: sub, worldMatrix: worldMat, depth: depth);
        // item.pointLights = visiblePointLights;
        // item.spotLights = visibleSpotLights;

        // 1-1. Collect for opacity / masked / transparency
        if (sub.mtr.alphaMode == M3AlphaMode.blend) {
          if (!bOnlyOpaque) {
            transparent.add(item);
          }
        } else if (sub.mtr.alphaMode == M3AlphaMode.mask) {
          masked.add(item);
        } else {
          opaque.add(item);
        }

        // 1-2. Collect for reflection
        if (sub.mtr.reflection > 0.0) {
          if (sub.mtr.planarReflection != null) {
            planarReflection.add(item); // planar mode: for mirror
          } else {
            reflectionProbe.add(item); // cubemap mode: for reflection probe
          }
        }
      }
    }
    // 2. Sort opaque and masked (Front-to-Back for Early-Z)
    opaque.sortOpaque();
    masked.sortOpaque();
    if (bOnlyOpaque) {
      return; // remark it: produce some shore effect
    }

    // 3. Sort transparent
    transparent.sortTransparent();
  }

  bool needsPlanarReflectionPass() {
    return planarReflection.items.any((item) => item.subMesh.mtr.planarReflection != null);
  }

  bool needsReflectionProbePass() {
    return reflectionProbe.items.any((item) => item.entity.getProbe() != null);
  }

  /// render all render queues: solid color pass
  void renderColorPass([M3Program? fallbackProg]) {
    final renderEngine = M3AppEngine.instance.renderEngine;
    final gl = renderEngine.gl;

    // 1. Opaque & Masked: Disable blending, enable depth writing
    gl.disable(WebGL.BLEND);
    gl.blendFunc(WebGL.ONE, WebGL.ONE);
    gl.depthMask(true);

    // (1/3) Opaque objects
    _executeQueue(opaque, defaultProg: fallbackProg);

    // (2/3) Masked objects (alpha test / cutoff)
    _executeQueue(masked, defaultProg: fallbackProg);

    // 2. Transparent objects: Enable alpha blending, disable depth writing
    if (!transparent.isEmpty) {
      gl.enable(WebGL.BLEND);
      gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);
      gl.depthMask(false);
      // (3/3) Transparent objects
      _executeQueue(transparent, defaultProg: fallbackProg);
      gl.depthMask(true);
      gl.disable(WebGL.BLEND);
    }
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
    _executeQueue(opaque, defaultProg: prog, fillMode: .wireframe, useVariant: false);

    // (2/3) Masked objects (alpha test / cutoff)
    _executeQueue(masked, defaultProg: prog, fillMode: .wireframe, useVariant: false);

    // 2. Transparent objects: Enable alpha blending, disable depth writing
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    // (3/3) Transparent objects
    _executeQueue(transparent, defaultProg: prog, fillMode: .wireframe, useVariant: false);
    gl.depthMask(true);
    gl.disable(WebGL.BLEND);
  }

  /// Depth-only pass: opaque + masked with skinning + alpha test.
  /// Used by shadow map rendering — transparent objects are intentionally excluded.
  void renderDepthPass() {
    final progManager = M3AppEngine.instance.renderEngine.programs;
    // Opaque: write depth, no blending
    _executeQueue(opaque, defaultProg: progManager.programSimple, useVariant: false);
    // Masked: same depth shader but with alpha cutoff
    final progMasked = progManager.programDepthMasked;
    if (!masked.isEmpty) {
      _executeQueue(masked, defaultProg: progMasked, useVariant: false);
    }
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
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA); // alpha blending

    final stats = renderEngine.stats;
    // (1/2) render reflection probe objects
    M3Program progProbe = progManager.programSkyboxReflect;
    final options = renderEngine.options;
    if (!options.shader.ibl) {
      _executeQueue(reflectionProbe, defaultProg: progProbe, useVariant: false); // reflection cubemap
      stats.reflection += reflectionProbe.items.length;
    }

    // (2/2) render planar reflection objects
    M3Program progPlanar = progManager.programMirror;
    _executeQueue(planarReflection, defaultProg: progPlanar, useVariant: false); // planar reflection
    stats.reflection += planarReflection.items.length;

    // Restore depth state
    gl.depthMask(true);
    gl.depthFunc(WebGL.LEQUAL);
    gl.disable(WebGL.BLEND);
  }

  /// execute queue with shader, switching among the 8 variant keys when [useVariant] is true.
  void _executeQueue(
    M3RenderQueue queue, {
    M3Program? defaultProg,
    M3FillMode fillMode = .solid,
    bool useVariant = true,
  }) {
    if (queue.isEmpty) return;

    final renderEngine = M3AppEngine.instance.renderEngine;
    final progManager = renderEngine.programs;
    final gl = renderEngine.gl;

    M3Program? currentProg;
    int currentVariantKey = -1;

    void bindProgram(M3Program prog) {
      if (currentProg == prog) return;
      currentProg = prog;
      gl.useProgram(prog.program);
      prog.applyFrameUniforms(_viewer);
      if (prog is M3ProgramLighting) {
        prog.applyFog(_scene); // fog supported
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
      final prog = defaultProg ?? progManager.programTexture;
      bindProgram(prog);
      prog.setEnvironmentMap(currentCubemap);
    }

    // Reset dynamic instance buffer and accumulate instance matrices
    instanceBuffer.reset();
    final List<int> itemOffsets = [];
    final List<int> itemCounts = [];

    for (final item in queue.items) {
      if (item.entity.isInstanced && item.entity is M3InstancedMesh) {
        final instMesh = item.entity as M3InstancedMesh;
        final count = instMesh.instanceCount;
        itemOffsets.add(instanceBuffer.appendMatricesData(instMesh.matricesData, count));
        itemCounts.add(count);
      } else {
        itemOffsets.add(instanceBuffer.appendMatrix(item.worldMatrix));
        itemCounts.add(1);
      }
    }
    instanceBuffer.upload();

    // track cull face state (default is cull face enabled)
    bool cullFaceEnabled = true;

    for (int i = 0; i < queue.items.length; i++) {
      final item = queue.items[i];
      final instOffset = itemOffsets[i];
      final instCount = itemCounts[i];

      // Switch program when variant key changes (items are pre-sorted by variantKey)
      if (useVariant) {
        if (item.variantKey != currentVariantKey || currentProg == null) {
          currentVariantKey = item.variantKey;
          final prog = progManager.getLightingProgramByVariant(currentVariantKey);
          bindProgram(prog);
          prog.setEnvironmentMap(currentCubemap);
        }
      }

      final prog = currentProg!;
      final sub = item.subMesh;
      final entity = item.entity;
      final nextCubemap = entity.getProbe()?.cubemapTexture ?? defaultCubemap;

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

      prog.setMatrices(_viewer, item.worldMatrix);
      prog.setMaterial(mtrOverride, colorOverride);
      prog.setSkinning(entity.mesh.skin);

      if (currentCubemap != nextCubemap) {
        currentCubemap = nextCubemap;
        prog.setEnvironmentMap(currentCubemap);
      }

      // Bind instance attributes with the proper buffer offset for this item

      // instanceBuffer.bindAttributes(instanceOffset: instOffset);
      sub.geom.setInstanceBuffer(instanceBuffer.bindAttributes, instanceOffset: instOffset);
      sub.geom.drawInstanced(prog, instanceCount: instCount, fillMode: fillMode);
    }

    instanceBuffer.unbindAttributes();

    // restore default cull face state
    if (!cullFaceEnabled) {
      gl.enable(WebGL.CULL_FACE);
    }
  }
}
