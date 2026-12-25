# AGENTS.md — Macbear 3D Engine

This file is the authoritative guide for AI agents (Antigravity, Copilot, Cursor, etc.) working in this codebase. **Read it in full before making any changes.**

---

## 📂 Project Overview

**Macbear 3D** (`macbear_3d`) is a lightweight, high-performance 3D rendering engine built on **Flutter** and **OpenGL ES 3.0 via ANGLE**. It provides close-to-metal GPU access with high-level scene graph abstractions for mobile, macOS, Windows, and web.

| Field | Value |
|---|---|
| Package name | `macbear_3d` (`pubspec.yaml` `0.14.2`) |
| Engine version | `macbear3d-lib v0.14.3-1221` |
| Language | Dart SDK `^3.10.0` / Flutter `>=3.44.0` |
| Rendering | OpenGL ES 3.0 via `flutter_angle ^0.4.6` |
| Physics | `rapier_physics ^0.8.0` (in `example/`, Rapier via WASM/FFI) |
| Math | `vector_math ^2.4.2` |
| Public API | `lib/macbear_3d.dart` (core), `lib/advanced.dart` (opt-in internals) |
| Entry points | `example/lib/main.dart`, `example/lib/main_all.dart`, `example/lib/main_rapier.dart` |

---

## 🗂 Repository Layout

```
lib/
├── macbear_3d.dart   # Public API entrypoint
├── advanced.dart     # Opt-in advanced / renderer-internal API entrypoint
├── builder/          # build_runner shader_builder.dart (GLSL-to-Dart generator)
└── src/
    ├── 2d/           # 2D overlay layer: rectangle, sprite, shape, text
    ├── anim/         # BVH motion capture: BvhData, BvhParser, BvhSkeleton, BvhAnimator
    ├── engine/       # M3AppEngine (singleton), M3RenderOptions, M3ResourceManager, M3Resources
    ├── geom/         # Procedural geometry builders (M3Geom, M3GltfGeom, M3ObjGeom)
    │   ├── debug/    # Debug helpers: M3DebugAxisGeom, M3DebugSphereGeom
    │   ├── primitive/ # Box, Capsule, Cylinder, Ellipsoid, Line, Octahedral, Plane, Pyramid, Sphere, Torus
    │   ├── terrain/  # M3HeightField, M3TerrainGeom, M3TerrainLod, M3TiledTerrain
    │   └── text/     # 3D text: TTF parser (TTF + CFF + cmap), ear-clipping triangulation
    ├── gltf/         # glTF 2.0 / GLB loader: document, accessor, animation, material, mesh, node
    ├── input/        # InputController, M3TouchManager, M3KeyboardManager
    ├── light/        # M3Light base, M3DirectionalLight, M3PointLight, M3SpotLight
    ├── mesh/         # M3Mesh, M3SubMesh, M3Skin, M3Animator, M3InstancedMesh, OBJ loader
    ├── physics/      # M3PhysicsEngine interface, M3PhysicsSystem, colliders, rigid bodies
    ├── program/      # M3ProgramManager (lazy compilation) & GLSL program wrappers
    │   └── shader/   # Mixin shaders: fog, lighting, material, shadow, water
    ├── reflection/   # M3PlanarReflection, M3ReflectionProbe
    ├── renderer/     # M3RenderEngine, M3RenderContext, M3RenderQueue, M3Framebuffer, M3ShadowMap, M3InstanceBuffer
    │   └── passes/   # M3ScenePass, M3BloomPass, M3DofPass, M3PostProcess
    ├── scene/        # M3Scene, M3Entity, M3Camera, M3Node, M3Projection, M3Fog, M3Skybox, M3Water
    ├── shaders/      # GLSL source files (*.es3.vert / *.es3.frag / *.es3.glsl)
    │   ├── glsl/     # Shared GLSL includes: FogFS, LightFS, PixelFS, ShadowFS/VS, SkinningVS, SurfaceGeometry
    │   └── post/     # Post-process shaders: Blur, BrightPass, Composite, Dof, FXAA, Fullscreen, SceneDepth, Tonemap
    ├── shaders_gen/  # ⚠️ GENERATED — do not edit (build_runner output of *.g.dart bridges)
    ├── texture/      # M3Material, M3Texture, M3ExternalTexture, M3TextTexture, KtxInfo
    ├── util/         # Utility helpers, logging, noise, pixel diff, platform/ (PlatformInfo, M3AngleNative)
    ├── video_bridge/ # Native/Web video texture bridge plugin (M3VideoBridgePlugin)
    ├── widgets/      # M3View (Flutter widget that owns the ANGLE surface)
    └── m3_internal.dart # Barrel import for all engine-internal symbols

example/              # Standalone Flutter example package
├── lib/
│   ├── demos/        # 00_starter … 14_gltf_download standalone demo scenes + gltf_models_data.dart
│   ├── rapier/       # Physics demo scenes (Rapier engine)
│   ├── widgets/      # UI control widgets (shader, fog, post-process, helper, tutorial)
│   ├── main.dart
│   ├── main_all.dart # All-in-one launcher (recommended entry point)
│   └── main_rapier.dart
├── assets/           # Example textures, models (.obj, .glb, .glTF), cubemaps, fonts
└── web/              # Web-specific JS/WASM bridges (gles_bindings.js, rapier.js, rapier_ffi.wasm)

assets/               # Package-level assets (fonts)
doc/wiki/             # Architecture wiki (Core-Architecture, Rendering-Pipeline, …)
test/                 # Unit tests (flutter test)
```

