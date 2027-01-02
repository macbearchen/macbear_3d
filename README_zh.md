# 麥克熊 3D - OpenGL 能, 我來.

[English](README.md) | [繁體中文](README_zh.md)

[![pub package](https://img.shields.io/pub/v/macbear_3d.svg)](https://pub.dev/packages/macbear_3d)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
![Platform](https://img.shields.io/badge/platform-ios%20%7C%20android%20%7C%20macos%20%7C%20windows%20%7C%20web-blue)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Buy%20me%20a%20coffee-ff5e5b?logo=kofi&logoColor=white)](https://ko-fi.com/macbearchen)

**Macbear 3D** 是一個專為 Flutter 打造的輕量級、高性能 3D 渲染引擎，由 **Google ANGLE (OpenGL ES 3.0)** 驅動。它提供簡單且強大的 API，讓開發者能夠輕鬆創建驚艷的 3D 體驗、遊戲與視覺化應用。

「因為沒有合用的 Flutter 3D 引擎，所以自己做了一個」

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

### 🌐 [線上即時演示](https://macbearchen.github.io/macbear_3d/)
在瀏覽器中直接預覽 `main_all.dart` 範例路徑！

## 主要特性

### 🚀 核心引擎
- **GPU 實例化渲染與自動批次處理 (GPU Instancing & Auto-Batching)**：透過 `M3InstancedMesh` 與動態串流 `M3InstanceBuffer` 實現完整的硬體級 GPU 實例化 (Instancing) 繪製。支援單次 Draw Call 繪製數萬個實體，具備逐實例 3x4 仿射變換矩陣與逐實例頂點顏色 (`instColor`)。並在 `M3RenderQueue` 中對共用幾何體、材質與著色器變體的物件進行自動合併批次處理 (`M3RenderBatch`)，並提供 `batchDrawCalls` 計數統計。
- **頂點陣列物件 (VAO) 管理**：在 `M3Geom` 中全面導入 VAO 生命週期管理，並標準化著色器頂點屬性位置代號 (`locVertex`, `locColor`, `locNormal`, `locUV`, `locBoneIndex`, `locBoneWeight`, `locTangent`, `locInstModelRow0..2`, `locInstColor`)，大幅降低每幀 GL 狀態切換與驅動層開銷。
- **Uniform 緩衝區物件 (UBO) 基礎架構**：新增 `M3UniformBuffer` 類別，在 Native (FFI/EGL) 與 Web (WebGL 2.0) 平台支援 Uniform Block 索引查詢與資料綁定。
- **同步紋理載入與解碼 (Synchronous Texture Loading)**：將紋理圖像載入與解碼遷移至 `package:image` (`img.decodeImage`)，直接解碼為 RGBA 位元組緩衝區 (`M3Texture.fromPackageImages`, `updateFromPackageImage`, `createWoodTexture`)，消除 GPU 上傳期間因 UI 執行緒非同步間隔造成的延遲與狀態問題。
- **串流模型下載與進度追蹤 (Streaming Model Download)**：支援透過 HTTP 進行分塊串流模型下載，提供即時 `M3DownloadProgressCallback` 下載進度回調 (`M3ResourceManager`、glTF 載入器)。
- **綁定姿勢淡出過渡 (Bind Pose Cross-Fading)**：骨架動畫過渡支援球形線性插值 (`_slerp`)，當動畫切換至負索引時平滑淡出回歸初始綁定姿勢 (Bind Pose)。
- **世界座標系光照管線 (World-Space Lighting Pipeline)**：光照計算由物件座標空間遷移至世界座標空間 (`vWorldPos`, `vWorldNormal`, `uEyePos`)，簡化著色器管線並移除 `uInvObjScale` 依賴。
- **Simple Lighting 著色器**：新增專屬 `SimpleLighting.es3.frag/.vert` 程式，針對無紋理幾何體提供高效能 Gouraud 光照渲染。
- **ANGLE 驅動**: 透過 Google ANGLE 直接整合 **OpenGL ES 3.0**，確保卓越性能。
- **場景圖 (Scene Graph)**: 基於 **M3Node** 的階層式架構，提供靈活的實體轉換與多攝影機系統。
- **資源管理**: 預建的高效集中式加載與快取機制（紋理、模型、字體），包含用於座標系的 `M3Resources.axisMesh`。
- **多重幾何支援**: 新增 `multi-M3SubMesh` 支援在單個 `M3Mesh` 中包含多個幾何體。
- **動態著色器變體系統 (Dynamic Shader Variant System)**：採用 8 位元著色器變體鍵值（alpha-test、normal-map、shadow-receive），渲染佇列按鍵值預先排序，最小化每幀 GPU Program 切換並最大化繪製呼叫批次效率。
- **WebGL/Web 優化**: 針對 Web 建置優化平台抽象化與文字對齊調整。
- **控制台日誌工具 (M3Log)**：內建 `M3Log` 類別，支援結構化且具 ANSI 顏色的偵錯 (debug)、資訊 (info)、警告 (warning)、錯誤 (error)、系統 (system) 與高亮 (highlight) 控制台日誌輸出。

### 🎨 渲染與視覺
- **模型加載**: 原生支援 **glTF/GLB**（完整存取器模型，支援 `byteStride`、正規化整數屬性、稀疏存取器、多緩衝區與 GLB 容器驗證，並支援 `KHR_materials_transmission`、`KHR_materials_ior`、`KHR_materials_volume`、`KHR_materials_sheen`、`KHR_materials_unlit`、`KHR_materials_emissive_strength`、`KHR_texture_transform` 與 `KHR_lights_punctual`）、**OBJ**（支援 `mtllib`/`usemtl` 多材質）與 **BVH (骨架動畫)** 格式。
- **螢幕空間透射、體積吸收與絲絨光澤 (Transmission, Volume & Sheen)**：基於物理的玻璃/折射渲染（`KHR_materials_transmission`、`KHR_materials_ior`、`KHR_materials_volume`），透過多級漸遠 `RGBA16F` `sceneColor` 快照進行粗糙度對應取樣與 Beer-Lambert 體積吸收；並支援 `KHR_materials_sheen`（Charlie NDF 與 Ashikhmin 可見度函數）。
- **無光照材質 (`KHR_materials_unlit`)**：專屬 `TexturedUnlit` 著色器管線，支援 GPU 實例化、骨架蒙皮、Alpha 測試與霧效。
- **切線空間法線貼圖 (Tangent-Space Normal Mapping)**：完整的逐像素切線空間法線貼圖支援。幾何體計算並儲存切線向量 (TBN)，片段著色器取樣 `SamplerNormalMap` 實現高保真表面細節光照。
- **glTF PBR ORM 與 sRGB 紋理 (glTF PBR ORM & sRGB Textures)**：打包式 ORM（遮蔽/粗糙度/金屬度）紋理支援 (`M3Material.ormTexture`)，搭配完整的 `M3GltfMaterial` 解析器整合。原生支援硬體級 sRGB 色彩空間轉換 (`isSrgb`、`WebGL.SRGB8_ALPHA8`) 支援 2D 與 ASTC 壓縮紋理，確保 PBR 光照在線性色彩空間中的能量守恆與精確渲染。
- **雙面渲染與遮罩面 (Double-Sided & Masked Face)**：原生支援**雙面材質渲染** (`doubleSided`) 自動面剔除控制，以及具備可自訂閥值 (`alphaCutoff`) 與專屬著色器 (`programTextureMasked`、`programShadowMasked`、`programUnlitMasked`) 的 **Masked 遮罩面 Alpha 測試 (Cutout)**。
- **骨架動畫**: 完整支援皮膚網格 (Skinned Mesh) 與基於骨骼的動畫系統 (包含 `M3OctahedralGeom` 骨骼視覺化)，支援依裝置 Uniform 預算動態選擇 `MAX_BONES`（32/48/64）與暫存姿勢交叉淡入混合。
- **景深後處理 (Depth of Field, DoF)**：全螢幕散景模糊後處理通道（`M3DofPass`、`Dof.es3.frag`），採用 16 採樣點 Vogel Disk (費氏螺旋 Fibonacci spiral) 卷積與雙邊背景深度權重，防止前景產生失焦暈映溢色。可透過 `useDof`、`dofFocusDistance`、`dofFocusRange` 與 `dofBokehRadius` 靈活微調。
- **進階光照、陰影與光源視錐剔除**: 支援 **1 盞方向光、最多 32 盞點光源與最多 32 盞聚光燈**（透過逐物件剔除與逐實例封裝光源索引，每個繪製物件支援 8 盞點光源 + 8 盞聚光燈），並提供共用垂直**聚光燈陰影圖集 (Spot Light Shadow Atlas)**、**級聯陰影貼圖 (CSM)**、**聚光燈陰影貼圖 (Spot Shadow Mapping)**、**PCF (百分比漸進過濾)** 以實現平滑陰影、**PBR (實體渲染)** 與 **IBL (環境光照)**。加入**攝影機光源視錐剔除**（`isPointLightVisible`、`isSpotLightVisible`），在每幀送往 GPU 前預先剔除視野外的點光源與聚光燈。深度預通道 (Depth Pre-Pass) 啟用 Early-Z 遮擋剔除，降低過度繪製成本。
- **大氣霧化與太陽光暈 (Atmospheric Fog & Sun Glow)**: 引入 **M3Fog** 支援深度場景霧化、自定義裁剪平面，以及基於視線與太陽方向的**前向散射高光光暈**（`FogFS.es3.glsl`、`water_shader.dart`），霧氣顏色即時受環境光與方向光照強度動態調變。
- **自發光紋理與強度 (Emissive Texture & Strength)**：`M3Material` 與 `M3GltfMaterial` 支援 `emissiveTexture`（綁定至 `GL_TEXTURE6`）與 **`KHR_materials_emissive_strength`** 官方擴展（`emissiveStrength` 強度倍率），實現 HDR 高動態自發光細節。
- **模組化著色器 (Modular Shaders)**: 重構著色器系統，使用乾淨的 `.glsl` 原始碼檔案以及專屬、型別安全的 Dart 著色器程式封裝（`M3FogShader`、`M3LightingShader`、`M3ShadowShader`、`M3WaterShader`），提供更方便的 uniform 變數綁定與封裝。
- **天空盒與反射**: 支援天空盒背景以及透過 Cubemap 實現反射貼圖。
- **平面反射**: 加入 `M3PlanarReflection` 與專屬 Mirror Shader 以實現高品質平面反射效果。
- **動態反射探針**: 加入 `M3ReflectionProbe` 實作即時環境捕捉與動態反射。
- **水面效果**: 使用 `M3Water` 實現即時水面渲染，支援雙層動態法線貼圖流動（支援在執行期使用 `M3Texture.createWaterNormalMap` 程序化生成水面法線貼圖）、平面反射與折射、可調波紋扭曲、水下霧色深度渲染，以及**岸線接觸泡沫**與動態波浪濺起效果（`enableFoam`、`foamDistance`、`foamFalloff`、`foamIntensity`、`foamColor`），並透過深度型邊緣折射扭曲抑制消除岸線折射鬼影（`edgeDistortionDistance`）。
- **HDR 渲染管線 (HDR Rendering Pipeline)**：所有渲染目標（場景、Bloom、合成）均採用 `RGBA16F`，實現完整的 HDR 渲染管線 — 光照計算全程保持線性色彩空間，色調映射延遲至最終合成通道執行。
- **色調映射模式 (Tonemapping Curves)**：內建多種可選的色調映射演算法 (`M3TonemapMode`)：Reinhard、ACES Filmic、Uncharted 2 Filmic、灰階 (Grayscale) 與 Khronos PBR Neutral (`KHR_materials_pbrNeutral`)，支援自定義曝光度 (`exposure`)。
- **Bloom 後處理 (Bloom Post-Processing)**：物理基礎 Bloom 效果，包含 UE4 風格 Soft-Knee 亮通濾波（Rec. 709 亮度）、5-tap 高斯可分離模糊、可調 `bloomIntensity` 強度控制，以及加法合成通道配合線性→sRGB Gamma 校正（`M3BloomPass`、`M3PostProcess`）。
- **FXAA 反鋸齒 (FXAA Anti-Aliasing)**：高效能 Fast Approximate Anti-Aliasing (`M3PostProcess.drawFxaa`, `FXAA.es3.frag`) 後處理通道，具備亮度邊緣檢測與次像素抗鋸齒平滑混合。
- **非等向性紋理過濾 (Anisotropic Texture Filtering)**：為啟用 mipmap 的 2D 紋理提供硬體級非等向性過濾（`EXT_texture_filter_anisotropic`、`M3RenderEngine.anisotropy = 4.0`）。
- **`M3DepthMode`**：`M3RenderTarget` 的三段式深度緩衝區控制模式（`none`、`renderBuffer`、`renderDepth`），支援各渲染通道靈活存取深度紋理。
- **地形系統**: 支援使用 Perlin Noise 程序化生成地形。支援細節層級 (LOD 32x32 -> 16x16 -> 8x8 -> 4x4) 邊界縫合以及分區瓦片地形渲染 (`M3TiledTerrain`, `M3TerrainTileGeom`)。亦支援 **`M3TiledPlaneMesh`** — 具有每格材質構建器及可選逐頂點高度回調 (`onVertex`) 的瓦片平面網格。
- **霧化效果 (Fog Effect)**: 引入 **M3Fog** 支援深度場景霧化，具備相機深度衰減、自定義霧色，以及自定義裁剪平面（如用於水下霧化與深度顏色渲染）。
- **渲染上下文 (RenderContext)**: `M3RenderContext` 封裝每幀 GPU 狀態（視口、矩陣、光源、陰影貼圖、反射/水面目標），讓多通道渲染架構更清晰。
- **幾何形狀靈活性**: 為 Torus, Capsule, Cylinder 和 Plane 添加了 `M3Axis` 支持，允許自定義初始朝向。
- **3D 文字**: 支援從 TrueType/OpenType 字體直接生成 3D 文字幾何體，並修正 Web 端對齊問題。

### ⚙️ 物理與交互
- **Android 穩定性**: 自動在 Vulkan 與 OpenGLES 之間切換以確保最佳相容性。
- **整合物理引擎**: 無縫整合 **Rapier** 剛體物理引擎 (取代 Oimo)，並引入 `Collider` 與 `RigidBody` 系統。
- **碰撞檢測**: 自動計算 AABB 與包圍球 (Bounding Sphere)。
- **交互增強**: 新增鍵盤縮放支持 (+, -) 和多點觸控視角控制。
- **觸控輸入**: 內建 3D 物體互動處理與軌道攝影機 (Orbit Control) 支援。
- **GUI 整合**: 支援直接使用標準 Flutter Widget 無縫嵌入與重疊 2D GUI 介面。

## 安裝

在您的 `pubspec.yaml` 中加入 `macbear_3d`：

```yaml
dependencies:
  macbear_3d: ^0.15.0
```

## 快速上手

以下是一個顯示 3D 場景的簡單示例：

```dart
import 'dart:math';
import 'package:flutter/material.dart' hide Colors;
import 'package:macbear_3d/macbear_3d.dart';

void main() {
  M3AppEngine.instance.onDidInit = onDidInit;
  runApp(const MyApp());
}

Future<void> onDidInit() async {
  await M3AppEngine.instance.setScene(MyScene());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: M3View(),
      ),
    );
  }
}

class MyScene extends M3Scene {
  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    camera.setEuler(pi / 6, -pi / 6, 0, distance: 8);

    // 加入方塊幾何體
    addMesh(M3Mesh(M3BoxGeom(1.0, 1.0, 1.0)), Vector3.zero()).color = Colors.blue;

    // 座標輔助器 (Axis Gizmo)
    addMesh(M3Resources.axisGizmoMesh, Vector3.zero());

    // 使用不透明 (Matte) 材質的地面
    final mtrGround = M3Material()
      ..diffuse = Vector4(0.5, 0.5, 0.5, 1.0)
      ..setMatte();
    final groundMesh = M3Mesh(M3PlaneGeom(10, 10), material: mtrGround);
    addMesh(groundMesh, Vector3(0, 0, -1));
  }
}
```

## 路線圖

- [x] 後處理特效 (Bloom, HDR, FXAA) — `RGBA16F` HDR 管線、UE4 風格 Bloom（亮通濾波 + 高斯模糊 + 合成）、FXAA 反鋸齒
- [ ] 進階粒子系統
- [x] 多光源支援 (已支援 1 盞方向光、8 盞點光源，以及最多 8 盞聚光燈含陰影圖集)

## 參與貢獻

歡迎任何形式的貢獻！如果您發現 Bug 或有新功能建議，請隨時提交 [Issues](https://github.com/macbearchen/macbear_3d/issues) 或 Pull Request。

## 鳴謝 (Credits)

This motion capture data is licensed by mocapdata.com, Eyes, JAPAN Co. Ltd. under the Creative Commons Attribution 2.1 Japan License.
To view a copy of this license, contact mocapdata.com, Eyes, JAPAN Co. Ltd. or visit http://creativecommons.org/licenses/by/2.1/jp/ .
http://mocapdata.com/
(C) Copyright Eyes, JAPAN Co. Ltd. 2008-2009.

## 贊助與支持 (Sponsor & Support)

如果您覺得 Macbear 3D 對您有所幫助，或是想支持後續開發，歡迎請我喝杯咖啡：

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/macbearchen)

## 開源協議

本專案採用 MIT 協議授權 - 詳情請參閱 [LICENSE](LICENSE) 文件。
