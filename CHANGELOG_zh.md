[English](CHANGELOG.md) | [繁體中文](CHANGELOG_zh.md)

## 0.15.0
#### 2027-01-02
* 新增功能 (Add):
  * **glTF 螢幕空間透射、體積吸收與折射率 (`KHR_materials_transmission`, `KHR_materials_ior`, `KHR_materials_volume`)**：新增多級漸遠 `RGBA16F` `sceneColor` 渲染目標（`M3Framebuffer.blitColorTo`）以擷取不透明物件渲染後快照，支援依粗糙度採樣的螢幕空間折射、由 IOR 推導的 Fresnel F0、Beer-Lambert 體積吸收（`thickness` 依 `vModelScale` 縮放、`attenuationDistance`、`attenuationColor`）、專屬透射渲染佇列（`queueTransmission`）以及 `M3RenderOptions.useTransmission` 開關。
  * **glTF 絲絨光澤 (`KHR_materials_sheen`)**：在 `GltfMaterial` / `M3Material` 解析 `sheenColorFactor`、`sheenColorTexture`（sRGB）、`sheenRoughnessFactor` 與 `sheenRoughnessTexture`，綁定至 `SamplerSheenColor`（插槽 10）、`SamplerSheenRoughness`（插槽 11）與 `uParamSheen`，並於 `PixelFS.es3.glsl` 實作 Charlie NDF、Ashikhmin 可見度函數、方向性反照率縮放與 IBL 光澤貢獻。
  * **glTF 無光照材質 (`KHR_materials_unlit`)**：新增 `TexturedUnlit.es3.vert` / `TexturedUnlit.es3.frag` 著色器、`M3ShaderVariantBits.enableUnlit`，並於無光照子網格略過逐物件光源收集。
  * **glTF 紋理變換與精確光源 (`KHR_texture_transform`, `KHR_lights_punctual`)**：支援 UV 位移/旋轉/縮放（`uTexMatrix`）與多組 `TEXCOORD_n` 存取器，並解析 glTF 節點中的方向光/點光源/聚光燈至 `M3Mesh.lights`（`M3GltfLight`）。
  * **逐物件與逐實例光源剔除（場景 32 盞 / 單物件 8+8 盞）**：將場景光源上限擴展至 32 盞點光源 + 32 盞聚光燈；於 `M3InstanceBuffer`（80 位元組步長）逐實例封裝 8 個點光源 + 8 個聚光燈 8 位元索引（`instPointSpotIndex`），並在 `LightFS.es3.glsl` 啟用 `ENABLE_INSTANCED_LIGHTS` 以維持繪製批次合併。
  * **OBJ `mtllib` / `usemtl` 多材質支援**：支援 `.mtl` 材質庫解析與 `usemtl` 子網格分群、負數頂點/法線/UV 索引、耳切法多邊形三角化及自動計算法線與切線。
  * **KTX1 / KTX2 立方體貼圖支援**：新增 KTX1/KTX2 立方體貼圖載入，並對不支援的陣列/3D 紋理提供明確錯誤訊息。
  * **API 與工具鏈**：新增 `lib/advanced.dart` 進階內部 API 入口、`M3View` 的 `scene` / `onReady` 參數、`M3Mesh.fromText`、`M3AppEngine.capturePixels()` 與像素比對工具（黃金影像測試）、`AGENTS.md` 開發指南與 CI 工作流程。

* 修復 (Fix):
  * **延遲 GL 初始化與資源釋放**：將幾何體/紋理/渲染目標/著色器程式的 GL 上傳延遲至首次使用時執行（`M3Geom`、`M3Texture`、`M3RenderTarget`、`M3ProgramManager`、延遲線框索引產生），在延遲編譯著色器時附加場景光源，於 `fromKtx` 呼叫 `texStorage2D` 前先綁定延遲紋理，並於 `M3AppEngine.dispose()` 呼叫 `super.dispose()`（可重置生命週期）。
  * **glTF 與 Accessor 修復**：修正 `GltfAccessor` 中 `MAT2`/`MAT3` 的欄位對齊填充、多子網格獨立蒙皮與預設場景選擇，以及 KTX2 標頭解析與完整 mip 層級上傳。
  * **場景與攝影機穩定性**：使 `M3AppEngine.setScene()` 具備交易原子性（切換場景時僅釋放載入前的探針），預設為每個 `M3Entity` 複製網格，變換 Getter 改為回傳複本，統一 `M3Camera` 衍生狀態同步，並在鉗制後的 `csmCount` 未變時重新計算 CSM 分割。
  * **渲染器、紋理與平台修正**：新增幀緩衝區格式回退機制、著色器編譯/連結失敗時拋出例外、透過 `M3Texture.toRgba8Image` 將低位元/16 位元/調色盤圖像正規化為 RGBA8、對齊 CocoaPods 與 SwiftPM 最低系統版本（iOS 13、macOS 10.15），並尊重 `useAngle` 覆寫與保持 EGL 函式庫開啟。

* 優化與重構 (Optimize / Refactor):
  * **統一水面折射**：移除專用的水面折射平面 FBO 通道，改用共用的不透明後 `sceneColor` 快照與 `Water.es3.frag` / `M3Water` 深度防護。
  * **API 與範例更新**：精簡 `lib/macbear_3d.dart` 公開匯出，移除 `M3Mesh` 建構子未使用的 `skin` 參數，更新 `08_text_3d.dart`（`M3TiledPlaneMesh`）與 `14_gltf_download.dart`（載入後自動播放首個動畫、錯誤樣式提示、邊界回退）。
  * **依賴升級**：將 `pubspec.yaml` 的 `flutter_angle` 升級至 `^0.4.6`，`example/pubspec.yaml` 的 `rapier_physics` 升級至 `^0.8.0`。

## 0.14.2
#### 2026-12-19
* 新增功能 (Add):
  * **動態 `MAX_BONES` 選擇**：在 `M3ProgramManager` / `M3Program` 中依裝置的 `MAX_VERTEX_UNIFORM_VECTORS` 預算自動選擇 `MAX_BONES`（`32`、`48` 或 `64`，預設 `32`）。
  * **單元測試套件**：新增 glTF accessor 解析（`gltf_accessor_test.dart`）、GLB 容器驗證（`glb_container_test.dart`）、不支援 `extensionsRequired` 攔截（`gltf_extensions_required_test.dart`）、透明物件渲染佇列排序（`render_queue_transparent_test.dart`）、動畫交叉淡入混合（`animator_cross_fade_test.dart`）、CSM 光源數量（`csm_count_test.dart`）、`MAX_BONES` 選擇（`max_bones_test.dart`）與平台資訊（`platform_info_test.dart`）單元測試。
  * **glTF 範例模型庫擴充**：在 `14_gltf_download.dart` 新增上/下一個模型切換按鈕，並在 `gltf_models_data.dart` 納入 `glTF-Sample-Assets` 全部 157 個模型。
  * **macOS 隱私清單與 SwiftPM 就緒**：在 `macos/macbear_3d/Package.swift` 將 `PrivacyInfo.xcprivacy` 打包為資源，並移除已提交的 `.swiftpm` 使用者資料。