---

## ⚙️ Build & Run Commands

```bash
# Install dependencies
flutter pub get

# Generate GLSL-to-Dart bridge code (REQUIRED after any shader edit)
dart run build_runner build

# Run the all-in-one demo (recommended)
cd example && flutter run lib/main_all.dart

# Run a specific demo
cd example && flutter run lib/main.dart

# Run unit tests
flutter test
flutter test test/terrain_lod_test.dart   # single file

# Format code (required before commits; analysis_options.yaml sets page_width: 120 or pass -l 120)
dart format -l 120 .

# Static analysis (must be warning-free)
flutter analyze

# Generate UML class diagram
dart pub global run dcdg -s lib/src -o uml/src.puml
```

> [!IMPORTANT]
> **Always run `dart run build_runner build` after editing any file in `lib/src/shaders/`.** The build runner generates type-safe Dart wrapper classes in `lib/src/shaders_gen/`; skipping this step causes runtime shader-load failures.

---

## 🏗 Core Architecture

### Frame Lifecycle (in order)

```
Flutter Ticker fires
  │
  ├─ 1. Input events processed (M3TouchManager, M3KeyboardManager)
  ├─ 2. Shader variant hot-reload check (M3ProgramManager.checkUpdate)
  ├─ 3. activeScene.update(delta × timeScale)   ← user logic
  │
  ├─ 4. PRE-RENDER
  │     ├─ attachAllProgramsLights(scene)        ← upload light uniforms to all M3ProgramLighting
  │     ├─ renderShadowMap(scene)                ← depth-only pass, CSM atlas
  │     ├─ mainContext.prepareRenderQueue(scene) ← frustum cull → build opaque/masked/transparent/reflection queues
  │     ├─ [conditional] probe.captureProbe()    ← reflection cubemap capture
  │     ├─ [conditional] planarReflection.capture() ← mirror capture
  │     └─ [conditional] water.captureWater()
  │
  ├─ 5. MAIN RENDER (M3ScenePass.render)
  │     ├─ renderColorPass:  Opaque → Masked → Transparent
  │     └─ renderReflectionPass: ReflectionProbe → PlanarReflection
  │
  ├─ 6. POST-PROCESSING CHAIN (M3ScenePass)
  │     [useDof] DOF → [useBloom] BrightPass → Blur → Composite → Tonemapping → [useFxaa] FXAA → Main FBO
  │
  ├─ 7. render2D() — 2D overlay (sprites, text, debug UI)
  │
  └─ 8. gl.flush() → signalNewFrameAvailable()  ← Flutter presents frame
```

