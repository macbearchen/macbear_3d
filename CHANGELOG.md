[English](CHANGELOG.md) | [繁體中文](CHANGELOG_zh.md)

## 0.15.0
#### 2027-01-02
* Add:
  * **glTF Screen-Space Transmission, Volume & IOR (`KHR_materials_transmission`, `KHR_materials_ior`, `KHR_materials_volume`)**: Added mipmapped `RGBA16F` `sceneColor` render target (`M3Framebuffer.blitColorTo`) for post-opaque scene snapshots, screen-space refraction with roughness-based mip sampling, Fresnel F0 from IOR, Beer-Lambert volume attenuation (`thickness` scaled by `vModelScale`, `attenuationDistance`, `attenuationColor`), dedicated transmission pass (`queueTransmission`), and `M3RenderOptions.useTransmission` toggle.
  * **glTF Sheen (`KHR_materials_sheen`)**: Added `sheenColorFactor`, `sheenColorTexture` (sRGB), `sheenRoughnessFactor`, and `sheenRoughnessTexture` parsing in `GltfMaterial` / `M3Material`, bound to `SamplerSheenColor` (slot 10), `SamplerSheenRoughness` (slot 11), and `uParamSheen`, with Charlie NDF, Ashikhmin visibility, directional albedo scaling, and IBL sheen in `PixelFS.es3.glsl`.
  * **glTF Unlit (`KHR_materials_unlit`)**: Added `TexturedUnlit.es3.vert` / `TexturedUnlit.es3.frag` shaders, `M3ShaderVariantBits.enableUnlit`, and per-item light skipping for unlit sub-meshes.
  * **glTF Texture Transform & Punctual Lights (`KHR_texture_transform`, `KHR_lights_punctual`)**: Added UV offset/rotation/scale (`uTexMatrix`) and multi-`TEXCOORD_n` accessor support, plus punctual directional/point/spot light parsing into `M3Mesh.lights` (`M3GltfLight`).
  * **Per-Item & Per-Instance Light Culling (32 Scene / 8+8 Per-Item)**: Expanded scene light budget to 32 point lights + 32 spot lights; packed 8 point + 8 spot 8-bit light indices per instance (`instPointSpotIndex`, 80-byte stride in `M3InstanceBuffer`) and enabled `ENABLE_INSTANCED_LIGHTS` in `LightFS.es3.glsl` to preserve draw-call batching.
  * **OBJ `mtllib` / `usemtl` Multi-Material Support**: Added `.mtl` material library parsing and `usemtl` sub-mesh grouping, negative vertex/normal/UV indices, ear-clipping polygon triangulation, and computed normals/tangents.
  * **KTX1 / KTX2 Cubemap Support**: Added cubemap loading for KTX1/KTX2 textures and descriptive errors for unsupported array/3D textures.
  * **API & Tooling**: Added `lib/advanced.dart` opt-in internals entrypoint, `M3View` `scene` / `onReady` parameters, `M3Mesh.fromText`, `M3AppEngine.capturePixels()` + pixel diff for golden-image tests, `AGENTS.md`, and CI workflow.

* Fix:
  * **Lazy GL Initialization & Disposal**: Deferred GL buffer/texture/target/program uploads until first use (`M3Geom`, `M3Texture`, `M3RenderTarget`, `M3ProgramManager`, lazy wireframe indices), attached scene lights on lazy program compile, bound lazy texture before `texStorage2D` in `fromKtx`, and called `super.dispose()` in `M3AppEngine.dispose()` (resettable lifecycle).
  * **glTF & Accessor Fixes**: Fixed `MAT2`/`MAT3` column padding in `GltfAccessor`, per-submesh skins and scene selection, and KTX2 header parsing (uploading all mip levels).
  * **Scene & Camera Stability**: Made `M3AppEngine.setScene()` transactional (freeing only pre-load probes on swap), cloned meshes per `M3Entity` by default, returned copies from transform getters, unified `M3Camera` derived-state sync, and recomputed CSM splits when clamped `csmCount` is unchanged.
  * **Renderer, Textures & Platform**: Added framebuffer format fallback, threw on shader compile/link failure, normalized sub-byte/16-bit/paletted images to RGBA8 via `M3Texture.toRgba8Image`, aligned CocoaPods deployment floors with SwiftPM (iOS 13, macOS 10.15), and respected `useAngle` override while keeping EGL lib open.

* Optimize / Refactor:
  * **Unified Water Refraction**: Replaced the dedicated water refraction planar FBO pass with the shared post-opaque `sceneColor` snapshot and depth guard in `Water.es3.frag` / `M3Water`.
  * **API & Demo Updates**: Curated public exports in `lib/macbear_3d.dart`, removed unused `skin` parameter from `M3Mesh` constructor, updated `08_text_3d.dart` (`M3TiledPlaneMesh`) and `14_gltf_download.dart` (auto-play first animation, error styling, bounds fallback).
  * **Dependencies**: Bumped `flutter_angle` to `^0.4.6` in `pubspec.yaml` and `rapier_physics` to `^0.8.0` in `example/pubspec.yaml`.

## 0.14.2
#### 2026-12-19
* Add:
  * **Dynamic `MAX_BONES` Selection**: Auto-selects `MAX_BONES` (`32`, `48`, or `64`, default `32`) from the device's `MAX_VERTEX_UNIFORM_VECTORS` budget in `M3ProgramManager` / `M3Program`.
  * **Unit Test Suite**: Added unit tests for glTF accessor parsing (`gltf_accessor_test.dart`), GLB container validation (`glb_container_test.dart`), unsupported `extensionsRequired` gate (`gltf_extensions_required_test.dart`), transparent render queue sorting (`render_queue_transparent_test.dart`), animation cross-fade blending (`animator_cross_fade_test.dart`), CSM light count (`csm_count_test.dart`), `MAX_BONES` selection (`max_bones_test.dart`), and platform info (`platform_info_test.dart`).
  * **glTF Sample Assets Demo Expansion**: Added prev/next navigation buttons in `14_gltf_download.dart` and included all 157 models from `glTF-Sample-Assets` in `gltf_models_data.dart`.
  * **macOS Privacy Manifest & SwiftPM Readiness**: Bundled `PrivacyInfo.xcprivacy` as a resource in `macos/macbear_3d/Package.swift` and removed committed `.swiftpm` user data.