* 修復 (Fix):
  * **完整 glTF Accessor 與 GLB 容器支援**：重寫 `GltfAccessor` 以支援 `byteStride`、正規化整數屬性、`sparse` 稀疏存取器、`bufferView.byteOffset` 與多緩衝區文件；新增 `GlbContainer` 容器驗證、buffer/image URI 解析，以及對不支援 `extensionsRequired` 的快速失敗攔截。
  * **透明物件由遠到近排序**：在 `M3RenderQueue`（`M3RenderContext`、`M3Material`）中將透明物件依由遠到近排序，確保 Alpha 混合正確。
  * **骨架動畫交叉淡入與蒙皮安全性**：在 `M3Animator` 交叉淡入時將兩個動畫片段分別採樣至暫存姿勢；在 `SkinningVS.es3.glsl` 夾限蒙皮骨骼索引，並在 `M3Program` / `M3ProgramShadowCSM` 加入 `_dirLight` 空值與 CSM 級聯槽位防護。
  * **GL 狀態與幀緩衝區還原**：在後處理通道進入時明確設定 GL 狀態，並於 `sceneDepth` 與清除操作後還原場景預設值（`depthMask`、`DEPTH_TEST`、`CULL_FACE`、`BLEND`）；當關閉後處理時重新綁定主幀緩衝區。
  * **平台資訊初始化修正**：在 `platform_info_web.dart` 快取 WebGL 探測上下文，並在 `platform_info_native.dart` 延遲解析 `glGetIntegerv`。

* 優化與重構 (Optimize / Refactor):
  * **後處理管線清理**：從 `M3RenderOptions`、`M3ScenePass` 與 `M3PostProcessControlWidget` 移除 `usePostProcess` 選項。
  * **依賴升級與 CI 調整**：將 `pubspec.yaml` 的 `flutter_angle` 升級至 `^0.4.5`、`example/pubspec.yaml` 的 `rapier_physics` 升級至 `^0.7.0`；將 Web 範例部署工作流程（`.github/workflows/deploy_web.yml`）限制僅於版本標籤觸發。

## 0.14.1
#### 2026-12-10
* 新增功能 (Add):
  * **非等向性紋理過濾 (`EXT_texture_filter_anisotropic`)**：在 WebGL 啟用 `EXT_texture_filter_anisotropic` 擴展，並於 `M3Texture` 對使用 mipmap 的 2D 紋理套用 `TEXTURE_MAX_ANISOTROPY_EXT`（`M3RenderEngine.anisotropy = 4.0`）。
  * **Bloom 強度控制**：在 `M3RenderOptions` 新增 `bloomIntensity`（預設 `0.8`），支援微調泛光強度。
  * **地形線框 LOD 著色**：新增 `M3TerrainTileGeom.lodColor`，並在 `M3RenderContext` 與 `M3TerrainTileGeom.draw()` 中套用依 LOD 層級區分的線框顏色。
  * **glTF Primitive 命名**：在 `GltfPrimitive` 新增 `name` 欄位（由 `GltfMesh` 推導索引名稱），並於 `M3GltfGeom.fromPrimitive` 支援選填 `name` 參數。
  * **Native ANGLE FFI 輔助類別 (`M3AngleNative`)**：在 `platform_info_native.dart` 與 `platform_info_web.dart` 新增 `M3AngleNative`，提供 `getUniformBlockIndex`、`vertexAttribIPointer` 與 `vertexAttribI4ui`（移除 `PlatformInfo.getUniformBlockIndexDirect()`）。
  * **場景載入防護與命名 (`M3AppEngine`, `M3Scene`)**：在 `M3AppEngine` 新增 `isLoadingScene` 重入防護、`isPaused` getter 與 `resizeCameraViewport()`，並為 `M3Scene` 新增 `name` 屬性（預設為 `runtimeType.toString()`）。

* 修復 (Fix):
  * **整數骨骼索引屬性綁定**：將 `SkinningVS.es3.glsl` 中的 `inBoneIndex` 由 `mediump vec4` 改為 `mediump uvec4`（直接轉型為 `ivec4`），並透過 `vertexAttribIPointer`（WebGL 2 / `M3AngleNative`）綁定整數骨骼索引。
  * **VAO 狀態洩漏與條件式蒙皮配置**：在 `M3Geom` 建立 VAO 與繪製後綁定 `_nullVao` 防止狀態洩漏；`M3Geom._init()` 新增 `withSkinning` 參數，僅在需要時（`M3GltfGeom`）配置關節/權重緩衝區，並於 `dispose()` 釋放 `_joints` / `_weights`。
  * **資源釋放修正**：於 `M3Resources.dispose()` 釋放 `unitCylinder`、於 `M3Scene.dispose()` 釋放 `water`、於 `M3RenderEngine.dispose()` 釋放 `M3InstanceBuffer.single`，並於 `M3TiledTerrain.dispose()` 清空 `_sharedFaceIndices` 與 `_sharedEdgeIndices`。
  * **場景切換暫停狀態保留**：在 `M3AppEngine.setScene()` 切換場景時保留原本的暫停狀態，避免已暫停的場景在切換後意外恢復播放。

* 優化與重構 (Optimize / Refactor):
  * **後處理管線精簡**：移除 `M3CompositePass`（`composite_pass.dart`）、`M3FxaaPass`（`fxaa_pass.dart`）與未使用的 `composite` / `fxaa` 渲染目標；改由 `M3ScenePass` 直接呼叫 `M3PostProcess.drawComposite()` 與 `M3PostProcess.drawFxaa()`，並在執行時停用 `DEPTH_TEST`、`CULL_FACE` 與 `BLEND`。
  * **主幀緩衝與背景清除統一**：新增 `M3AppEngine.bindMainFramebuffer()`（移除 `M3RenderEngine.bindDefaultFramebuffer()`），並於 `M3RenderEngine.clearBackground()` 加入 `colorMask` 保護。
  * **共用色調映射 Uniform 與程式清理**：將 `uTonemapMode` 與 `uExposure` 移至共用 `Tonemap.es3.glsl`（移除 `Composite.es3.frag` 與 `Fullscreen.es3.frag` 重複宣告）；移除 `M3Program.setMatrices()` 未使用的 `mMatrixInv` 與 `M3MaterialShader.setMaterialShader()` 未使用的 `color`。
  * **單實例繪製統一**：新增 `M3InstanceBuffer.single`，並在 `M3Geom.draw()` 改為必傳 `worldMatrix`。
  * **範例與 Web 物理更新**：調整 `render2D()` FPS 疊層位置並新增洋紅色區間（`15 < fps <= 30`）；`M3PostProcessControlWidget` 將 DOF/FXAA/Bloom/Tonemap 控制項收斂於 `usePostProcess` 下並將平面反射切換移至 `M3ShaderControlWidget`；更新 `06_terrain.dart` 與 `example/web/rapier.js`、`rapier_ffi.wasm`。