### Key Classes

| Class | File | Responsibility |
|---|---|---|
| `M3AppEngine` | `src/engine/app_engine.dart` | Singleton. Init, main loop, transactional scene switching, input routing, `timeScale` |
| `M3RenderEngine` | `src/renderer/render_engine.dart` | OpenGL ES state, all render sub-passes, viewport, stats, program manager |
| `M3ProgramManager` | `src/program/program_manager.dart` | Lazy-compiles and hot-reloads shader programs; `getLightingProgramByVariant(key)` |
| `M3RenderContext` | `src/renderer/render_context.dart` | Frustum culling, render queue categorisation, batch execution |
| `M3RenderQueue` / `M3RenderBatch` | `src/renderer/render_queue.dart` | Auto-batching by geometry + material + shader variant key; far-to-near transparent sort |
| `M3Scene` | `src/scene/scene.dart` | Abstract base: `camera`, `dirLight`, `entities`, `ambient`, `water`, `skybox`, `update()`/`load()` hooks |
| `M3Entity` | `src/scene/entity.dart` | Scene-graph node with `M3Mesh`, world `Transform`, `color: Vector4`, `isInstanced` |
| `M3InstancedMesh` | `src/mesh/instanced_mesh.dart` | GPU instancing entity; packs 3×4 affine matrix + RGBA color per instance |
| `M3Mesh` / `M3SubMesh` | `src/mesh/mesh.dart` | Geometry + material container; `M3Skin` for skeletal data (`M3Animator` in `src/mesh/animator.dart`) |
| `M3Material` | `src/texture/material.dart` | PBR properties, textures, alpha mode, reflection cubemap, `doubleSided` |
| `M3Program` | `src/program/program.dart` | Base shader program; uniform/attrib locations; `uniformParamPBR` (vec4: metallic, roughness, mip, AO) |
| `M3ProgramLighting` | `src/program/program_lighting.dart` | Extends `M3ProgramEye`; mixes in `M3LightingShader`, `M3MaterialShader`, `M3FogShader` |
| `M3InstanceBuffer` | `src/renderer/instance_buffer.dart` | Stream-uploads per-instance 3×4 matrices + colors to attrib locations 7–10; `single` shared buffer |
| `M3RenderOptions` | `src/engine/render_options.dart` | Runtime render toggles: shadow, normalmap, occlusion, planar reflection, bloom, DOF, tonemap, FXAA |
| `M3ShaderOptions` | `src/engine/render_options.dart` | GLSL compilation flags: perPixel, pbr, ibl, fog, pcf, csmCount, pointLights, spotLights |
| `M3RenderStats` | `src/engine/render_options.dart` | Frame stats: entities, submeshes, triangles, draw calls, light counts |

---

## 🎨 Shader Conventions

### File Locations
- Source: `lib/src/shaders/` as `*.es3.vert` / `*.es3.frag` / `*.es3.glsl`
- Post-process: `lib/src/shaders/post/`
- Shared includes: `lib/src/shaders/glsl/`
- Generated bridges: `lib/src/shaders_gen/` — **never hand-edit these**

### Vertex Attribute Layout (fixed — do not change without updating ALL shaders + engine)

| Location | Name | Type | Description |
|---|---|---|---|
| 0 | `inVertex` | vec3 | Position |
| 1 | `inColor` | vec4 | Vertex color |
| 2 | `inNormal` | vec3 | Normal |
| 3 | `inTexCoord` | vec2 | UV |
| 4 | `inBoneIndex` | uvec4 | Bone indices (skinning, bound via `vertexAttribIPointer`) |
| 5 | `inBoneWeight` | vec4 | Bone weights (skinning) |
| 6 | `inTangent` | vec4 | Tangent (w = handedness) |
| 7 | `instModelRow0` | vec4 | Instance matrix row 0 |
| 8 | `instModelRow1` | vec4 | Instance matrix row 1 |
| 9 | `instModelRow2` | vec4 | Instance matrix row 2 |
| 10 | `instColor` | vec4 | Instance vertex color |