* Fix:
  * **Full glTF Accessor & GLB Container Support**: Rewrote `GltfAccessor` to support `byteStride`, normalized integer attributes, `sparse` accessors, `bufferView.byteOffset`, and multi-buffer documents; added `GlbContainer` validation, buffer/image URI resolution, and fast-fail gating on unsupported `extensionsRequired`.
  * **Transparent Object Sorting**: Sorted transparent items far-to-near in `M3RenderQueue` (`M3RenderContext`, `M3Material`) for accurate alpha blending.
  * **Skeletal Animation Cross-Fading & Skinning Safety**: Sampled both clips into scratch poses when cross-fading in `M3Animator`; clamped skinning bone indices in `SkinningVS.es3.glsl` and guarded null `_dirLight` and CSM cascade slots in `M3Program` / `M3ProgramShadowCSM`.
  * **GL State & Framebuffer Restoration**: Explicitly configured GL state at post-process pass entry and restored scene defaults (`depthMask`, `DEPTH_TEST`, `CULL_FACE`, `BLEND`) after `sceneDepth` and clear; rebound main framebuffer when post-processing is off.
  * **Platform Info Initialization**: Cached the WebGL probe context in `platform_info_web.dart` and lazily resolved `glGetIntegerv` in `platform_info_native.dart`.

* Optimize / Refactor:
  * **Post-Processing Pipeline Cleanup**: Removed the `usePostProcess` option from `M3RenderOptions`, `M3ScenePass`, and `M3PostProcessControlWidget`.
  * **Dependencies & CI**: Bumped `flutter_angle` to `^0.4.5` in `pubspec.yaml` and `rapier_physics` to `^0.7.0` in `example/pubspec.yaml`; restricted web example deployment (`.github/workflows/deploy_web.yml`) to version tags.

## 0.14.1
#### 2026-12-10
* Add:
  * **Anisotropic Texture Filtering (`EXT_texture_filter_anisotropic`)**: Enabled `EXT_texture_filter_anisotropic` on WebGL and applied `TEXTURE_MAX_ANISOTROPY_EXT` (`M3RenderEngine.anisotropy = 4.0`) for mipmapped 2D textures in `M3Texture`.
  * **Bloom Intensity Control**: Added `bloomIntensity` (default `0.8`) to `M3RenderOptions` for fine-tuning bloom strength.
  * **Terrain Wireframe LOD Coloring**: Added `M3TerrainTileGeom.lodColor` and per-LOD wireframe coloring in `M3RenderContext` and `M3TerrainTileGeom.draw()`.
  * **glTF Primitive Naming**: Added `name` field to `GltfPrimitive` (deriving indexed primitive names from `GltfMesh`) and optional `name` parameter in `M3GltfGeom.fromPrimitive`.
  * **Native ANGLE FFI Helper (`M3AngleNative`)**: Added `M3AngleNative` in `platform_info_native.dart` and `platform_info_web.dart` for `getUniformBlockIndex`, `vertexAttribIPointer`, and `vertexAttribI4ui` (removing `PlatformInfo.getUniformBlockIndexDirect()`).
  * **Scene Loading Guard & Naming (`M3AppEngine`, `M3Scene`)**: Added `isLoadingScene` re-entrancy guard, `isPaused` getter, and `resizeCameraViewport()` in `M3AppEngine`, plus `M3Scene.name` (defaulting to `runtimeType.toString()`).

* Fix:
  * **Integer Skinning Attribute Binding**: Changed `inBoneIndex` in `SkinningVS.es3.glsl` from `mediump vec4` to `mediump uvec4` (cast directly to `ivec4`) and bound integer bone indices via `vertexAttribIPointer` (WebGL 2 / `M3AngleNative`).
  * **VAO State Leakage & Conditional Skinning Allocation**: Bound `_nullVao` after VAO creation and rendering in `M3Geom` to prevent VAO state leakage; added `withSkinning` parameter to `M3Geom._init()` so joint/weight buffers are allocated only when needed (`M3GltfGeom`), and released `_joints` / `_weights` in `dispose()`.
  * **Resource Disposal**: Disposed `unitCylinder` in `M3Resources.dispose()`, `water` in `M3Scene.dispose()`, `M3InstanceBuffer.single` in `M3RenderEngine.dispose()`, and cleared `_sharedFaceIndices` / `_sharedEdgeIndices` in `M3TiledTerrain.dispose()`.
  * **Scene Switching Pause State**: Preserved pause state across `M3AppEngine.setScene()` so paused scenes do not unexpectedly resume after switching.

* Optimize / Refactor:
  * **Post-Processing Pipeline Streamlining**: Removed `M3CompositePass` (`composite_pass.dart`), `M3FxaaPass` (`fxaa_pass.dart`), and unused `composite` / `fxaa` render targets; `M3ScenePass` now dispatches `M3PostProcess.drawComposite()` and `M3PostProcess.drawFxaa()` directly with `DEPTH_TEST`, `CULL_FACE`, and `BLEND` disabled.
  * **Framebuffer & Background Clear Unification**: Added `M3AppEngine.bindMainFramebuffer()` (removing `M3RenderEngine.bindDefaultFramebuffer()`) and wrapped `M3RenderEngine.clearBackground()` with `colorMask` protection.
  * **Shared Tonemap Uniforms & Program Cleanup**: Moved `uTonemapMode` and `uExposure` uniforms into shared `Tonemap.es3.glsl` (removing duplicates from `Composite.es3.frag` and `Fullscreen.es3.frag`); removed unused `mMatrixInv` from `M3Program.setMatrices()` and `color` from `M3MaterialShader.setMaterialShader()`.
  * **Single-Instance Draw Unification**: Added `M3InstanceBuffer.single` and required `worldMatrix` in `M3Geom.draw()`.
  * **Example & Web Physics Updates**: Repositioned FPS overlay in `render2D()` with a magenta tier (`15 < fps <= 30`), gated DOF/FXAA/Bloom/Tonemap controls under `usePostProcess` in `M3PostProcessControlWidget`, moved planar reflection toggle to `M3ShaderControlWidget`, updated `06_terrain.dart`, and updated `example/web/rapier.js` & `rapier_ffi.wasm`.