## 0.14.0
#### 2026-11-27
* 新增功能 (Add):
  * **GPU 實例化渲染 (`M3InstancedMesh`)**：基於 `glDrawElementsInstanced` / `drawArraysInstanced` 實作硬體級 GPU 實例化繪製。支援在單次 Draw Call 繪製數萬個實體，具備動態變換矩陣更新與所有實體的合併包圍體計算。
  * **動態實例緩衝區 (`M3InstanceBuffer`)**：統一動態 GPU 實例緩衝區，串流封裝 3x4 仿射變換矩陣（`instModelRow0..2`，位置 7–9）與逐實例 RGBA 頂點顏色（`instColor`，位置 10），採用 16 個浮點數步長佈局。
  * **自動繪製批次合併 (`M3RenderBatch`)**：在 `M3RenderQueue` 中為共用幾何體、材質與著色器變體鍵的物件自動進行實例化合併繪製，並於 `M3RenderStats` 記錄 `batchDrawCalls` 效能統計。
  * **逐實例頂點顏色支援**：在 `M3InstancedMesh` 中新增 `setColorAt`、`getColorAt` 與 `colorsData`，無需重新綁定材質 Uniform 即可為個別實例著色。
  * **頂點陣列物件 (VAO) 生命週期管理**：在 `M3Geom` 導入完整的 VAO 管理（`_setupVAO`、`_bindVertexAttributes`、`_unbindVertexAttributes`），並標準化著色器頂點屬性位置代號，大幅減少每幀 GL 狀態切換。
  * **Uniform 緩衝區物件 (UBO) 基礎架構 (`M3UniformBuffer`)**：建立 UBO 基礎架構，支援 Native (FFI/EGL) 與 WebGL 2.0 平台上的 Uniform Block 索引查詢與資料綁定。
  * **串流模型下載與即時進度**：在 `M3ResourceManager` 與 `GltfLoader` 中加入 `M3DownloadProgressCallback`，支援 HTTP 分塊串流下載與即時進度追蹤。
  * **骨架動畫綁定姿勢淡出過渡**：在 `M3Animator.crossFade` 中加入綁定姿勢快取與靜態過渡（動畫索引 < 0 時），透過球形線性插值 (`_slerp`) 平滑回歸初始綁定姿勢。
  * **Simple Lighting 著色器 (`SimpleLighting.es3.frag/.vert`)**：新增專屬無紋理幾何體的 Gouraud 光照著色器程式與 Dart 包裝類別。
  * **實例化與模型下載範例**：新增 Demo 13（`13_instancing.dart`，10,000 個動態方塊）與 Demo 14（`14_gltf_download.dart` 搭配精選 `gltf_models_data.dart` 模型庫）。

* 優化與重構 (Optimize / Refactor):
  * **同步紋理載入與解碼 (`package:image`)**：將紋理圖像載入與解碼自 `ui.decodeImageFromList` 遷移至 `package:image` (`img.decodeImage`)，消除 GPU 上傳期間因 UI 執行緒非同步間隔造成的延遲與狀態問題。新增 `M3Texture.fromPackageImages`、`updateFromPackageImage` 與 `createWoodTexture` 的直接 RGBA 解碼。
  * **世界座標系光照管線**：頂點與片段著色器光照計算由物件座標空間遷移至世界座標空間（`vWorldPos`、`vWorldNormal`、`uEyePos`），移除著色器與 Dart 程式包裝中的 `uInvObjScale` 依賴。
  * **水面著色器與泡沫優化**：在 `CameraNearFar` Uniform 預先計算深度常數（z = near*far, w = far-near）優化深度線性化，改善波浪法線計算與岸線泡沫光照混合。
  * **材質著色器 Mixin (`M3MaterialShader`)**：將 PBR 與材質 Uniform 處理邏輯提取為通用 Mixin。
  * **視口與畫布尺寸查詢**：在 `M3RenderContext` 與 `renderEngine` 提供 `viewport` getter，並在 `M3AppEngine._render` 加入 `colorMask` 保護避免透明合成污染。
  * **幾何繪製 API 清理**：簡化 `M3Geom.draw` 與 `drawInstanced` API，並將 `M3Geom.numIndices` 更名為 `indexCount`。
  * **依賴升級**：範例專案 `rapier_physics` 依賴升級至 `^0.6.1`。

## 0.13.0
#### 2026-11-04
* 新增功能 (Add):
  * **景深後處理 (Depth of Field, DoF) (`M3DofPass`)**：採用 16 採樣點 Vogel Disk (費氏螺旋 Fibonacci spiral) 散景卷積並加入雙邊背景深度加權（`Dof.es3.frag`），提供全螢幕 HDR 景深後處理。新增 `useDof`、`dofFocusDistance`、`dofFocusRange` 與 `dofBokehRadius` 設定及控制面板滑桿。
  * **光源視錐剔除 (Light Frustum Culling)**：在 `M3Camera` 中新增 `isPointLightVisible`（包圍球相交測試）與 `isSpotLightVisible`（聚光燈錐體 8 頂點平面分離測試）。在 `M3RenderContext.prepareRenderQueue` 預先剔除視錐外的點光源與聚光燈，並記錄即時統計數據。
  * **glTF 自發光強度擴展 (`KHR_materials_emissive_strength`)**：在 `GltfMaterial` 與 `M3Material` 支援官方自發光強度倍率擴展，實現超越 LDR 的高動態自發光 PBR 材質。
  * **大氣前向日照散射與陽光光暈 (`FogFS`)**：在球形與平面霧氣著色器中新增太陽前向散射光暈相位計算（`pow5(dot(V, uLightDir))`）。霧氣顏色現已動態受場景環境光與方向光照強度調變（`scene.ambient + scene.dirLight.color * 0.35`）。
  * **岸線泡沫與波浪濺起效果 (`M3Water`)**：實現水面邊緣即時接觸泡沫，以及由動態法線貼圖平移動畫衍生的澎湃波浪濺起效果。泡沫邊緣擾動與累積法線貼圖層疊混合。
  * **深度型邊緣折射扭曲抑制**：利用 waterDepth 淡出減少岸線附近的折射扭曲，消除邊緣溢色與鬼影切割偽影（`edgeDistortionDistance` 屬性）。
  * **水面 Uniform 與泡沫控制屬性**：`M3Water` 新增屬性 — `enableFoam`、`foamDistance`、`foamFalloff`、`foamIntensity`、`edgeDistortionDistance`、`foamColor` — 完整綁定 Uniform 並分配紋理單元 7（用於場景深度緩衝區）。
  * **場景深度後處理著色器 (`SceneDepth.es3.frag`)**：新增全螢幕場景深度緩衝區複製著色器及其 Dart 生成綁定檔（`SceneDepth.es3.frag.g.dart`），供深度紋理處理與下游渲染通道整合使用。
  * **場景深度紋理綁定**：場景渲染通道的深度紋理現已從 `M3Framebuffer` 公開揭露，在水面渲染時綁定至紋理插槽 7，使 `Water.es3.frag` 能讀取岸線深度資料以產生泡沫效果。
  * **自發光紋理支援 (Emissive Texture)**：`M3Material` 與 `M3GltfMaterial` 新增 `emissiveTexture`，完整整合至 PBR 著色器 — 從 `GL_TEXTURE6` 取樣，並在 `TexturedLighting.es3.frag` 中與 `emissive` 顏色因子合併。
  * **sRGB 視訊 / 外部紋理**：`M3ExternalTexture` 與視訊紋理現在支援設定 sRGB 標記，確保線性色彩空間合成的正確性。
  * **`M3DepthMode` 列舉**：三段式深度緩衝區控制模式 — `none`、`renderBuffer`（預設）、`renderDepth`（紋理）— 取代 `M3RenderTarget` 中原有的 boolean 旗標。
  * **高度圖地形與射線車輛物理範例 (`HeightfieldScene`)**：基於程序化高度圖網格地形碰撞體（Trimesh），實作具備懸吊系統、油門/轉向控制與螢幕/鍵盤控制的自訂射線車輛物理（Raycast Vehicle）。
  * **Rapier 物理引擎升級**：範例專案中的 `rapier_physics` 依賴升級至 `^0.6.0`。