### Texture Slot Assignments (fixed)

| Slot | Mesh usage | Water usage |
|---|---|---|
| 0 | Diffuse / baseColor | Water reflection map |
| 1 | Normal map | Water normal map |
| 2 | Cubemap (environment / skybox) | Water refraction map |
| 3 | Directional shadow map | Directional shadow map |
| 4 | Spot light shadow map | Spot light shadow map |
| 5 | ORM map (Occlusion-Roughness-Metallic) | — |
| 6 | Emissive map | — |
| 7 | — | Water scene depth (edge foam + soft refraction) |

### Key Shader Rules
- **Multi-pass invariance**: Always add `invariant gl_Position;` in vertex shaders used across multiple passes (depth pre-pass, reflection probes, CSM) to prevent Z-fighting.
- **Lighting entry point**: Core lighting is `ShadeLitFactor(diffuse, geo, litFactor)` — do **not** introduce `ShadeLit`/`ShadeUnlit` wrappers or `mix(ShadeUnlit, ShadeLit, ...)` patterns.
- **No UBOs**: WebGL 2 / Dart web UBO support is unreliable — always use plain fragment-shader uniforms instead.
- **Shader variant key**: `M3ProgramManager.getLightingProgramByVariant(key)` selects the right program from 8 compiled variants (shadow × normalmap × alpha-test).
- Check the relevant `M3Program` subclass **before** adding a new sampler — texture slots are fixed.

### GLSL Compile-time Defines

| Define | Effect |
|---|---|
| `ENABLE_PBR` | Activate PBR metallic/roughness path |
| `ENABLE_IBL` | Image-based lighting (requires PBR) |
| `ENABLE_PIXEL_LIGHTING` | Per-pixel Phong/PBR (vs. per-vertex) |
| `ENABLE_NORMALMAP` | TBN normal map sampling |
| `ENABLE_ALPHA_TEST` | Alpha cutoff / masked transparency |
| `ENABLE_FOG` | Atmospheric fog (hybrid lit fog) |
| `ENABLE_POINT_LIGHTS` | Point light evaluation in FS |
| `ENABLE_SPOT_LIGHTS` | Spot light evaluation in FS |
| `ENABLE_SHADOW_MAP` | Single shadow map (CSM=0) |
| `ENABLE_SHADOW_CSM_VS` / `_FS` | Cascaded shadow map (VS or FS cascade selection) |
| `ENABLE_SPOT_SHADOW` | Spot light shadow map |
| `ENABLE_PCF` / `_3x3` / `_5x5` | Shadow PCF quality (4-tap / 9-tap / 25-tap) |
| `ENABLE_WATER_SPECULAR` | Water specular highlight |
| `ENABLE_CARTOON` | Cartoon cel-shading |

---

## 🏎 Rendering Features

### Post-Processing Chain (HDR pipeline)
```
Scene → HDR FBO (R11F_G11F_B10F)
  → [useDof] DOF pass (Vogel disk CoC blur, 16-sample)
  → [useBloom] BrightPass (threshold + soft-knee) → Blur (9-tap separable Gaussian) → Composite (additive bloom + tonemap + exposure)
  → [else] Fullscreen (tonemap + exposure)
  → Tonemapping: None | Reinhard | ACES | Filmic | Grayscale | KHR PBR Neutral
  → [useFxaa] FXAA 3.11 Quality
  → LDR output to main framebuffer
```

### Cascaded Shadow Maps (CSM)
- Up to 4 cascades packed into a single atlas
- PCF modes: 0 = hard, 1 = 4-tap rotated, 2 = 3×3 (9-tap), 3 = 5×5 (25-tap)
- `sampler2DShadow` + `COMPARE_REF_TO_TEXTURE` for hardware-accelerated depth compare
- Cascade selection can run in VS or FS (`csmOnFS` flag)