## 0.14.0
#### 2026-11-27
* Add:
  * **GPU Instanced Rendering (`M3InstancedMesh`)**: Hardware instanced rendering using `glDrawElementsInstanced` / `drawArraysInstanced`. Supports tens of thousands of instances in a single draw call with per-instance dynamic transformation matrix updates and world bounding volume calculations computed across all instances.
  * **Dynamic Instance Buffer (`M3InstanceBuffer`)**: Unified dynamic GPU instance buffer streaming packed 3x4 affine transform matrices (`instModelRow0..2`, locations 7–9) and per-instance RGBA vertex color (`instColor`, location 10) in a 16-float stride layout.
  * **Automatic Draw Call Batching (`M3RenderBatch`)**: Automatic instancing batching in `M3RenderQueue` for scene items sharing identical geometry, material, and shader variant key, with `batchDrawCalls` metric tracked in `M3RenderStats`.
  * **Per-Instance Color Support**: Added `setColorAt`, `getColorAt`, and `colorsData` to `M3InstancedMesh`, allowing individual instance tinting without rebinding material uniforms.
  * **Vertex Array Object (VAO) Management**: Full VAO lifecycle management in `M3Geom` (`_setupVAO`, `_bindVertexAttributes`, `_unbindVertexAttributes`) and standardized attribute locations across all shaders, dramatically minimizing per-frame state changes.
  * **Uniform Buffer Object (UBO) Foundations (`M3UniformBuffer`)**: Foundations for uniform buffer objects with uniform block lookup and binding support across native FFI/EGL and WebGL 2.0.
  * **Streaming Model Download with Progress**: Added `M3DownloadProgressCallback` to `M3ResourceManager` and `GltfLoader` with chunked HTTP streaming and real-time received/total download tracking.
  * **Skeletal Animation Bind-Pose CrossFade**: Added bind pose caching and idle transitions in `M3Animator.crossFade` when animation index < 0, smoothly blending back to rest pose with spherical linear interpolation (`_slerp`).
  * **Simple Lighting Shader (`SimpleLighting.es3.frag/.vert`)**: Dedicated Gouraud-shaded untextured geometry shader program and generated Dart wrapper classes.
  * **Instancing & glTF Download Demos**: Added Demo 13 (`13_instancing.dart`, 10k animated cubes) and Demo 14 (`14_gltf_download.dart` with curated `gltf_models_data.dart` catalog).

* Optimize / Refactor:
  * **Synchronous Texture Loading (`package:image`)**: Migrated texture image loading and decoding from `ui.decodeImageFromList` to `package:image` (`img.decodeImage`), eliminating UI thread async gaps during GPU uploads. Added `M3Texture.fromPackageImages`, `updateFromPackageImage`, and direct RGBA buffer decoding in `createWoodTexture`.
  * **World-Space Lighting Pipeline**: Migrated vertex and fragment lighting calculations from object space to world space (`vWorldPos`, `vWorldNormal`, `uEyePos`). Removed `uInvObjScale` uniform dependency across shaders and Dart program wrappers.
  * **Water Shader & Foam Optimization**: Precomputed depth constants (z = near*far, w = far-near) in `CameraNearFar` uniform for depth linearization in `Water.es3.frag`, improved wave normal calculation, and refined shoreline foam lighting blend.
  * **Material Shader Mixin (`M3MaterialShader`)**: Extracted common PBR and material uniform handling into reusable shader mixin.
  * **Render Context & Canvas Viewport**: Exposed `viewport` getter in `M3RenderContext` and `renderEngine` for canvas dimension queries, and added `colorMask` protection in `M3AppEngine._render`.
  * **Geom Drawing API Cleanup**: Simplified `M3Geom.draw` and `drawInstanced` API, and renamed `M3Geom.numIndices` to `indexCount`.
  * **Dependencies**: Upgraded `rapier_physics` dependency to `^0.6.1`.

## 0.13.0
#### 2026-11-04
* Add:
  * **Depth of Field (DoF) Post-Processing (`M3DofPass`)**: Fullscreen DoF post-processing pass using a 16-sample Vogel disk (Fibonacci spiral) bokeh blur convolution with bilateral background depth weighting (`Dof.es3.frag`). Added `useDof`, `dofFocusDistance`, `dofFocusRange`, and `dofBokehRadius` options and controls.
  * **Light Frustum Culling**: Added `isPointLightVisible` (sphere test) and `isSpotLightVisible` (cone frustum corner plane separation test) in `M3Camera`. Pre-culls non-visible point and spot lights in `M3RenderContext.prepareRenderQueue` and records visible vs total light counts.
  * **glTF Emissive Strength Extension (`KHR_materials_emissive_strength`)**: Added support for emissive strength multipliers in `GltfMaterial` and `M3Material`, allowing HDR glowing materials.
  * **Atmospheric Scattering & Forward Sun Glow (`FogFS`)**: Added forward sun scattering glow phase (`pow5(dot(V, uLightDir))`) to sphere and plane fog shaders. Fog colors now dynamically modulate based on scene ambient and directional light illumination (`scene.ambient + scene.dirLight.color * 0.35`).
  * **Shoreline Foam & Wave Splash (`M3Water`)**: Real-time contact foam at water edges and dynamic surging wave splash derived from animated normal-map translation. Integrated bubbly edge perturbations blended with accumulated normal maps.
  * **Depth-Based Edge Distortion Reduction**: Reduced refraction distortion near water shorelines using a waterDepth fade to eliminate edge bleeding / ghosting artifacts (`edgeDistortionDistance` property).
  * **Water Uniforms & Foam Controls**: New `M3Water` properties — `enableFoam`, `foamDistance`, `foamFalloff`, `foamIntensity`, `edgeDistortionDistance`, `foamColor` — with full uniform bindings and texture unit 7 assignment for the scene depth buffer.
  * **Scene Depth Post-Process Shader (`SceneDepth.es3.frag`)**: Fullscreen scene depth buffer copy shader and Dart bindings (`SceneDepth.es3.frag.g.dart`) for depth texture processing and downstream pass integration.
  * **Scene Depth Texture Binding**: Scene-pass depth texture is now exposed from `M3Framebuffer` and bound to texture slot 7 during water rendering, enabling shore-contact foam depth reads in `Water.es3.frag`.
  * **Emissive Texture Support**: Added `emissiveTexture` to `M3Material` and `M3GltfMaterial` with full PBR shader integration — sampled from `GL_TEXTURE6` and combined with the `emissive` color factor in `TexturedLighting.es3.frag`.
  * **sRGB Video / External Textures**: `M3ExternalTexture` and video textures can now be flagged as sRGB for correct linear-space compositing.
  * **`M3DepthMode` Enum**: Three-way depth renderbuffer control — `none`, `renderBuffer` (default), `renderDepth` (texture) — replacing the previous boolean flag in `M3RenderTarget`.
  * **Heightfield & Raycast Vehicle Physics Demo (`HeightfieldScene`)**: Procedural heightfield terrain with trimesh physics collider, custom raycast vehicle suspension simulation, throttle/steering, and on-screen + keyboard controls.
  * **Rapier Physics Upgrade**: Upgraded `rapier_physics` dependency to `^0.6.0` in examples.