* 修復 (Fix):
  * **R32F 紋理過濾安全限制**：針對 32 位元單精度浮點紋理（`R32F`）強制採用 `GL_NEAREST` 取樣過濾，避免在不支援浮點紋理線性過濾的平台上引發繪圖異常或崩潰。
  * **首幀閃爍問題 (First Frame Flicker)**：`initApp` 現在完整初始化完成後才建立 Flutter Ticker，根除了 `M3View` 在 GL Context 就緒前掛載所導致的黑幀閃爍問題。

* 優化與重構 (Optimize / Refactor):
  * **光照著色器 Uniform 整併 (`LightFS`)**：將點光源與聚光燈數量整併為單一 `uLightCounts` uniform（透過 `uniform2iv` 傳送相容 WebGL/WASM），CPU 端預先完成光色與強度相乘並將 Atlas 陰影槽位寫入 Alpha 通道。
  * **場景獨立環境光 (Scene Ambient)**：將全域靜態 `M3Light.ambient` 解耦為各場景獨立的 `scene.ambient`，支援多場景各自擁有不同環境光照配置。
  * **深度紋理渲染目標管線傳遞**：完善 `RenderTarget`、`PostProcessPass` 與 `ScenePass` 的深度紋理緩衝區傳遞與後處理處理邏輯。
  * **移除 Unlit 渲染管線**：專用 Unlit 渲染佇列與所有渲染通道中的 `programExternalOES` 依賴已移除。渲染通道數量從 4 減少至 3；`renderDepthPass` 注釋同步更新。
  * **`Unlit` → `DepthMasked` 著色器更名**：`Unlit.es3.frag/.vert` 及產生的 `.g.dart` 檔案更名為 `DepthMasked.es3.frag/.vert.g.dart`；`ProgramManager` 中的 `programSimpleMasked` 更名為 `programDepthMasked`。
  * **紋理載入穩定性提升**：以 `try/catch` 包覆完整載入路徑取代事先檢查 `M3ResourceManager.isAssetExists()`，任何例外均回退至 `createWarningTexture()`。警告棋盤格尺寸從 8 → 4 像素，視覺回饋更精細。
  * **渲染管線重構**：`M3ScenePass` 與 `M3RenderEngine` 已更新為新三佇列管線；平面反射與反射探針捕捉路徑整理清爽。
  * **`M3Framebuffer` 深度紋理揭露**：`depthTexture` 控制碼現已公開存取，供下游通道（如水面泡沫）使用。

## 0.12.0
#### 2026-10-17
* 新增功能 (Add):
  * **FXAA 反鋸齒通道 (`M3FxaaPass`)**：實作 Fast Approximate Anti-Aliasing (FXAA) 後處理通道，具備邊緣檢測與次像素抗鋸齒平滑混合 (`FXAA.es3.frag`)。
  * **多種色調映射模式 (`M3TonemapMode`)**：將色調映射演算法統一整理至 `Tonemap.es3.glsl`：
    * None (線性截斷)
    * Reinhard
    * ACES Filmic (Narkowicz 擬合)
    * Uncharted 2 Filmic
    * Grayscale (灰階)
    * Khronos PBR Neutral (`KHR_materials_pbrNeutral`)
    * 新增 `exposure` 曝光倍率調節，並整合至 Fullscreen 與 Composite 後處理通道。
  * **範例控制面板模組化 (Example Control Widgets)**：將範例控制選單重構為獨立 Widget（位於 `example/lib/widgets/`）：
    * `fog_control_widget.dart`
    * `helper_control_widget.dart`
    * `post_process_control_widget.dart`
    * `shader_control_widget.dart`
  * **HDR 渲染目標 (RGBA16F)**：場景、合成與 Bloom 乒乓緩衝區全面升級至 `RGBA16F`，實現完整的 HDR 渲染管線 — 所有光照計算均在線性色彩空間中進行，最終統一在 Composite Pass 進行色調映射。
  * **Bloom 後處理 (Bloom Post-Processing)**：完整的物理基礎 Bloom 管線：`drawBrightPass`（UE4 風格 Soft-Knee 亮度萃取，採用 Rec. 709 亮度公式）、`drawBlur`（5-tap 線性取樣 9-tap 高斯可分離模糊）及 `drawComposite`（加法混合 Scene + Bloom 並在同一 Pass 中完成線性→sRGB Gamma 編碼）。
  * **新增後處理著色器** (GLSL ES 3.00)：
    * `post/BrightPass.es3.frag` — 具備可設定閥值與 Soft-Knee 的高通濾波器。
    * `post/Blur.es3.frag` — 可分離高斯模糊，透過 `uTexelSize` 與 `uDirection` uniform 控制。
    * `post/Composite.es3.frag` — HDR 加法合成 + 線性→sRGB Gamma 校正。
  * **M3CompositePass**：新的專屬渲染通道類別，負責最終的 Scene + Bloom 合成與 Gamma 校正階段。
  * **可選深度緩衝 (Optional Depth Renderbuffer)**：`M3RenderTarget` 新增 `hasDepth` 參數（預設為 `true`），可建立無深度緩衝的目標，用於後處理乒乓緩衝區，降低 GPU 記憶體佔用。
  * **RenderTarget Mipmap 控制**：`M3RenderTarget` 與 `M3Framebuffer.createColorTexture` 新增明確的 `mipmaps` 旗標 — 鏡面目標保留 Mipmap；場景、反射、折射及 Bloom 目標則關閉 Mipmap。

* 優化與重構 (Optimize / Refactor):
  * **後處理管線整合 (Post-Processing Pipeline)**：在 `M3ScenePass` 與 `M3PostProcess` 中無縫串接 FXAA 通道與中間 LDR 渲染目標 (`ldr_post`)。
  * **渲染選項擴充 (Render Options)**：在 `M3RenderOptions` 中新增 `useFxaa`、`tonemapMode` 與 `exposure` 選項。
  * **依賴套件升級 (Dependencies)**：將套件及範例中的 `build` 依賴升級至 `^5.0.0`。
  * **Bloom Pass 重構**：`M3BloomPass` 改由新的 `M3PostProcess` 輔助方法（`drawBrightPass`、`drawBlur`、`drawComposite`）搭配 HDR 乒乓緩衝區進行調度。
  * **`M3PostProcess` API 擴充**：`drawFullscreen` 新增可選的 `M3Program?` 覆寫參數；三個新 Program（`programBrightPass`、`programBlur`、`programComposite`）在初始化時完成編譯、明確取樣器單元綁定，並與 `programFullscreen` 一同在 `dispose` 時釋放。
  * **`M3RenderTarget` API 調整**：建構子參數 `resolutionScale` 重命名為 `renderScale`；新增 `mipmaps` 與 `hasDepth` 具名參數。`M3RenderTargetManager._getOrCreate` 同步更新。
  * **`M3Texture` API 調整**：公開欄位 `useMipmaps` 封裝為私有 `_useMipmaps`；建構子參數統一由 `useMipmaps` 更名為 `mipmaps`，涵蓋 `M3Texture`、`M3ExternalTexture`、`M3TextTexture` 及所有工廠方法（`createSolidColor`、`createSolidColorCube`、`createDefaultIBLCube`、`fromImages`、`fromKTX`、`createWaterNormalMap`）。
  * **PBR 著色器精簡**：移除 `PixelFS.es3.glsl` 中冗餘的 `ShadeLit` / `ShadeUnlit` 包裝函式，所有呼叫端改直接使用 `ShadeLitFactor`。色調映射延遲至 Composite Pass — 移除 `FinalizePBRColor` 包裝，直接回傳原始線性 `resultColor`。
  * **環境光照修正 (Ambient Fix)**：PBR 環境光由 `ComputeAmbientLinear(texDiffuse.rgb)` 改為內聯 `ColorAmbient * diffuse.rgb`，消除隱藏的線性色彩空間重複轉換。
  * **移除著色器前向宣告**：`ShadowFS.es3.glsl` 中 `ShadeLit`、`ShadeUnlit`、`ShadeLitFactor` 的前向宣告已移除（改由 include 順序解析）。
  * **移除廢棄程式碼**：從 `ShadeLitFactor` 中移除 `ENABLE_POINT_LIGHTS` / `ENABLE_SPOT_LIGHTS` 分支（點光源/聚光燈光照已在專屬通道處理）；移除 `M3Water` 中未使用的局部變數別名 `waterMatrix`。