### GPU Instancing
- `M3InstanceBuffer`: stream-uploads 3×4 affine matrix (12 floats) + RGBA color (4 floats) = 16 floats/instance
- `M3InstancedMesh`: single-entity batch (pre-packed matrices)
- `M3RenderBatch` / `buildBatches()`: auto-batches multiple `M3Entity` items sharing the same geometry + material + variant key
- All queues (opaque, masked, transparent) draw via `drawInstanced` — no special `ENABLE_INSTANCING` define needed

### Reflections
- **Planar (mirror/water)**: `M3PlanarReflection` captures above/below water plane; `M3ProgramMirror` blends with `DEPTH_EQUAL` + alpha blend
- **Reflection probe**: per-cubemap capture; `M3ProgramSkyboxReflect` renders in a 2nd pass with `DEPTH_EQUAL`
- Both are skipped if their queues are empty (dynamic pass culling)

### Lighting
- **Directional**: 1 per scene, with CSM shadow, feeds `ShadeLitFactor`
- **Point lights**: sphere frustum culling per frame; packed as 2× vec4 (posRange + colorShadow)
- **Spot lights**: cone frustum culling via 8-corner separation test + sphere pre-reject
- Light uniforms uploaded once per frame to all `M3ProgramLighting` instances via `attachAllProgramsLights`
- `M3Scene.ambient: Vector3` — per-scene ambient (not static)

### Skeletal Animation
- glTF 2.0 skin: `M3Skin` (bone matrices + inverse bind matrices + joint nodes)
- BVH motion capture: `BvhData`, `BvhParser`, `BvhAnimator` (looping, interpolated)
- glTF node animations via `M3Animator` (channel-based, cross-fade capable)
- Bone matrices passed as `BoneMatrixArray` uniform (plain uniforms, not UBO); `MAX_BONES` (`32`, `48`, or `64`) is dynamically selected from the device's `MAX_VERTEX_UNIFORM_VECTORS` budget, and `inBoneIndex` (`uvec4`) is clamped to `BoneCount - 1` in `SkinningVS.es3.glsl`

---

## 🧩 Key Enums & Constants

```dart
// Alpha / transparency modes
enum M3AlphaMode { opaque, mask, blend }

// Reflection type
enum M3ReflectionType { none, planar, cubemap }

// Tonemapping
enum M3TonemapMode { none, reinhard, aces, filmic, grayscale, khrPbrNeutral }

// Debug helpers overlay
enum M3HelperType { none, entity, subMesh, both }

// Fill mode
enum M3FillMode { solid, wireframe }
```

---

## 🧪 Testing

Tests are in `test/`. Run with `flutter test`.

```bash
flutter test                              # all tests
flutter test test/terrain_lod_test.dart  # single file
```

No widget tests exist; tests focus on geometry, physics, and render option correctness. When adding a feature, add a unit test where logic is pure (no GL context required).

---

## ✅ Code Style & Conventions