* Fix:
  * **R32F Texture Filter Safety**: Restricted 32-bit floating-point textures (`R32F`) to `GL_NEAREST` filtering to prevent rendering errors on platforms that do not support linear filtering on float textures.
  * **Flicker on First Frame**: `initApp` now completes fully before the Flutter ticker is created, eliminating the black-frame flicker seen when `M3View` mounted before the GL context was ready.

* Optimize / Refactor:
  * **LightFS Uniform Consolidation**: Consolidated point and spot light counts into a unified `uLightCounts` uniform (passed via `uniform2iv` for WebGL/WASM support), pre-multiplied light color with intensity on CPU, and embedded atlas shadow slot into the alpha channel.
  * **Scene Ambient Decoupling**: Decoupled global static `M3Light.ambient` into per-scene `scene.ambient`, allowing flexible ambient lighting configuration across different scenes.
  * **Depth Texture Render Target Pass-through**: Enhanced `RenderTarget`, `PostProcessPass`, and `ScenePass` to properly handle and pass depth texture buffers.
  * **Unlit Pipeline Removal**: Dedicated unlit render queue and `programExternalOES` dependency removed from all render passes. Render pass count reduced from 4 to 3; `renderDepthPass` comment updated accordingly.
  * **`Unlit` → `DepthMasked` Shader Rename**: `Unlit.es3.frag/.vert` and generated `.g.dart` files renamed to `DepthMasked.es3.frag/.vert.g.dart`; `programSimpleMasked` → `programDepthMasked` in `ProgramManager`.
  * **Texture Loading Robustness**: Pre-flight `M3ResourceManager.isAssetExists()` check replaced with a `try/catch` around the full load path — on any exception the asset falls back to `createWarningTexture()`. Warning checkerboard tile size reduced from 8 → 4 pixels for finer visual feedback.
  * **Render Pipeline Refactor**: `M3ScenePass` and `M3RenderEngine` updated for the new 3-queue pipeline; planar reflection and reflection probe capture paths cleaned up.
  * **`M3Framebuffer` Depth Texture Exposure**: `depthTexture` handle now publicly accessible for use by downstream passes (e.g., water foam).

## 0.12.0
#### 2026-10-17
* Add:
  * **FXAA Anti-Aliasing Pass (`M3FxaaPass`)**: Full implementation of Fast Approximate Anti-Aliasing (FXAA) post-processing with edge detection and sub-pixel antialiasing blending (`FXAA.es3.frag`).
  * **Configurable Tonemapping Curves (`M3TonemapMode`)**: Extracted and unified tonemapping operators into `Tonemap.es3.glsl`:
    * None (linear clamped)
    * Reinhard
    * ACES Filmic (Narkowicz fit)
    * Uncharted 2 Filmic
    * Grayscale
    * Khronos PBR Neutral (`KHR_materials_pbrNeutral`)
    * Added `exposure` multiplier and integrated tonemapping into both Fullscreen and Composite passes.
  * **Example Control Widgets**: Modularized control panels into dedicated widgets under `example/lib/widgets/`:
    * `fog_control_widget.dart`
    * `helper_control_widget.dart`
    * `post_process_control_widget.dart`
    * `shader_control_widget.dart`
  * **HDR Render Targets (RGBA16F)**: Scene, composite, and bloom ping-pong targets upgraded to `RGBA16F` for a full HDR rendering pipeline — all lighting calculations remain in linear space until the final composite pass.
  * **Bloom Post-Processing**: Full physically-based bloom pipeline: `drawBrightPass` (UE4-style soft-knee luminance extraction via Rec. 709), `drawBlur` (5-tap linear-sampled 9-tap Gaussian separable blur), and `drawComposite` (additive scene + bloom merge with gamma encode to sRGB in a single pass).
  * **New Post-Process Shaders** (GLSL ES 3.00):
    * `post/BrightPass.es3.frag` — soft-knee high-pass filter with configurable threshold and knee.
    * `post/Blur.es3.frag` — separable Gaussian blur with `uTexelSize` and `uDirection` uniforms.
    * `post/Composite.es3.frag` — additive HDR composite + linear→sRGB gamma correction.
  * **M3CompositePass**: New dedicated render pass class for the final scene + bloom composite and gamma correction stage.
  * **Optional Depth Renderbuffer**: `M3RenderTarget` now accepts `hasDepth` (default `true`) to create depth-free targets for post-process ping-pong buffers, reducing GPU memory usage.
  * **Mipmap Control on RenderTarget**: `M3RenderTarget` and `M3Framebuffer.createColorTexture` accept an explicit `mipmaps` flag — mirror targets keep mipmaps enabled; scene, reflection, refraction, and bloom targets opt out.

* Optimize / Refactor:
  * **Post-Processing Pipeline**: Integrated FXAA pass and intermediate LDR target (`ldr_post`) into `M3ScenePass` and `M3PostProcess`.
  * **Render Options**: Added `useFxaa`, `tonemapMode`, and `exposure` controls in `M3RenderOptions`.
  * **Dependencies**: Upgraded `build` dependency to `^5.0.0` in package and example.
  * **Bloom Pass Refactor**: `M3BloomPass` now dispatches through the new `M3PostProcess` helpers (`drawBrightPass`, `drawBlur`, `drawComposite`) with HDR ping-pong targets.
  * **`M3PostProcess` API extension**: `drawFullscreen` accepts an optional `M3Program?` override; three new programs (`programBrightPass`, `programBlur`, `programComposite`) are compiled, initialised (with explicit sampler unit bindings), and disposed alongside `programFullscreen`.
  * **`M3RenderTarget` API**: Constructor parameter `resolutionScale` renamed to `renderScale`; `mipmaps` and `hasDepth` added as named parameters. `M3RenderTargetManager._getOrCreate` updated accordingly.
  * **`M3Texture` API**: Public field `useMipmaps` encapsulated as private `_useMipmaps`; constructor parameter renamed `useMipmaps` → `mipmaps` across `M3Texture`, `M3ExternalTexture`, `M3TextTexture`, and all factory methods (`createSolidColor`, `createSolidColorCube`, `createDefaultIBLCube`, `fromImages`, `fromKTX`, `createWaterNormalMap`).
  * **PBR Shader Cleanup**: Removed redundant `ShadeLit` / `ShadeUnlit` wrapper functions from `PixelFS.es3.glsl`; all callers use `ShadeLitFactor` directly. Tonemapping deferred to the Composite pass — `FinalizePBRColor` wrapper removed; raw linear `resultColor` is returned.
  * **Ambient Lighting Fix**: PBR ambient replaced `ComputeAmbientLinear(texDiffuse.rgb)` with inline `ColorAmbient * diffuse.rgb` to eliminate a hidden double linear-space conversion.
  * **Shadow Forward Declarations Removed**: `ShadowFS.es3.glsl` forward declarations for `ShadeLit`, `ShadeUnlit`, and `ShadeLitFactor` removed (resolved via include order).
  * **Dead Code Removal**: `ENABLE_POINT_LIGHTS` / `ENABLE_SPOT_LIGHTS` branches removed from `ShadeLitFactor` (point/spot lighting handled in dedicated passes); unused local alias `waterMatrix` removed from `M3Water`.