## 0.11.0
#### 2026-10-01
* 新增功能 (Add):
  * **sRGB 紋理支援 (sRGB Texture Support)**：新增硬體級 sRGB 支援（`isSrgb`、`WebGL.SRGB8_ALPHA8`），涵蓋 2D 紋理、ASTC 壓縮紋理（`COMPRESSED_SRGB8_ALPHA8_ASTC_*`）及 glTF baseColor/diffuse 紋理，實現 GPU 硬體級由 sRGB 至線性色彩空間的無縫轉換。
  * **切線空間法線貼圖 (Tangent-Space Normal Mapping)**：新增完整的逐像素切線空間法線貼圖支援。幾何體現在計算並儲存切線向量 (`M3Geom`, `M3GltfGeom`)。頂點著色器輸出 TBN 矩陣，片段著色器 (`TexturedLighting.es3`) 取樣 `SamplerNormalMap` 並將法線轉換至世界空間，實現精確的逐像素光照。
  * **glTF PBR ORM 紋理 (glTF PBR ORM Texture)**：新增 ORM（遮蔽、粗糙度、金屬度）打包紋理支援。`M3Material.ormTexture` 綁定至 `GL_TEXTURE5`；PBR 著色器取樣 R→遮蔽、G→粗糙度、B→金屬度，並相應調節 GGX/Smith、Fresnel 與環境遮蔽項。`M3GltfMaterial` 現在解析 `metallicRoughnessTexture` 與 `occlusionTexture`。
  * **預設資源紋理 (Default Resource Textures)**：新增 `M3Resources.texDefaultORM`（1×1 白色：AO=1.0, Roughness=1.0, Metallic=0.0）及 `M3Resources.texBlack`。重命名 `texNormal` → `texDefaultNormal` 與 `texDefaultCube` → `texDefaultCubemap` 以保持一致命名。
  * **深度預通道支援 (Depth Pre-Pass)**：在 `M3RenderContext` 與 `M3RenderQueue` 中新增專屬深度通道渲染階段，啟用 Early-Z 遮擋剔除以降低過度繪製成本。
  * **雙面渲染 (Double-Sided Face Rendering)**：在 `M3Material` 中新增 `doubleSided` 屬性，並於 `M3RenderContext` 佇列繪製時自動管理 GL 面剔除狀態 (`gl.enable(CULL_FACE)` / `gl.disable(CULL_FACE)`)。原生支援 glTF 模型的 `doubleSided` 材質屬性解析。
  * **遮罩面 Alpha 測試 (Masked Face / Alpha Testing / Cutoff)**：完整支援 Masked 遮罩面繪製與可自訂的閥值 `uAlphaCutoff`（由 `material.alphaCutoff` 指定，預設為 0.5）。專屬著色器變體 `programTextureMasked`、`programShadowMasked` 與 `programUnlitMasked`（帶有 `#define ENABLE_ALPHA_TEST`），確保邊緣剔除正確且享有 Early-Z 深度排序優勢。
  * **PBR 光源顏色獨立 (Separate Light Color)**：在 `PixelFS.es3.glsl` 與 `M3LightingShader` 中引入 `uLightColor` Uniform，將平行光顏色與表面 Diffuse 屬性分離，以符合線性色彩空間與 PBR 能量守恆計算。
  * **可自訂 CSM 級聯數量 (Configurable CSM Count)**：在 `M3ShaderOptions` 中新增 `csmCount` 屬性，支援動態設置 1 至 4 層級聯，並整合 `M3Resources` 中的陰影 Program 切換管理。

* 優化與重構 (Optimize / Refactor):
  * **PBR 光照管線精煉 (PBR Lighting Pipeline Refinements)**：改進 `PixelFS.es3.glsl` 中的線性色彩空間計算，移除 sRGB 取樣後的冗餘 Gamma 解碼，修正 `TexturedLighting.es3.frag` 中的法線切線空間與雙面朝向處理，並擴展各著色器中的 `uParamPBR` Uniform 以支援環境遮蔽強度。
  * **陰影級聯計算拆分 (Shadow Cascades Calculation Split)**：將 `M3DirectionalLight.updateShadowCascades` 重構為清晰、易於維護的子方法：`_alignLightWithCamera`、`_computeGlobalDepthRange` 與 `_updateCascadeProjection`。
  * **渲染佇列前置過濾 (Render Queue Pre-Filtering)**：優化 `M3RenderContext.prepareRenderQueue`，支援 `excludeEntities` 集合於收集階段即跳過排除實體，避免額外後置剔除。
  * **動態著色器變體系統 (Dynamic Shader Variant System)**：在 `M3RenderContext` 中引入 8 位元著色器變體鍵值（alpha-test、normal-map、shadow-receive 標誌）。渲染佇列按變體鍵值預先排序，以最小化每幀 GPU Program 切換與狀態變更次數。
  * **批次佇列排序 (Batch Queue Sorting)**：`M3RenderContext` 現在在繪製不透明物件前按變體鍵值排序，減少冗餘的 `gl.useProgram` 呼叫並改善 CPU 端繪製呼叫批次效率。
  * **`M3Resources.lightingPrograms` 與 `attachAllProgramsLights`**：集中管理所有激活的光照著色器 Program，並以單一輔助函式在所有變體中傳播每幀光源 Uniform。
  * **線框通道重構 (Wireframe Pass Refactor)**：將線框渲染提取至 `M3RenderContext` 的專屬 `wireframePass()` 方法，清理主渲染迴圈。
  * **遮罩面專屬渲染佇列 (Render Queue for Masked Faces)**：在 `M3RenderContext` 與 `M3PlanarReflection` 中明確將遮罩面佇列獨立並導流至對應的 Masked Program，同時保持 Early-Z 由前至後的深度排序。
  * **GeometrySmith 計算優化**：優化 PBR GGX `GeometrySmith` 演算法，直接帶入預先計算好的 `NdotV` 與 `NdotL`，減少重複點積運算。
  * **Uniform 綁定方法重命名**：將 `M3Program`、`M3ProgramLighting`、`M3ProgramShadow` 與 `M3Water` 中的 `applyUniforms(cam)` 重命名為 `applyFrameUniforms(cam)`，清晰區分 Frame-level 與 Draw-level 的 Uniform 生命週期。

