# Macbear 3D - OpenGL can, I will.

[English](README.md) | [繁體中文](README_zh.md)

[![pub package](https://img.shields.io/pub/v/macbear_3d.svg)](https://pub.dev/packages/macbear_3d)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
![Platform](https://img.shields.io/badge/platform-ios%20%7C%20android%20%7C%20macos%20%7C%20windows%20%7C%20web-blue)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Buy%20me%20a%20coffee-ff5e5b?logo=kofi&logoColor=white)](https://ko-fi.com/macbearchen)

**Macbear 3D** is a lightweight, high-performance 3D rendering engine for Flutter, powered by **Google ANGLE (OpenGL ES 3.0)**. It provides a simple yet powerful API to create stunning 3D experiences, games, and visualizations.

"There was no 3D engine for Flutter that I actually wanted to use. So I built one."

<p align="center">
  <img width="400" src="img/scene08.png" />
  <img width="400" src="img/scene_all.gif" />
  <img width="400" src="img/scene_instanced.png" />
  <img width="400" src="img/scene_alpha.png" />
  <img width="400" src="img/scene09.png" />
  <img width="400" src="img/scene05_gltf.gif" />
  <img width="400" src="img/gltf_01.png" />
  <img width="400" src="img/gltf_02.png" />
  <img width="400" src="img/gltf_03.png" />
  <img width="400" src="img/gltf_04.png" />
</p>

### 🌐 [Live Web Demo](https://macbearchen.github.io/macbear_3d/)
Preview the `main_all.dart` example live in your browser!

## Key Features

### 🚀 Core Engine
- **GPU Instanced Rendering & Auto-Batching**: Full GPU hardware instancing support via `M3InstancedMesh` and dynamic streaming `M3InstanceBuffer`. Renders tens of thousands of instances in a single draw call with per-instance 3x4 affine transform matrices and per-instance vertex colors (`instColor`). Automatically batches items sharing identical geometry, material, and shader variant in `M3RenderQueue` (`M3RenderBatch`) with `batchDrawCalls` tracking.
- **Vertex Array Object (VAO) Management**: Complete VAO lifecycle management in `M3Geom` and standardized shader attribute locations (`locVertex`, `locColor`, `locNormal`, `locUV`, `locBoneIndex`, `locBoneWeight`, `locTangent`, `locInstModelRow0..2`, `locInstColor`), significantly reducing per-frame GL state switching and driver overhead.
- **Uniform Buffer Object (UBO) Foundations**: Added `M3UniformBuffer` class with uniform block lookup support across native (FFI/EGL) and Web (WebGL 2.0).
- **Synchronous Texture Loading**: Migrated texture image loading and decoding to `package:image` (`img.decodeImage`), eliminating UI thread async gaps during GPU uploads with direct RGBA buffer decoding (`M3Texture.fromPackageImages`, `updateFromPackageImage`, `createWoodTexture`).
- **Streaming Model Download**: Support chunked streaming model download over HTTP with real-time `M3DownloadProgressCallback` tracking (`M3ResourceManager`, glTF loader).
- **Bind Pose Cross-Fading**: Skeletal animation transitions support smooth blending towards the rest/bind pose via spherical linear interpolation (`_slerp`).
- **World-Space Lighting Pipeline**: Lighting calculations migrated from object space to world space (`vWorldPos`, `vWorldNormal`, `uEyePos`), simplifying vertex/fragment shader pipelines and removing `uInvObjScale` dependencies.
- **Simple Lighting Shader**: Added dedicated `SimpleLighting.es3.frag/.vert` program for untextured geometries with Gouraud shading.
- **Powered by ANGLE**: Direct **OpenGL ES 3.0** access via Google's ANGLE for high performance.
- **Scene Graph**: Hierarchical architecture with **M3Node** for flexible entity transformations and multi-camera support.
- **Resource Management**: Efficient centralized loading and caching for textures, meshes, and fonts, including `M3Resources.axisMesh` for coordinate systems.
- **Multi-Geometry Support**: Added `multi-M3SubMesh` to support multiple geometries within a single `M3Mesh`.
- **Dynamic Shader Variant System**: 8-bit shader variant keys (alpha-test, normal-map, shadow-receive) pre-sort the render queue to minimise GPU program switches and maximise draw-call batching per frame.
- **WebGL/Web Optimizations**: Platform abstraction and alignment adjustments optimized specifically for web builds.
- **Console Logger (M3Log)**: Built-in `M3Log` class for structured, ANSI-colored debug, info, warning, error, system, and highlight console logging.

### 🎨 Rendering & Visuals
- **Model Loaders**: Native support for **glTF/GLB** (full accessor model with `byteStride`, normalized integer attributes, sparse accessors, multi-buffer, GLB container validation, plus `KHR_materials_transmission`, `KHR_materials_ior`, `KHR_materials_volume`, `KHR_materials_sheen`, `KHR_materials_unlit`, `KHR_materials_emissive_strength`, `KHR_texture_transform`, and `KHR_lights_punctual`), **OBJ** (with `mtllib`/`usemtl` multi-material support), and **BVH** formats.
- **Screen-Space Transmission, Volume & Sheen**: Physically-based glass/refraction rendering (`KHR_materials_transmission`, `KHR_materials_ior`, `KHR_materials_volume`) using a mipmapped `RGBA16F` post-opaque `sceneColor` snapshot with roughness-based mip sampling and Beer-Lambert volume absorption, plus cloth/velvet sheen (`KHR_materials_sheen`) using Charlie NDF and Ashikhmin visibility.
- **Unlit Materials (`KHR_materials_unlit`)**: Dedicated `TexturedUnlit` shader pipeline with instancing, skinning, alpha-test, and fog support.
- **Tangent-Space Normal Mapping**: Full per-pixel tangent-space normal mapping — geometry computes TBN tangent vectors, the vertex shader outputs the TBN matrix, and the fragment shader samples `SamplerNormalMap` for high-fidelity surface detail.
- **glTF PBR ORM & sRGB Textures**: Packed ORM (Occlusion/Roughness/Metallic) texture support (`M3Material.ormTexture`) with full `M3GltfMaterial` parser integration. Native hardware sRGB color-space conversion (`isSrgb`, `WebGL.SRGB8_ALPHA8`) for 2D and ASTC compressed textures, ensuring accurate linear lighting and energy conservation in PBR shading.
- **Double-Sided & Masked Face**: Native support for **double-sided rendering** (`doubleSided`) with automatic cull-face management, and **masked face alpha testing / cutout** with configurable `alphaCutoff` threshold and dedicated masked shader programs (`programTextureMasked`, `programShadowMasked`, `programUnlitMasked`).
- **Skeletal Animation**: Full support for skinned meshes and bone-based animations (including `M3OctahedralGeom` for bone visualization), with dynamic `MAX_BONES` selection (32/48/64) based on device uniform budget and scratch-pose cross-fade blending.
- **Depth of Field (DoF) Post-Processing**: Fullscreen bokeh blur post-processing pass (`M3DofPass`, `Dof.es3.frag`) utilizing a 16-sample Vogel disk (Fibonacci spiral) convolution with bilateral background depth weighting to prevent foreground halo bleeding. Fully configurable via `useDof`, `dofFocusDistance`, `dofFocusRange`, and `dofBokehRadius`.
- **Advanced Lighting, Shadows & Culling**: Dynamic lighting supporting **1 directional light, up to 32 point lights, and up to 32 spotlights** (with per-item culling and packed per-instance light indices supporting 8 point + 8 spot lights per draw) with a shared vertical **Spot Light Shadow Atlas**, **Cascaded Shadow Mapping (CSM)**, **Spot Light Shadow Mapping**, **PCF (Percentage Closer Filtering)** for smooth shadows, **PBR (Physically Based Rendering)** and **IBL (Image-Based Lighting)**. Includes **Camera Light Frustum Culling** (`isPointLightVisible`, `isSpotLightVisible`) to cull off-screen point/spot lights per frame before uploading to the GPU. Depth pre-pass for Early-Z occlusion culling reduces overdraw. Improved `RenderPipeline` with enhanced support for opaque, transmissive, and transparent materials.
- **Atmospheric Fog & Sun Glow**: Depth-based scene fog with camera-facing depth attenuation, plane fog, and **forward sun scattering glow** (`FogFS.es3.glsl`, `water_shader.dart`) dynamically modulated by scene ambient and directional sunlight illumination.
- **Emissive Texture & Strength**: `M3Material` and `M3GltfMaterial` support `emissiveTexture` (bound to `GL_TEXTURE6`) and the **`KHR_materials_emissive_strength`** extension with `emissiveStrength` multiplier for HDR glowing surface details.
- **Modular Shaders**: Refactored shader system with clean `.glsl` source files and dedicated, type-safe Dart shader program wrappers (`M3FogShader`, `M3LightingShader`, `M3ShadowShader`, `M3WaterShader`) for easy uniform binding and encapsulation.
- **Skybox & Environment**: Support for skybox environment backgrounds and reflection mapping via cubemaps.
- **Planar Reflections**: Added support for planar reflections with `M3PlanarReflection` and Mirror shaders for high-quality reflective surfaces.
- **Dynamic Reflection Probe**: Added `M3ReflectionProbe` for real-time cubemap capture and dynamic reflections.
- **Water Effect**: Real-time water rendering with `M3Water` — dual-layer animated normal-map flow (supporting procedural water normal map generation at runtime via `M3Texture.createWaterNormalMap`), planar reflection & refraction, configurable wave distortion, fog-depth underwater tinting, **shoreline contact foam** with dynamic wave splash and edge perturbations (`enableFoam`, `foamDistance`, `foamFalloff`, `foamIntensity`, `foamColor`), and depth-based edge distortion reduction to eliminate refraction ghosting near shorelines (`edgeDistortionDistance`).
- **HDR Rendering Pipeline**: All render targets (scene, bloom, composite) use `RGBA16F` for a full HDR pipeline — lighting stays in linear space throughout and tonemapping is deferred to the final composite pass.
- **Tonemapping Curves**: Built-in selectable tonemapping operators (`M3TonemapMode`): Reinhard, ACES Filmic, Uncharted 2 Filmic, Grayscale, and Khronos PBR Neutral (`KHR_materials_pbrNeutral`) with configurable exposure.
- **Bloom Post-Processing**: Physically-based bloom with UE4-style soft-knee bright-pass (Rec. 709 luminance), 5-tap Gaussian separable blur, configurable `bloomIntensity`, and an additive composite pass with linear→sRGB gamma correction (`M3BloomPass`, `M3PostProcess`).
- **FXAA Anti-Aliasing**: High-performance Fast Approximate Anti-Aliasing (`M3PostProcess.drawFxaa`, `FXAA.es3.frag`) post-processing pass with luma edge detection and sub-pixel antialiasing blending.
- **KTX/KTX2 Compressed Textures**: ASTC, ETC2/EAC and BC formats with full mip chains and cubemaps. **Basis ETC1S/UASTC transcoding and Zstd/zlib supercompression are not supported** (they fail with a descriptive error) — pre-transcode to ASTC (mobile) or ETC2 (ES 3.0 baseline) with KTX-Software/`toktx`.
- **Anisotropic Texture Filtering**: Hardware anisotropic filtering (`EXT_texture_filter_anisotropic`, `M3RenderEngine.anisotropy = 4.0`) for mipmapped 2D textures.
- **`M3DepthMode`**: Three-way depth renderbuffer control (`none`, `renderBuffer`, `renderDepth`) on `M3RenderTarget` for flexible depth texture access across render passes.
- **Terrain System**: Generate procedural terrain utilizing Perlin Noise. Supports Level of Detail (LOD 32x32 -> 16x16 -> 8x8 -> 4x4) with stitching and chunked/tiled terrain rendering (`M3TiledTerrain`, `M3TerrainTileGeom`). Also supports **`M3TiledPlaneMesh`** — a tiled plane mesh with per-tile material builder and optional per-vertex height callback (`onVertex`).
- **Fog Effect**: Introduced **M3Fog** supporting depth-based scene fog with camera-facing depth attenuation, custom color settings, and optional custom clip planes (e.g., for underwater depth tinting).
- **RenderContext**: `M3RenderContext` bundles per-frame GPU state (viewport, matrices, lights, shadow map, reflection/water targets) for clean multi-pass rendering.
- **Flexible Geometries**: Added `M3Axis` support for Torus, Capsule, Cylinder, and Plane for custom orientation.
- **Text Rendering**: Generate 3D geometry from TrueType/OpenType fonts with alignment fixes for Web.

### ⚙️ Physics & Interaction
- **Android Stability**: Automated selection between Vulkan and OpenGLES for optimal compatibility.
- **Physics Interface**: The package ships the physics abstraction (`M3PhysicsEngine`, `Collider`, `RigidBody`, fixed-step accumulator) with a no-op default engine. A **Rapier** rigid-body adapter is provided in the example app (`example/lib/rapier/`, depends on `rapier_physics`) — copy it into your app or implement `M3PhysicsEngine` with your engine of choice; Rapier itself is not bundled in the package.
- **Collision Detection**: Automatic AABB and Bounding Sphere calculation.
- **Interaction**: Keyboard zoom support (+, -) and multi-touch orbit control.
- **Touch Input**: Built-in interaction handling for 3D objects and orbit control.
- **GUI Integration**: Seamlessly overlay and embed 2D GUI elements directly using standard Flutter widgets.

<p align="center">
</p>

<details>
<summary>More Screenshots</summary>
<p align="center">
  <img width="400" src="img/scene01.png" />
  <img width="400" src="img/scene03.png" />
  <img width="400" src="img/scene04.png" />
  <img width="400" src="img/scene07.png" />
  <img width="400" src="img/perpixel.png" />
  <img width="400" src="img/cartoon.png" />
  <img width="400" src="img/sample.png" />
  <img width="400" src="img/helper.png" />
</p>
</details>

## Installation

Add `macbear_3d` to your `pubspec.yaml`:

```yaml
dependencies:
  macbear_3d: ^0.15.0
```

## Usage

Here is a simple example to display a 3D scene:

```dart
import 'dart:math';
import 'package:flutter/material.dart' hide Colors;
import 'package:macbear_3d/macbear_3d.dart';

void main() {
  M3AppEngine.instance.onDidInit = onDidInit;

  runApp(const MyApp());
}

Future<void> onDidInit() async {
  debugPrint('main_example.dart: onDidInit');
  await M3AppEngine.instance.setScene(MyScene());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Macbear 3D Example')),
        body: const M3View(),
      ),
    );
  }
}

// Define a simple scene
class MyScene extends M3Scene {
  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    camera.setEuler(pi / 6, -pi / 6, 0, distance: 8);

    // add box geometry
    addMesh(M3Mesh(M3BoxGeom(1.0, 1.0, 1.0)), Vector3.zero()).color = Colors.blue;

    // axis gizmo
    addMesh(M3Resources.axisGizmoMesh, Vector3.zero());

    // ground plane with matte material
    final mtrGround = M3Material()
      ..diffuse = Vector4(0.5, 0.5, 0.5, 1.0)
      ..setMatte();
    final groundMesh = M3Mesh(M3PlaneGeom(10, 10), material: mtrGround);
    addMesh(groundMesh, Vector3(0, 0, -1));
  }
}
```

## Setup

To protect your usage, ensure you set `M3AppEngine.instance.onDidInit = onDidInit` and implement `onDidInit` method, then use `M3View` widget.

## Generate UML Diagram

https://pub.dev/packages/dcdg
```
./uml/gen_uml.sh
```
output to uml/macbear_3d.puml

## Roadmap

- [x] Post-processing effects (Bloom, HDR, FXAA) — `RGBA16F` HDR pipeline, UE4-style bloom (BrightPass + Gaussian blur + Composite), FXAA anti-aliasing
- [ ] Advanced Particle System
- [x] Multiple lights support (1 directional light, up to 32 point lights, and up to 32 spotlights with shadow atlas)

## Contributing

Contributions are welcome! Please feel free to check the [issues](https://github.com/macbearchen/macbear_3d/issues) or submit a Pull Request.

## Credits

### Motion Capture Data
This motion capture data is licensed by mocapdata.com, Eyes, JAPAN Co. Ltd. under the Creative Commons Attribution 2.1 Japan License.
To view a copy of this license, contact mocapdata.com, Eyes, JAPAN Co. Ltd. or visit http://creativecommons.org/licenses/by/2.1/jp/ .
http://mocapdata.com/
(C) Copyright Eyes, JAPAN Co. Ltd. 2008-2009.

## Sponsor & Support
 
If you find Macbear 3D helpful or want to support ongoing development, consider buying me a coffee:

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/macbearchen)

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