## 0.11.0
#### 2026-10-01
* Add:
  * **sRGB Texture Support**: Added hardware sRGB support (`isSrgb`, `WebGL.SRGB8_ALPHA8`) for 2D textures, ASTC compressed textures (`COMPRESSED_SRGB8_ALPHA8_ASTC_*`), and glTF baseColor/diffuse textures, enabling automatic GPU hardware conversion from sRGB to linear color space.
  * **Tangent-Space Normal Mapping**: Added full per-pixel tangent-space normal mapping support. Geometry now computes and stores tangent vectors (`M3Geom`, `M3GltfGeom`). The vertex shader outputs a TBN matrix and the fragment shader (`TexturedLighting.es3`) samples `SamplerNormalMap` and transforms normals into world space for accurate per-pixel lighting.
  * **glTF PBR ORM Texture**: Added ORM (Occlusion, Roughness, Metallic) packed-texture support. `M3Material.ormTexture` binds to `GL_TEXTURE5`; the PBR shader samples R→Occlusion, G→Roughness, B→Metallic and modulates GGX/Smith, Fresnel, and ambient-occlusion terms accordingly. `M3GltfMaterial` now parses `metallicRoughnessTexture` and `occlusionTexture`.
  * **Default Resource Textures**: Added `M3Resources.texDefaultORM` (1×1 white: AO=1.0, Roughness=1.0, Metallic=0.0) and `M3Resources.texBlack`. Renamed `texNormal` → `texDefaultNormal` and `texDefaultCube` → `texDefaultCubemap` for consistency.
  * **Depth Pre-Pass Support**: Added a dedicated depth-pass rendering stage in `M3RenderContext` and `M3RenderQueue` to enable Early-Z occlusion culling and reduce overdraw cost.
  * **Double-Sided Face Rendering**: Added `doubleSided` property to `M3Material` with automatic GL cull-face state management (`gl.enable(CULL_FACE)` / `gl.disable(CULL_FACE)`) during queue execution. Seamlessly parsed from glTF `doubleSided` property in `M3GltfMaterial`.
  * **Masked Face (Alpha Testing / Cutoff)**: Full support for masked face rendering with configurable alpha threshold `uAlphaCutoff` (via `material.alphaCutoff`, default `0.5`). Dedicated shader variants `programTextureMasked`, `programShadowMasked`, and `programUnlitMasked` with `#define ENABLE_ALPHA_TEST` ensure correct cutout rendering and Early-Z depth sorting.
  * **Separate Light Color in PBR**: Introduced `uLightColor` uniform in `PixelFS.es3.glsl` and `M3LightingShader` to decouple directional light color from surface diffuse, ensuring accurate PBR energy conservation and linear colorspace conversions.
  * **Configurable CSM Count**: Added `csmCount` property to `M3ShaderOptions` with dynamic cascades support (1 to 4) and consolidated shadow program selection in `M3Resources`.

* Optimize / Refactor:
  * **PBR Lighting Pipeline Refinements**: Refined linear color space calculations in `PixelFS.es3.glsl` by removing redundant gamma decoding on sRGB-sampled diffuse textures, corrected normal map tangent space and double-sided face orientation in `TexturedLighting.es3.frag`, and expanded `uParamPBR` uniform to include ambient occlusion strength across shaders.
  * **Shadow Cascades Calculation Split**: Modularized `updateShadowCascades` in `M3DirectionalLight` into clean, testable sub-methods: `_alignLightWithCamera`, `_computeGlobalDepthRange`, and `_updateCascadeProjection`.
  * **Render Queue Pre-Filtering**: Optimized `M3RenderContext.prepareRenderQueue` with an optional `excludeEntities` set to filter entities during the collection phase, preventing unnecessary post-cull removal loops.
  * **Dynamic Shader Variant System**: Introduced an 8-bit shader variant key (alpha-test, normal-map, shadow-receive flags) in `M3RenderContext`. The render queue is pre-sorted by variant key to minimise GPU program switching and state changes per frame.
  * **Batch Queue Sorting**: `M3RenderContext` now sorts opaque items by variant key before drawing, reducing redundant `gl.useProgram` calls and improving CPU-side draw-call batching.
  * **`M3Resources.lightingPrograms` & `attachAllProgramsLights`**: Centralised collection of all active lighting programs with a single helper to propagate per-frame light uniforms across all variants in one call.
  * **Wireframe Pass Refactor**: Extracted wireframe rendering into a dedicated `wireframePass()` method in `M3RenderContext`, cleaning up the main render loop.
  * **Render Queue Pipeline for Masked Faces**: Explicitly separated and routed masked face queues in `M3RenderContext` and `M3PlanarReflection` to their respective masked shader programs, maintaining Early-Z front-to-back sorting.
  * **GeometrySmith Optimization**: Optimized PBR `GeometrySmith` GGX calculation to accept pre-calculated `NdotV` and `NdotL` directly instead of re-calculating them.
  * **Renamed Uniform Binder**: Renamed `applyUniforms(cam)` to `applyFrameUniforms(cam)` across `M3Program`, `M3ProgramLighting`, `M3ProgramShadow`, and `M3Water` for clearer semantic lifecycle distinction between frame-level and draw-level uniforms.

