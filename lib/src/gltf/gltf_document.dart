import 'dart:typed_data';
import '../util/log.dart';
import 'gltf_accessor.dart';
import 'model/gltf_animation.dart';
import 'model/gltf_light.dart';
import 'model/gltf_material.dart';
import 'model/gltf_mesh.dart';
import 'model/gltf_node.dart';

export 'model/gltf_animation.dart';
export 'model/gltf_light.dart';
export 'model/gltf_material.dart';
export 'model/gltf_mesh.dart';
export 'model/gltf_node.dart';

/// glTF 文件解析結果
class GltfDocument {
  final String name;
  final Map<String, dynamic> json;

  /// Loaded binary buffers, indexed as in the glTF `buffers` array.
  /// Entries are null when that buffer could not be loaded.
  final List<Uint8List?> buffers;

  /// The GLB-embedded BIN chunk / first buffer, when present.
  Uint8List? get embeddedBin => buffers.isEmpty ? null : buffers.first;

  late final List<GltfMesh> meshes;
  late final List<GltfMaterial> materials;
  late final List<GltfSampler> samplers;
  late final List<GltfTexture> textures;
  late final List<GltfImage> images;
  late final List<GltfSkin> skins;
  late final List<GltfNode> nodes;
  late final List<GltfAnimation> animations;
  late final List<GltfLight> lights;
  late final List<int> rootNodes;

  /// Root node indices per scene (`scenes[].nodes`); empty when the
  /// file declares no scenes.
  late final List<List<int>> scenes;

  /// The default scene index (`scene`), when declared.
  int? defaultScene;

  /// Roots to render for [scene] (or the default scene): the scene's
  /// roots when scenes are declared, else the inferred [rootNodes].
  /// Throws [ArgumentError] for an out-of-range [scene].
  List<int> sceneRoots([int? scene]) {
    if (scene != null) {
      if (scene < 0 || scene >= scenes.length) {
        throw ArgumentError('glTF scene $scene out of range (${scenes.length} scenes declared).');
      }
      return scenes[scene];
    }
    if (defaultScene != null && defaultScene! >= 0 && defaultScene! < scenes.length) {
      return scenes[defaultScene!];
    }
    if (scenes.isNotEmpty) return scenes.first;
    return rootNodes;
  }

  // Runtime loaded assets
  // Use dynamic to avoid circular dependency (should be List<M3Texture>)
  List<dynamic> runtimeTextures = [];

  GltfDocument._(this.json, this.name, this.buffers);

  /// 從 JSON 解析 glTF 文件
  static GltfDocument parse(Map<String, dynamic> json, String name, List<Uint8List?> buffers) {
    final doc = GltfDocument._(json, name, buffers);
    doc._parseAll();
    return doc;
  }

  void _parseAll() {
    // 1. Parse Images
    final imageList = json['images'] as List<dynamic>? ?? [];
    images = imageList.map((e) => GltfImage.parse(e as Map<String, dynamic>)).toList();

    // 1b. Parse Samplers
    final samplerList = json['samplers'] as List<dynamic>? ?? [];
    samplers = samplerList.map((e) => GltfSampler.parse(e as Map<String, dynamic>)).toList();

    // 2. Parse Textures
    final textureList = json['textures'] as List<dynamic>? ?? [];
    textures = textureList.map((e) => GltfTexture.parse(e as Map<String, dynamic>)).toList();

    // 3. Parse Materials
    final materialList = json['materials'] as List<dynamic>? ?? [];
    materials = materialList.map((e) => GltfMaterial.parse(e as Map<String, dynamic>)).toList();

    // 4. Parse Skins
    final skinList = json['skins'] as List<dynamic>? ?? [];
    skins = skinList.map((e) => GltfSkin.parse(this, e as Map<String, dynamic>)).toList();

    // 5. Parse Nodes
    final nodeList = json['nodes'] as List<dynamic>? ?? [];
    nodes = nodeList.map((e) => GltfNode.parse(this, e as Map<String, dynamic>)).toList();

    // 6. Parse Meshes
    final meshList = json['meshes'] as List<dynamic>? ?? [];
    meshes = meshList.asMap().entries.map((entry) {
      return GltfMesh.parse(this, entry.key, entry.value as Map<String, dynamic>);
    }).toList();

    // 7. Parse Animations
    final animationList = json['animations'] as List<dynamic>? ?? [];
    animations = animationList.map((e) => GltfAnimation.parse(this, e as Map<String, dynamic>)).toList();

    // 7b. Parse KHR_lights_punctual extension lights
    final extensions = json['extensions'] as Map<String, dynamic>?;
    final khrLights = extensions?['KHR_lights_punctual'] as Map<String, dynamic>?;
    final lightList = khrLights?['lights'] as List<dynamic>? ?? [];
    lights = lightList.map((e) => GltfLight.parse(e as Map<String, dynamic>)).toList();

    // 8. Find Root Nodes
    final childSet = <int>{};
    for (final node in nodes) {
      for (final child in node.children) {
        childSet.add(child);
      }
    }
    rootNodes = [];
    for (int i = 0; i < nodes.length; i++) {
      if (!childSet.contains(i)) {
        rootNodes.add(i);
      }
    }
    // 9. Scenes
    final sceneList = json['scenes'] as List<dynamic>? ?? [];
    scenes = sceneList.map((e) {
      final nodes = (e as Map<String, dynamic>)['nodes'] as List<dynamic>? ?? [];
      return nodes.map((n) => n as int).toList();
    }).toList();
    defaultScene = json['scene'] as int?;

    M3Log.i('GltfDocument', 'Found ${rootNodes.length} root nodes: $rootNodes');
  }

  /// 取得 Accessor 資料
  Float32List getFloatAccessor(int accessorIndex) {
    return GltfAccessor.getFloatList(json, buffers, accessorIndex);
  }

  Uint16List getUint16Accessor(int accessorIndex) {
    return GltfAccessor.getUint16List(json, buffers, accessorIndex);
  }

  Uint32List getUint32Accessor(int accessorIndex) {
    return GltfAccessor.getUint32List(json, buffers, accessorIndex);
  }

  int getAccessorCount(int accessorIndex) {
    final accessor = json['accessors'][accessorIndex] as Map<String, dynamic>;
    return accessor['count'] as int;
  }

  int getAccessorComponentType(int accessorIndex) {
    final accessor = json['accessors'][accessorIndex] as Map<String, dynamic>;
    return accessor['componentType'] as int;
  }

  /// 取得 BufferView 資料 (用於圖片讀取)
  Uint8List getBufferViewData(int bufferViewIndex) {
    final bufferView = json['bufferViews'][bufferViewIndex] as Map<String, dynamic>;
    final byteOffset = bufferView['byteOffset'] as int? ?? 0;
    final byteLength = bufferView['byteLength'] as int;

    final bufferIndex = bufferView['buffer'] as int? ?? 0;
    if (bufferIndex < 0 || bufferIndex >= buffers.length || buffers[bufferIndex] == null) {
      throw FormatException(
        'glTF bufferView $bufferViewIndex references buffer $bufferIndex, '
        'which was not loaded (${buffers.length} buffer(s) available).',
      );
    }
    final buffer = buffers[bufferIndex]!;
    if (byteOffset < 0 || byteOffset + byteLength > buffer.length) {
      throw FormatException(
        'glTF bufferView $bufferViewIndex (offset $byteOffset, length $byteLength) '
        'is out of bounds for buffer $bufferIndex (${buffer.length} bytes).',
      );
    }
    return buffer.sublist(byteOffset, byteOffset + byteLength);
  }
}