## 0.10.2
#### 2026-09-14
* 新增功能 (Add):
  * **`M3TiledPlaneMesh`**：支援每格材質構建器與可選逐頂點高度回調 (`onVertex`) 的瓦片平面網格。包含 `fromTotalSize` 建構子及 `getTileSubMesh` / `tyIndex` 輔助方法；未設定 `onVertex` 時共用幾何體以節省記憶體。
  * **多聚光燈陰影圖集 (Multi-Spotlight Shadow Atlas)**：`renderSpotDepths()` 將最多 **8 盞聚光燈**批量渲染至單一垂直陰影圖集；每盞聚光燈依場景索引自動指定陰影圖插槽。`initSpotLights` 最大聚光燈數量從 4 擴展至 8。
  * **CSM 片段著色器模式 (`ENABLE_SHADOW_CSM_FS`)**：新增 CSM 變體，在片段著色器中透過 `MatrixCSM[4]` Uniform 進行級聯層級選擇，與現有頂點著色器模式 (`ENABLE_SHADOW_CSM_VS`) 互補。加入編譯錯誤保護，強制兩者互斥。
  * **`SurfaceGeometry.glsl`**：新增共用 GLSL 結構體 (`Position`, `Normal`)，用於著色器階段之間傳遞表面幾何資訊。
  * **`M3HeightField.heightAt(x, y)`**：地形双線性插値世界坐標高度取樣器。可回傳任意 XY 平面坐標的插値高度，超出地形範圍時回傳 `0`。
  * **`csmOnFS` 著色器選項**：新增 `M3ShaderOptions.csmOnFS` 屬性，支持執行期切換 CSM-VS 與 CSM-FS 模式。

* 優化與重構 (Optimize / Refactor):
  * **共用 `ShadeLitShadowMix()` 輔助函式**：將 `TexturedLighting` 與 `Water` 著色器中的明暗混合邏輯提取至 `ShadowFS.es3.glsl` 的單一 `ShadeLitShadowMix()` 函式，消除重複程式碼。
  * **重命名 `NormalBias` → `ShadowNormalBias`**：對所有著色器與 Dart 綁定中的陰影法線偏移 Uniform 進行一致命名。
  * **水面捕捉顎提陰影**：在反射與折射捕捉 Pass 期間停用陰影狀態，避免錯誤的陰影取樣，完成後恢復原狀態。
  * **`ComputeShadowPCF` 函式簽名簡化**：移除冗餘的 `in` 修飾符，符合 GLSL ES 3.0 想念。
  * **水面陰影整合**：Water 片段著色器現在使用共用的 `ShadeLitShadowMix()`，並為 `ENABLE_SHADOW_CSM_FS` 支持加入前向宣告。

* 範例與 UI:
  * **場景 07 物理子場景循環**：場景 07 按鈕現在可循環切換 7 個物理演示子場景（`PhysicsScene_07`、`PhysicsScene`、`CompoundScene`、`DoublePendulumScene`、`NewtonCradleScene`、`CharacterControllerScene`、`SceneQueryScene`）。

## 0.10.1
#### 2026-09-05
* 文檔與依賴 (Documentation & Dependencies):
  * **贊助支持**：新增 Ko-fi 贊助連結與徽章。
  * **依賴套件更新**：更新 `material_ui` 至 `^1.1.1`，`build` 至 `^4.0.11`。
  * **文件與截圖**：更新相關文件說明與範例截圖。

## 0.10.0
#### 2026-09-04
* 新增功能 (Add):
  * **聚光燈與聚光燈陰影貼圖 (Spotlight & Spot Shadow Mapping)**：新增 `M3SpotLight`，支援錐體角度（內外切角範圍）、方向性衰減計算，以及具備共用 PCF 濾波的聚光燈陰影貼圖 (`LightFS.es3.glsl`, `ShadowFS.es3.glsl`, `ShadowVS.es3.glsl`)。
  * **地形 LOD 與邊界縫合**：實作地形瓦片細節層級 (LOD 32x32 -> 16x16 -> 8x8 -> 4x4) 支援，並提供邊界縫合處理以防止相鄰不同解析度瓦片之間的裂縫。
  * **Rapier 物理整合與範例場景**：新增完整的 Rapier 物理引擎展示場景，包含 `PhysicsScene`、`DoublePendulumScene`、`NewtonCradleScene`、`CompoundScene` 與 `SceneQueryScene`。

* 優化與重構 (Optimize / Refactor):
  * **glTF 解析器模組化重構**：將 glTF 解析器架構重組為 `M3GltfDocument`、`M3GltfNode`、`M3GltfMesh`、`M3GltfMaterial` 與 `M3GltfAnimation`。
  * **物理引擎架構重構**：重構 Rapier 物理場景結構並將圍牆生成機制整合至 `BaseScene`。
  * **點光源與聚光燈優化**：優化點光源與聚光燈的著色器運算與 Uniform 傳遞效能。
  * **Flutter 升級**：升級相容至 Flutter 3.47.0。

## 0.9.4
#### 2026-08-01
* 新增功能 (Add):
  * **瓦片地形系統 (Tiled Terrain)**：新增 `M3TerrainTileGeom` 與 `M3TiledTerrain` 支援分區瓦片地形渲染與管理。
  * **高度場與線條幾何**：新增 `M3HeightField.fromHeightmap` 建構式與自訂線條繪製類別 `M3LineGeom`。
  * **渲染統計數據更新**：更新 `M3RenderStats` 結構，移除 `culls` 欄位並新增 `submeshes` 欄位以精確追蹤繪製的子網格數量。

* 優化與重構 (Optimize / Refactor):
  * **M3View 卸載與重新掛載 (Unmount/Remount)**：解耦視圖與引擎單例生命週期，新增 `unmount()` 與 `remount()` 方法，支援視圖安全切換而不破壞 ANGLE/GL 上下文。
  * **幾何形狀建構式優化**：改進 `M3CylinderGeom` 與 `M3CapsuleGeom` 的建構式參數配置。
  * **子網格世界包圍盒**：新增 `subMeshes.worldBounding` 世界坐標包圍盒計算。
  * **地形系統重組**：使用 `package:image` 重構高度圖載入機制，將地形幾何相關檔案重組至 `lib/src/geom/terrain/`。
  * **Android KGP 修復**：修復 Android 建構時 Kotlin Gradle Plugin (KGP) 的相容性警告。

## 0.9.3
#### 2026-07-15
* 新增功能 (Add):
  * **控制台日誌工具 (M3Log)**：在 `lib/src/util/log.dart` 中新增 `M3Log` 工具類別，支援結構化且具 ANSI 顏色的 debug、info、warning、error、system 與 highlight 日誌輸出。

* 優化與重構 (Optimize / Refactor):
  * **著色器與光照衰減優化**：在著色器中直接使用距離與半徑的平方進行衰減計算（採用 UE4 的 windowed inverse-square 衰減公式），避免昂貴的平方根計算。
  * **點光源數據封裝**：點光源的影響範圍（range）現在會先在 Dart 端進行平方運算，然後作為光源位置向量的 `w` 分量傳送給 GPU。
  * **陰影渲染增強**：改進 `TexturedLighting` 片段著色器中的陰影混合邏輯，基於 `ComputeShadowLitFactor` 線性混合有陰影（unlit）與無陰影（lit）狀態，取代原先的二值切換。
  * **光源輔助線重構**：在視覺化輔助工具中，將點光源燈泡渲染（`drawBulb`）與範圍球渲染（`drawHelper`）進行分離。
  * **點光源計算更新**：更新 `LightFS` 中的點光源計算，使其接收明確的位置與法向量，並處理物體空間的縮放調整（`uInvObjScale`）。