## 0.10.2
#### 2026-09-14
* Add:
  * **`M3TiledPlaneMesh`**: Tiled plane mesh with per-tile material builder and optional per-vertex height callback (`onVertex`). Includes `fromTotalSize` constructor and `getTileSubMesh` / `tyIndex` helpers; geometry is shared when no `onVertex` is provided.
  * **Multi-Spotlight Shadow Atlas**: `renderSpotDepths()` batches up to **8 spotlights** into a single vertical shadow-map atlas; each spotlight is auto-assigned a shadow map slot via scene index. `initSpotLights` expanded from 4 → 8 maximum spotlights.
  * **CSM Fragment-Shader Mode (`ENABLE_SHADOW_CSM_FS`)**: New CSM variant that performs cascade selection entirely in the fragment shader using `MatrixCSM[4]` uniforms, complementing the existing vertex-shader mode (`ENABLE_SHADOW_CSM_VS`). A compile-time `#error` guard enforces mutual exclusivity between the two modes.
  * **`SurfaceGeometry.glsl`**: New shared GLSL struct (`Position`, `Normal`) for clean surface geometry passing between shader stages.
  * **`M3HeightField.heightAt(x, y)`**: Bilinear-interpolated world-space height sampler for terrain. Returns the interpolated height at any world XY coordinate, or `0` outside terrain bounds.
  * **`csmOnFS` shader option**: Added `M3ShaderOptions.csmOnFS` flag (with dirty-tracking) to toggle between CSM-VS and CSM-FS at runtime.

* Optimize / Refactor:
  * **Shared `ShadeLitShadowMix()` helper**: Extracted lit/shadow mix logic from both `TexturedLighting` and `Water` shaders into a single `ShadeLitShadowMix()` function in `ShadowFS.es3.glsl`, eliminating duplication.
  * **Renamed `NormalBias` → `ShadowNormalBias`**: Consistent naming for the shadow normal-bias uniform across all shaders and Dart bindings.
  * **Shadow-free water capture passes**: Disabled shadow state during reflection and refraction capture to prevent incorrect shadow sampling; state is restored afterwards.
  * **`ComputeShadowPCF` signature**: Simplified function signature (removed redundant `in` qualifiers for consistency with GLSL ES 3.0 conventions).
  * **Water shadow integration**: Water fragment shader now uses the shared `ShadeLitShadowMix()` and declares a forward-declaration for `ENABLE_SHADOW_CSM_FS` support.

* Example & UI:
  * **Scene 07 physics sub-scene cycling**: Scene 07 button now cycles through 7 physics demo sub-scenes on repeated tap (`PhysicsScene_07`, `PhysicsScene`, `CompoundScene`, `DoublePendulumScene`, `NewtonCradleScene`, `CharacterControllerScene`, `SceneQueryScene`).

## 0.10.1
#### 2026-09-05
* Documentation & Dependencies:
  * **Sponsorship**: Added Ko-fi sponsorship link and badges.
  * **Dependencies**: Updated `material_ui` to `^1.1.1` and `build` to `^4.0.11`.
  * **Docs & Assets**: Updated documentation and demonstration screenshots.

## 0.10.0
#### 2026-09-04
* Add:
  * **Spotlight & Spot Shadow Mapping**: Added `M3SpotLight` with cone angles (inner/outer cutoffs), directional falloff attenuation, and spot light shadow mapping with shared PCF filtering (`LightFS.es3.glsl`, `ShadowFS.es3.glsl`, `ShadowVS.es3.glsl`).
  * **Terrain LOD & Stitching**: Implemented Level of Detail (LOD) support for terrain tiles (Level 32x32 -> 16x16 -> 8x8 -> 4x4) with edge stitching to prevent gaps between adjacent resolution tiles.
  * **Rapier Physics Integration & Demo Scenes**: Added comprehensive Rapier physics demonstrations including `PhysicsScene`, `DoublePendulumScene`, `NewtonCradleScene`, `CompoundScene`, and `SceneQueryScene`.

* Optimize / Refactor:
  * **glTF Parser Refactoring**: Modularized glTF loading architecture into `M3GltfDocument`, `M3GltfNode`, `M3GltfMesh`, `M3GltfMaterial`, and `M3GltfAnimation`.
  * **Physics Engine Architecture**: Refactored Rapier physics scenes and wall setup into `BaseScene`.
  * **Point & Spot Light Optimization**: Optimized lighting shaders and uniform buffer structures for point and spot lights.
  * **Flutter Upgrade**: Upgraded Flutter compatibility to 3.47.0.

## 0.9.4
#### 2026-08-01
* Add:
  * **Tiled Terrain System**: Introduced `M3TerrainTileGeom` and `M3TiledTerrain` for chunked/tiled terrain rendering and management.
  * **Heightfield & Line Geometry**: Added `M3HeightField.fromHeightmap` constructor and `M3LineGeom` for custom 3D line primitives.
  * **Render Statistics Update**: Updated `M3RenderStats` structure by replacing `culls` with `submeshes` to accurately track total rendered submesh count.

* Optimize / Refactor:
  * **M3View Unmount & Remount**: Decoupled view lifecycle from engine singleton via `unmount()` and `remount()` methods, enabling safe view transitions without tearing down ANGLE/GL context.
  * **Geometry Parameters**: Improved constructor parameter ergonomics for `M3CylinderGeom` and `M3CapsuleGeom`.
  * **Submesh World Bounding**: Added `subMeshes.worldBounding` calculation.
  * **Terrain System Organization**: Refactored `M3TerrainGeom.fromHeightmapImage` using `package:image` and moved heightfield/terrain components to `lib/src/geom/terrain/`.
  * **Android KGP Compatibility**: Fixed Kotlin Gradle Plugin build issues for modern Flutter/Android project configurations.

## 0.9.3
#### 2026-07-15
* Add:
  * **Console Logger (M3Log)**: Added `M3Log` class in `lib/src/util/log.dart` for structured, ANSI-colored debug, info, warning, error, system, and highlight console logging.