- Follow the [Dart Style Guide](https://dart.dev/guides/language/effective-dart/style).
- Run `dart format -l 120 .` and `flutter analyze` before every commit; **zero warnings required**. Line length is 120.
- The `analysis_options.yaml` enables `public_member_api_docs` and excludes `lib/builder/**`, `lib/example/**`, `lib/src/shaders/**`, `build/**`, and platform folders (`android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/`); never add `// ignore` to suppress warnings in `lib/src/`.
- **Public API boundary**: Export stable user-facing symbols from `lib/macbear_3d.dart`; keep renderer internals (framebuffers, render queue/targets, passes, program manager, uniform/instance buffers) in `lib/advanced.dart` and `lib/src/m3_internal.dart`.
- **Class naming**: engine classes use the `M3` prefix (`M3Mesh`, `M3Scene`, …). Demo scenes use `PascalCase_NN` (e.g., `CubeScene_01`).
- **No `subMeshes[0].mtr` direct access** — always use `M3Mesh.material` getter/setter.
- **No nullable `M3Program` fallback** — pass `prog` as a required positional argument; remove any `defaultProg?` / `fallbackProg?` patterns if encountered.
- **No `static` fields on `M3Light` or `M3Scene`** for per-scene state — use instance fields (e.g., `M3Scene.ambient`).
- Prefer `Vector3.zero()` / `Vector3.all(v)` constructors over `Vector3(0, 0, 0)` literals.
- `M3AppEngine.instance` is the singleton; never create a second instance.
- **Commit on request**: When the user explicitly requests to commit code (e.g. "commit code"), proceed with staging, crafting a clear commit message, and committing directly without prompting for additional confirmation or asking step-by-step. Do not auto-commit on normal code modifications unless requested.

---

## 🔧 Active Work (TODO)

Key open items (P1–P4 priority levels):

| Priority | Item |
|---|---|
| P1 | Point / spot light FS uniforms — 32 lights total, max 8 active per draw |
| P1 | Bone matrix VBO + `vertexAttribDivisor` (replace plain uniforms for web compat) |
| P1 | `M3PointLightManager` dirty-flag sort cache (currently spread + sort every frame) |
| P2 | Reverse-Z + clip control (`EXT_clip_control`) for large-scene depth precision |
| P3 | Point light cubemap shadows (6 draw calls per light, ES 3.0 no geometry shader) |
| P3 | Mesh LOD for non-terrain glTF models |
| P3 | Particle system (unlit + blend pass) |
| P4 | CPU ray-vs-AABB scene picking (no physics dependency) |
| P4 | Texture format auto-negotiation (ASTC → ETC2 → uncompressed) |
| P4 | GPU timer query / per-pass profiling overlay |
| P4 | glTF `KHR_lights_punctual` import |

---

## 🚫 Do Not

| Rule | Reason |
|---|---|
| **Do not edit generated shader bridge files** (`lib/src/shaders_gen/*.g.dart` or any file beginning with `// GENERATED`) | Re-generated by `build_runner`; edits will be overwritten |
| **Do not introduce UBOs (Uniform Buffer Objects)** | WebGL 2 / Dart web support is unreliable; use plain FS uniforms |
| **Do not add `static` fields to `M3Light` or `M3Scene`** for per-scene state | Use instance fields (`M3Scene.ambient`) |
| **Do not bypass `M3RenderContext`** queue system to issue raw `gl.drawElements` | Breaks batching, stats, culling and render order |
| **Do not remove `signalNewFrameAvailable()`** at the end of `_render()` | Flutter won't present the frame |
| **Do not access `subMeshes[0].mtr` directly** | Use `M3Mesh.material` getter/setter |
| **Do not introduce `ShadeLit`/`ShadeUnlit` wrappers** in shaders | Use `ShadeLitFactor(diffuse, geo, litFactor)` exclusively |
| **Do not use `invariant gl_Position;` only in one pass shader** | Must be in ALL vertex shaders of multi-pass rendering |
| **Do not auto-commit without user instruction** | Only run `git commit` when explicitly instructed by the user (e.g. "commit code"); when requested, stage and commit directly without extra prompts |

---

## 📖 Further Reading

| Document | Location |
|---|---|
| Core Architecture | [`doc/wiki/Core-Architecture.md`](doc/wiki/Core-Architecture.md) |
| Rendering Pipeline | [`doc/wiki/Rendering-Pipeline.md`](doc/wiki/Rendering-Pipeline.md) |
| Getting Started | [`doc/wiki/Getting-Started.md`](doc/wiki/Getting-Started.md) |
| Geometry & Meshes | [`doc/wiki/Geometry-and-Meshes.md`](doc/wiki/Geometry-and-Meshes.md) |
| Physics & Animation | [`doc/wiki/Physics-and-Animation.md`](doc/wiki/Physics-and-Animation.md) |
| Input & Interactions | [`doc/wiki/Input-and-Interactions.md`](doc/wiki/Input-and-Interactions.md) |
| Changelog | [`CHANGELOG.md`](CHANGELOG.md) / [`CHANGELOG_zh.md`](CHANGELOG_zh.md) |