## 0.9.2
#### 2026-07-04
* 新增功能 (Add):
  * **Swift Package Manager (SPM) 支援**：為 iOS 和 macOS 建置新增了 SPM 整合支援。
  * **Framebuffer DEPTH24_STENCIL8 支援**：配置了 renderbuffer 和 depth 紋理的建立，以使用正確的 `DEPTH_STENCIL_ATTACHMENT` 支援深度與模板格式。

* 更新與重構 (Update / Refactor):
  * **光源系統重構**：重構 `M3Light` 和 `M3DirectionalLight`，使用內部的 `viewer`（`M3Camera`）委派，而非直接繼承自 `M3Camera`。
  * **程式碼結構重組**：將渲染相關的檔案（`framebuffer.dart`, `render_engine.dart`, `render_options.dart`, `shadow_map.dart`）統一移至 `lib/src/renderer/` 目錄下。
  * **物理與剛體更新**：新增了 `removeRigidBody` 方法，並更新了 `rapier_physics` 依賴套件的版本。
  * **範例與 UI 優化**：將光源旋轉更新集中到 `DemoScene.update` 中，使用互動式 UI 更新了 3D 文字範例，並使用 `SafeArea` 優化了 UI 版面配置。
  * **WebGL 紋理回退方案**：新增了 ASTC 紋理壓縮支援檢查，並在不支援的網頁環境下自動回退至棋盤格紋理。

## 0.9.1
#### 2026-06-19
* 新增功能 (Add):
  * **模組化著色器系統**：重構著色器管線，使用 `.glsl` 副檔名（例如 `PixelFS.es3.glsl`, `SkinningVS.es3.glsl`）。新增著色器原始檔 `FogFS.es3.glsl`, `ShadowFS.es3.glsl` 與 `ShadowVS.es3.glsl`。
  * **著色器程式封裝**：引入專用且型別安全的 Dart 包裝器（位於 `lib/src/program/shader/` 下的 `M3FogShader`, `M3LightingShader`, `M3ShadowShader` 與 `M3WaterShader`），用以封裝 WebGL uniform 變數綁定與初始化邏輯。
  * **程序化紋理**：使用脊狀柏林雜訊與定義域扭曲，新增在執行期建立高品質無縫拼接水面法線貼圖的功能（`M3Texture.createWaterNormalMap`）。
  * **地形高度圖支援**：為 `M3TerrainGeom` 新增了 `fromHeightmapImage` 和 `fromHeightmapAsset` 工廠方法。支援載入 16 位元灰階 PNG 高度圖（包含自定義 IHDR 解析）以進行精確的地形生成，同時也支援標準的 8 位元 RGBA 高度圖。使用雙線性插值實現平滑的高度過渡。
  * **霧化效果**：引入 `M3Fog`，支援面向相機的深度霧、可配置的霧氣顏色，以及自定義的裁剪平面計算（例如用於水下渲染）（`lib/src/scene/fog.dart`）。
  * **網頁版 Rapier 物理**：將 `rapier.js` 和 `rapier_ffi.wasm` 新增至範例網頁目錄，以修復物理範例的網頁建置問題。
  * **範例更新**：新增了展示高解析度 16 位元高度圖與程序化生成的全新地形高度圖範例 `06_terrain.dart`。更新了 `main_all.dart` 和其他範例以整合與清理新功能。

* 更新功能 (Update):
  * **著色器編譯連結**：更新了 `shader_builder.dart` 並為新的 `.glsl` 著色器重新生成了 Dart 綁定程式碼（`.g.dart`）。
  * **GPU 程式重構**：將 GLSL 編譯和 uniform 設置邏輯委派給新的著色器程式包裝器，從而精簡了 `ProgramLighting`, `ProgramShadowMap` 和 `ProgramWater`。
  * **水面效果**：透過 Alpha 混合、自定義切線空間 TBN 矩陣計算（`setTBN`）以及改進的水下霧氣深度著色（使用自定義裁剪平面）增強了水面渲染。
  * **平面反射**：為反射和折射通道新增了可自定義的渲染縮放比（`setRenderScale`）以優化效能，並統一了斜向裁剪平面的計算。
  * **UML 生成工具**：更新了 `gen_uml.sh`，暫時註解掉會導致舊版分析器工具在生成類別圖時當機的註解。

## 0.9.0 <small>(2026-05-24)</small>

* 新增功能 (Add):
  * **水面效果**：引入了 `M3Water`，支援動畫雙層法線貼圖流動、平面反射與折射、霧氣深度水下著色以及可配置的波紋扭曲（`lib/src/scene/water.dart`）。
  * **水面著色器**：新增 ES3 著色器 `Water.es3.frag` / `Water.es3.vert` 並生成 Dart 綁定（`Water.es3.frag.g.dart`, `Water.es3.vert.g.dart`）。
  * **ProgramWater**：用於水面渲染的專用 GPU 程式（`lib/src/program/program_water.dart`）。
  * **RenderContext**：新增 `M3RenderContext` 抽象層，將每訊框的 GPU 狀態（視口、矩陣、光源、陰影貼圖、反射/水面目標）打包在一起，以提供更簡潔的渲染通道寫作（`lib/src/renderer/render_context.dart`）。

* 更新功能 (Update):
  * **物理引擎**：改用 **Rapier** 物理引擎取代 Oimo。引入了全新的 `Collider` 和 `RigidBody` 抽象，以便更好地管理物理系統。
  * **渲染器結構重組**：將 `render_pipeline.dart` 移至 `lib/src/renderer/render_queue.dart` (`M3RenderQueue`)；引擎、場景、陰影貼圖和反射程式碼也做相應更新。
  * **渲染系統**：
    * 透過 `M3PlanarReflection` 和專用的 Mirror 著色器新增了 **平面反射** 支援。
    * 更新了 `M3RenderEngine`, `M3ShadowMap`, `M3PlanarReflection`, `M3ReflectionProbe`, `M3Skybox` 與像素著色器，以整合 `RenderContext` 和水面渲染通道。
    * 增強了 `M3Texture`，提供對外部紋理和文字紋理的更好支援。
    * 改進了相機和投影系統以支援反射矩陣。
  * **場景系統**：更新了 `M3Camera`, `M3Entity`, `M3Node`, `M3Projection`, `M3SampleScene` 和 `M3Scene`，以適應全新的渲染佇列介面。
  * **幾何體**：對 `M3PlaneGeom`, `M3Material` 和基本幾何體進行了重大更新，以支援新的渲染特性。
  * **範例項目**：所有範例皆已更新以使用新版 API；重構了 `main.dart` 和 `main_all.dart`。

## 0.8.1
#### 2026-05-02
* 更新功能 (Update):
  * **專案結構**：將範例檔案整理到 `demos/` 子目錄下，以提高可維護性。
  * **場景圖 (Scene Graph)**：引入 `M3Node` 以改善階層式變換與場景管理；重構了 `M3Entity` 和 `M3Transform`。
  * **渲染系統**：
    * 新增 **PCF (百分比漸進過濾)** 支援，以實現更平滑的陰影邊緣 (`PCF.es3.frag`)。
    * 改進了 `M3RenderPipeline` 和 `M3FrameBuffer` 以提升效能與靈活性。
  * **核心引擎**：移除了舊有的 `physics_engine.dart`，改用更精簡的物理引擎整合方案。
  * **著色器**：更新了支援 PCF 陰影的 ES3 著色器。