* Optimize / Refactor:
  * **Shader & Attenuation Optimization**: Replaced distance-based calculation with squared distance and radius directly in shaders (using UE4's windowed inverse-square attenuation) to avoid expensive square root operations.
  * **Point Light Data Packing**: Point light ranges are now squared on the Dart side before being sent to the GPU as part of the light's position vector `w` component.
  * **Shadow Rendering Enhancement**: Improved shadow blending in `TexturedLighting` fragment shader by linear mixing unlit and lit states based on `ComputeShadowLitFactor` instead of binary states.
  * **Light Helpers Refactoring**: Separated point light bulb rendering (`drawBulb`) from range rendering (`drawHelper`) in visualization tools.
  * **Point Light Calculation Update**: Updated point light calculations in `LightFS` to accept explicit positions and normal vectors and handle object-space scale adjustments (`uInvObjScale`).

## 0.9.2
#### 2026-07-04
* Add:
  * **Swift Package Manager (SPM) Support**: Added SPM integration for iOS and macOS builds.
  * **Framebuffer DEPTH24_STENCIL8 Support**: Configured renderbuffer and depth texture creation to support depth-stencil formats with the correct `DEPTH_STENCIL_ATTACHMENT`.

* Update / Refactor:
  * **Light System Refactoring**: Restructured `M3Light` and `M3DirectionalLight` to use an internal `viewer` (`M3Camera`) delegate instead of inheriting directly from `M3Camera`.
  * **Code Reorganization**: Grouped renderer-related files (`framebuffer.dart`, `render_engine.dart`, `render_options.dart`, `shadow_map.dart`) under the `lib/src/renderer/` directory.
  * **Physics & Rigidbody Updates**: Added `removeRigidBody` method and updated `rapier_physics` dependency version.
  * **Demos & UI Refinement**: Centralized light rotation updates in `DemoScene.update`, updated 3D text demo with an interactive UI, and optimized UI layouts with proper SafeAreas.
  * **WebGL Texture Fallbacks**: Added ASTC texture compression check and automatic fallback to checkerboard on unsupported web environments.

## 0.9.1
#### 2026-06-19
* Add:
  * **Modular Shader System**: Refactored shader pipeline to use `.glsl` extensions (e.g., `PixelFS.es3.glsl`, `SkinningVS.es3.glsl`). Added new shader source files `FogFS.es3.glsl`, `ShadowFS.es3.glsl`, and `ShadowVS.es3.glsl`.
  * **Shader Program Wrappers**: Introduced dedicated, type-safe Dart wrappers (`M3FogShader`, `M3LightingShader`, `M3ShadowShader`, and `M3WaterShader` under `lib/src/program/shader/`) to encapsulate WebGL uniform bindings and initialization.
  * **Procedural Textures**: Added runtime creation of high-quality tileable water normal maps (`M3Texture.createWaterNormalMap`) using ridged Perlin noise and domain warping.
  * **Terrain Heightmap support**: Added `fromHeightmapImage` and `fromHeightmapAsset` factory methods to `M3TerrainGeom`. Supports loading 16-bit grayscale PNG heightmaps (with custom IHDR parsing) for precise terrain generation, alongside standard 8-bit RGBA heightmaps. Uses bilinear interpolation for smooth elevations.
  * **Fog Effect**: Introduced `M3Fog` with support for camera-facing depth fog, configurable fog colors, and custom plane clip calculations (e.g., for underwater shading) (`lib/src/scene/fog.dart`).
  * **Web Build Rapier physics**: Added `rapier.js` and `rapier_ffi.wasm` to the example web directory to fix Web builds of the physics demo.
  * **Example/Demo updates**: Added a new terrain heightmap demo `06_terrain.dart` showing high-resolution 16-bit heightmaps and procedural generation. Updated `main_all.dart` and other examples to clean up and integrate features.

* Update:
  * **Shader Bindings**: Updated `shader_builder.dart` and regenerated Dart bindings (`.g.dart`) for the new `.glsl` shaders.
  * **GPU Program Refactoring**: Streamlined `ProgramLighting`, `ProgramShadowMap`, and `ProgramWater` by delegating GLSL compile and uniform set logic to the new shader program wrappers.
  * **Water Effect**: Enhanced water rendering with alpha blending, custom tangent-space TBN matrix computations (`setTBN`), and improved fog depth underwater tinting using customized clip planes.
  * **Planar Reflections**: Added customizable render scaling (`setRenderScale`) for reflection and refraction passes to optimize performance, and unified oblique clipping plane calculations.
  * **UML Generation Tool**: Updated `gen_uml.sh` to temporarily comment out annotations causing older analyzer tool crashes during class diagram generation.

## 0.9.0
#### 2026-05-24
* Add:
  * **Water Effect**: Introduced `M3Water` with animated dual-layer normal-map flow, planar reflection & refraction, fog-depth underwater tinting, and configurable wave distortion (`lib/src/scene/water.dart`).
  * **Water Shader**: New ES3 `Water.es3.frag` / `Water.es3.vert` with generated Dart bindings (`Water.es3.frag.g.dart`, `Water.es3.vert.g.dart`).
  * **ProgramWater**: Dedicated GPU program for water rendering (`lib/src/program/program_water.dart`).
  * **RenderContext**: New `M3RenderContext` abstraction that bundles per-frame GPU state (viewport, matrices, lights, shadow map, reflection/water targets) for cleaner render-pass authoring (`lib/src/renderer/render_context.dart`).

* Update:
  * **Physics**: Switched to **Rapier** physics engine, replacing Oimo. Introduced new `Collider` and `RigidBody` abstractions for better physics management.
  * **Renderer Reorganisation**: Moved `render_pipeline.dart` → `lib/src/renderer/render_queue.dart` (`M3RenderQueue`); engine, scene, shadow map and reflection code updated accordingly.
  * **Rendering**:
    * Added **Planar Reflections** support with `M3PlanarReflection` and dedicated `Mirror` shaders.
    * Updated `M3RenderEngine`, `M3ShadowMap`, `M3PlanarReflection`, `M3ReflectionProbe`, `M3Skybox`, and pixel shader to integrate `RenderContext` and water pass.
    * Enhanced `M3Texture` with better support for external textures and text-based textures.
    * Improved camera and projection systems to support reflection matrices.
  * **Scene**: Updated `M3Camera`, `M3Entity`, `M3Node`, `M3Projection`, `M3SampleScene`, and `M3Scene` for the new render pipeline interface.
  * **Geometries**: Significant updates to `M3PlaneGeom`, `M3Material`, and primitives to support new rendering features.
  * **Examples**: All demos updated to use the new API; `main.dart` and `main_all.dart` refreshed.

## 0.8.1
#### 2026-05-02
* Update:
  * **Project Structure**: Reorganized example files into a `demos/` subdirectory for better maintainability.
  * **Scene Graph**: Introduced `M3Node` to improve hierarchical transformations and scene management; refactored `M3Entity` and `M3Transform`.
  * **Rendering**:
    * Added **PCF (Percentage Closer Filtering)** for smoother shadow edges (`PCF.es3.frag`).
    * Improved `M3RenderPipeline` and `M3FrameBuffer` for better performance and flexibility.
  * **Core Engine**: Removed legacy `physics_engine.dart` in favor of streamlined physics integration.
  * **Shaders**: Updated ES3 shaders with PCF shadow support.

## 0.8.0
#### 2026-04-17
* Update:
  * **Physics**: Switched to `M3OimoPhysics` for more robust Oimo physics integration and easier primitive management.
  * **Geometry**: Added `M3HeightField` for storing height data, `M3OctahedralGeom` for debug dots/bones, and improved `M3PlaneGeom` height field conversion.
  * **Resource**: Centralized debug geometries in `M3Resources`, including `axisGizmoMesh` and updated debug shapes.
  * **Rendering**: Improved `RenderPipeline` with enhanced support for opaque and transparency materials; added `bOnlyOpaque` render pass support in `M3Scene`.
  * **Material**: Added `M3Material.setMatte()` for quick non-reflective material configuration.
  * **Stability**: Implemented automated selection between Vulkan and OpenGLES for optimal Android stability and performance.
  * **Core Engine**: Refactored internal architecture and optimized scene graph management.
  * **Platform**: Removed direct `dart:io` dependencies to improve web and cross-platform compatibility.

## 0.7.2
#### 2026-04-12
* Update:
  * **Geometry**: Added `M3Axis axis` support for Torus, Capsule, Cylinder, and Plane geometries for flexible base orientation.
  * **Input**: Added keyboard zoom support (+, -) in `M3CameraOrbitController`.
  * **Rendering**: Integrated `renderShadowMap` into `M3RenderEngine` and refined shadow map API.
  * **Cleanup**: Removed `physicsUpAxis` from `M3Entity` (geometry orientation now handled at the mesh/buffer level).
  * **Scene**: Added `MassiveScene` for engine stress testing.
  * **Video Texture**: Merged `m3_video_bridge` sub-package into the main engine.
  * **Plugin Conversion**: `macbear_3d` is now a Flutter plugin to support native video textures on Android, iOS, and macOS.
  * **Publishing**: Resolved path dependency issues for pub.dev publication.

## 0.7.1
#### 2026-03-20
* Update:
  * **Assets**: Moved fonts into the package assets (`assets/fonts`).
  * **BVH Loader**: Added support for Biovision Hierarchy (BVH) files.
  * **Bone Mesh**: Added `M3OctahedralGeom` for bone visualization.

## 0.7.0
#### 2026-03-04
* Update:
  * **OpenGL ES 3.0 Support**: Upgraded unified shaders from ES2 to ES3 (GLSL 3.00 ES).
  * **ES2 Cleanup**: Moved legacy ES2 shaders to `shaders_discard` directory.
  * **Enhanced Rendering**: Enabled PBR and IBL by default in main examples for superior visual quality.
  * **Platform & Graphics info**: Added `PlatformInfo` and `GraphicsInfo` for cross-platform GPU metadata (Vendor, Renderer, GLSL version) and GL extension checking.
  * **Dynamic Reflection Probe**: Added `M3ReflectionProbe` for real-time cubemap capture and dynamic reflections.
  * **Internal**: Improved engine disposal and minor texture unbind cleanup.

## 0.6.1
#### 2026-02-21
* Add:
  * **Support Web build**: Optimized for WebGL and Flutter Web integration.
  * **Live Demo**: Created automatic deployment to [GitHub Pages](https://macbearchen.github.io/macbear_3d/).

## 0.6.0
#### 2026-02-11
* Add:
  * **Terrain System**: Procedural terrain generation using Perlin Noise (`M3TerrainGeom`, `M3PerlinNoise`).
  * **PBR Shading**: Support for Physically Based Rendering (metallic, roughness) in `M3Material`.
  * **IBL (Image-Based Lighting)**: Environment-based realistic lighting using cubemaps.
  * **Shader Refactoring**: Modular shader architecture with unified pixel shader (`Pixel.es2.frag`).
  * **Web Support**: Fixed text rendering alignment and platform-specific WebGL constraints.
  * **Platform Abstraction**: Separated logic for Native and Web (`PlatformInfo`).
  * **GUI System**: Adopted Flutter Widgets for UI.

## 0.5.0
#### 2026-01-29
* Add:
  * **Reflection**: Added cubemap-based reflection (`renderReflection`).

## 0.4.0
#### 2026-01-24

* Add:
  * **Core Engine**: Refactored `updateRender` to use `delta` duration for precise physics and animation timing.
  * **Skinned Meshes**: Fixed world-space bounding box calculations and improved animation stability.
  * **Resource Management**: Improved handling of font assets and added loading state support.

## 0.3.0
#### 2026-01-17
* Add:
  * **Cascaded Shadow Maps (CSM)**: Support for multiple shadow cascades (up to 4) for high-quality shadows over large distances.
  * **Shadow Stability**: Implemented bounding sphere-based cascade calculation and texel snapping to eliminate shadow shimmering.
  * **Shadow Quality**: Improved shadow pass to use front-face (CCW) rendering to prevent edge light leakage.
  * **Dynamic Shadow Mode Switching**: Ability to switch between standard shadow mapping and CSM at runtime.
  * **Performance Optimizations**: Efficient shadow atlas management and reduced draw calls for shadows.

## 0.2.0
#### 2026-01-12
* Add: 
  * **Bounding Volumes**: Automatic AABB and Bounding Sphere calculation for all geometries.
  * **Resource Manager**: Centralized system for loading and caching assets (geometries, meshes, textures, fonts).
  * **Font Support**: TrueType (.ttf) and OpenType (.otf) font parsing.
  * **3D Text**: New `M3TextGeom` for generating 3D geometry from text strings.
  * **Render Stats**: Real-time monitoring of engine performance (FPS, vertices, triangles, draw calls).

## 0.1.1
#### 2026-01-03
* Add: 
  * UML diagram. https://open-vsx.org/vscode/item?itemName=jebbs.plantuml
  * screenshot images.

## 0.1.0 
#### 2026-01-02
* Initial release of Macbear 3D engine.
* Features:
  * OpenGL ES support via flutter_angle.
  * Scene graph and entity component system.
  * 3D format support: glTF, OBJ.
  * Physics engine integration (Oimo).
  * Lighting, shadows, and texturing support.
  * Basic primitives and geometry builders.