## 0.8.0
#### 2026-04-17
* 更新功能 (Update):
  * **物理引擎**：切換至 `M3OimoPhysics`，實現更健全的 Oimo 物理整合與更簡單的幾何體管理。
  * **幾何體**：新增用於儲存高度資料的 `M3HeightField`、用於除錯定位點與骨骼的 `M3OctahedralGeom`，並改進了 `M3PlaneGeom` 的高度圖轉換邏輯。
  * **資源管理**：在 `M3Resources` 中集中管理除錯幾何體，包括 `axisGizmoMesh` 與更新後的除錯形狀。
  * **渲染系統**：改進了 `RenderPipeline`，加強了對不透明和透明材質的支援；在 `M3Scene` 中新增了 `bOnlyOpaque` 渲染通道支援。
  * **材質**：新增了 `M3Material.setMatte()` 用以快速配置無反射材質。
  * **穩定性**：實作了在 Vulkan 和 OpenGLES 之間自動選取的功能，以獲得最佳的 Android 穩定性與效能。
  * **核心引擎**：重構了內部架構並優化了場景圖管理。
  * **平台相容**：移成了對 `dart:io` 的直接依賴，以提升網頁和跨平台的相容性。

## 0.7.2
#### 2026-04-12
* 更新功能 (Update):
  * **幾何體**：為 Torus, Capsule, Cylinder 和 Plane 幾何體新增了 `M3Axis axis` 支援，以實現靈活的基礎朝向設定。
  * **輸入控制**：在 `M3CameraOrbitController` 中新增了鍵盤縮放支援 (+, -)。
  * **渲染系統**：將 `renderShadowMap` 整合至 `M3RenderEngine` 中，並精簡了陰影貼圖的 API。
  * **程式碼清理**：自 `M3Entity` 中移除了 `physicsUpAxis`（幾何體朝向現在改由網格/頂點緩衝層級處理）。
  * **場景系統**：新增了用於引擎壓力測試的 `MassiveScene`。
  * **視訊紋理**：將 `m3_video_bridge` 子套件合併至主引擎中。
  * **外掛轉換**：將 `macbear_3d` 轉換為 Flutter 插件，以支援 Android, iOS 和 macOS 上的原生視訊紋理。
  * **發布準備**：解決了發布至 pub.dev 的路徑依賴問題。

## 0.7.1
#### 2026-03-20
* 更新功能 (Update):
  * **資源路徑**：將字型移至套件資產中 (`assets/fonts`)。
  * **BVH 載入器**：新增對 Biovision Hierarchy (BVH) 檔案的支援。
  * **骨骼網格**：新增用於骨骼視覺化的 `M3OctahedralGeom`。

## 0.7.0
#### 2026-03-04
* 更新功能 (Update):
  * **OpenGL ES 3.0 支援**：將統一著色器從 ES2 升級至 ES3 (GLSL 3.00 ES)。
  * **ES2 清理**：將舊版 ES2 著色器移至 `shaders_discard` 目錄。
  * **渲染增強**：在主範例中預設啟用 PBR 與 IBL，以呈現卓越的視覺品質。
  * **平台與顯示資訊**：新增了 `PlatformInfo` 和 `GraphicsInfo`，用以取得跨平台的 GPU 中繼資料（廠商、渲染器、GLSL 版本）並進行 GL 擴充功能檢查。
  * **動態反射探針**：新增了 `M3ReflectionProbe` 以支援即時環境捕捉與動態反射。
  * **內部優化**：改進了引擎釋放邏輯與微小的紋理釋放清理。

## 0.6.1
#### 2026-02-21
* 新增功能 (Add):
  * **網頁建置支援**：針對 WebGL 與 Flutter Web 進行了優化整合。
  * **線上展示**：建立了自動部署至 [GitHub Pages](https://macbearchen.github.io/macbear_3d/) 的工作流。

## 0.6.0
#### 2026-02-11
* 新增功能 (Add):
  * **地形系統**：支援使用柏林雜訊程序化生成地形 (`M3TerrainGeom`, `M3PerlinNoise`)。
  * **PBR 著色**：在 `M3Material` 中新增了對物理基礎渲染（金屬度、粗糙度）的支援。
  * **IBL (環境光照)**：支援使用環境 Cubemap 貼圖實現擬真的環境光照。
  * **著色器重構**：使用統一的片段著色器 (`Pixel.es2.frag`) 來模組化著色器架構。
  * **網頁支援**：修正了網頁端的文字渲染對齊方式與 WebGL 的特定平台限制。
  * **平台抽象**：將原生平台與網頁平台的邏輯進行分離 (`PlatformInfo`)。
  * **GUI 系統**：改用 Flutter Widget 來構建 UI。

## 0.5.0
#### 2026-01-29
* 新增功能 (Add):
  * **鏡面反射**：新增了基於 Cubemap 的反射渲染 (`renderReflection`)。

## 0.4.0
#### 2026-01-24

* 新增功能 (Add):
  * **核心引擎**：重構了 `updateRender` 以使用 `delta` 持續時間，從而進行精確的物理與動畫計時。
  * **骨骼皮膚網格**：修正了世界空間包圍盒的計算，並提升了動畫的穩定性。
  * **資源管理**：改善了字型資產的處理，並新增了載入狀態的支援。

## 0.3.0
#### 2026-01-17
* 新增功能 (Add):
  * **級聯陰影貼圖 (CSM)**：支援多達 4 個陰影級聯，以在大範圍距離內呈現高品質陰影。
  * **陰影穩定性**：實作了基於包圍球的級聯計算與紋素對齊（texel snapping），以消除陰影閃爍。
  * **陰影品質**：改進了陰影通道，改用正面裁剪（CCW）渲染，以防止邊緣漏光。
  * **動態陰影模式切換**：支援在執行期於標準陰影貼圖與 CSM 之間進行動態切換。
  * **效能優化**：高效的陰影圖集（shadow atlas）管理並減少了陰影繪製呼叫。

## 0.2.0
#### 2026-01-12
* 新增功能 (Add):
  * **包圍體**：為所有幾何體實作了自動計算 AABB 與包圍球。
  * **資源管理器**：提供用於載入與快取資產（幾何體、網格、紋理、字型）的集中式系統。
  * **字型支援**：支援 TrueType (.ttf) 與 OpenType (.otf) 字型解析。
  * **3D 文字**：新增 `M3TextGeom` 以便從文字字串生成 3D 幾何體。
  * **渲染統計**：即時監測引擎效能指標（FPS、頂點數、三角形數、繪製呼叫次數）。

## 0.1.1
#### 2026-01-03
* 新增功能 (Add):
  * UML 類別圖支援。
  * 專案螢幕截圖。

## 0.1.0
#### 2026-01-02
* Macbear 3D 引擎首個版本發布。
* 主要特性：
  * 透過 flutter_angle 支援 OpenGL ES。
  * 場景圖與實體組件系統 (ECS)。
  * 3D 模型格式支援：glTF、OBJ。
  * 整合物理引擎 (Oimo)。
  * 支援光照、陰影與紋理貼圖。
  * 基本幾何體與幾何體構建器。