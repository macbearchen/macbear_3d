import 'dart:typed_data';
import '../gltf_accessor.dart';
import '../gltf_document.dart';

/// glTF Skin
class GltfSkin {
  final GltfDocument document;
  final String name;
  final int? inverseBindMatricesAccessor;
  final List<int> joints;

  GltfSkin({required this.document, required this.name, this.inverseBindMatricesAccessor, required this.joints});

  static GltfSkin parse(GltfDocument doc, Map<String, dynamic> json) {
    return GltfSkin(
      document: doc,
      name: json['name'] as String? ?? 'Skin',
      inverseBindMatricesAccessor: json['inverseBindMatrices'] as int?,
      joints: (json['joints'] as List<dynamic>).map((e) => e as int).toList(),
    );
  }

  Float32List? getInverseBindMatrices() {
    if (inverseBindMatricesAccessor == null) return null;
    return document.getFloatAccessor(inverseBindMatricesAccessor!);
  }
}

/// glTF Mesh
class GltfMesh {
  final GltfDocument document;
  final int index;
  final String name;
  final List<GltfPrimitive> primitives;

  GltfMesh._(this.document, this.index, this.name, this.primitives);

  static GltfMesh parse(GltfDocument doc, int index, Map<String, dynamic> json) {
    final name = json['name'] as String? ?? 'Mesh_$index';
    final primList = json['primitives'] as List<dynamic>? ?? [];
    final primitives = primList.asMap().entries.map((entry) {
      final primName = primList.length > 1 ? '${name}_${entry.key}' : name;
      return GltfPrimitive.parse(doc, entry.value as Map<String, dynamic>, name: primName);
    }).toList();
    return GltfMesh._(doc, index, name, primitives);
  }
}

/// glTF Primitive (一個 Mesh 可能有多個 Primitive)
class GltfPrimitive {
  final GltfDocument document;
  final String name;

  // Accessor indices
  final int? positionAccessor;
  final int? normalAccessor;
  final int? tangentAccessor;
  final Map<int, int> texCoordAccessors;
  final int? jointAccessor;
  final int? weightAccessor;
  final int? indicesAccessor;

  int? get texCoordAccessor => texCoordAccessors[0];

  // Primitive mode (4 = TRIANGLES)
  final int mode;

  // Material index
  final int? materialIndex;

  // Skin index
  final int? skinIndex;

  GltfPrimitive._({
    required this.document,
    this.name = 'Primitive',
    this.positionAccessor,
    this.normalAccessor,
    this.tangentAccessor,
    Map<int, int>? texCoordAccessors,
    this.jointAccessor,
    this.weightAccessor,
    this.indicesAccessor,
    this.mode = 4,
    this.materialIndex,
    this.skinIndex,
  }) : texCoordAccessors = texCoordAccessors ?? const {};

  static GltfPrimitive parse(GltfDocument doc, Map<String, dynamic> json, {String name = 'Primitive'}) {
    final attributes = json['attributes'] as Map<String, dynamic>? ?? {};
    final texCoords = <int, int>{};
    for (final entry in attributes.entries) {
      if (entry.key.startsWith('TEXCOORD_') && entry.value is int) {
        final idx = int.tryParse(entry.key.substring('TEXCOORD_'.length));
        if (idx != null) {
          texCoords[idx] = entry.value as int;
        }
      }
    }

    return GltfPrimitive._(
      document: doc,
      name: name,
      positionAccessor: attributes['POSITION'] as int?,
      normalAccessor: attributes['NORMAL'] as int?,
      tangentAccessor: attributes['TANGENT'] as int?,
      texCoordAccessors: texCoords,
      jointAccessor: attributes['JOINTS_0'] as int?,
      weightAccessor: attributes['WEIGHTS_0'] as int?,
      indicesAccessor: json['indices'] as int?,
      mode: json['mode'] as int? ?? 4,
      materialIndex: json['material'] as int?, // index into doc.materials
      skinIndex: json['skin'] as int?, // optional skin index
    );
  }

  /// 取得頂點位置資料
  Float32List? getPositions() {
    if (positionAccessor == null) return null;
    return document.getFloatAccessor(positionAccessor!);
  }

  /// 取得法向量資料
  Float32List? getNormals() {
    if (normalAccessor == null) return null;
    return document.getFloatAccessor(normalAccessor!);
  }

  /// 取得切線資料 (vec4: xyz = tangent direction, w = handedness ±1)
  Float32List? getTangents() {
    if (tangentAccessor == null) return null;
    return document.getFloatAccessor(tangentAccessor!);
  }

  /// 取得 UV 座標資料 (預設 TEXCOORD_0，若指定的 texCoordIndex 不存在則回退到 TEXCOORD_0)
  Float32List? getTexCoords([int texCoordIndex = 0]) {
    final accessor = texCoordAccessors[texCoordIndex] ?? texCoordAccessors[0];
    if (accessor == null) return null;
    return document.getFloatAccessor(accessor);
  }

  /// 取得骨骼索引資料
  Uint16List? getJoints() {
    if (jointAccessor == null) return null;
    return document.getUint16Accessor(jointAccessor!);
  }

  /// 取得骨骼權重資料
  Float32List? getWeights() {
    if (weightAccessor == null) return null;
    return document.getFloatAccessor(weightAccessor!);
  }

  /// 取得索引資料 (自動處理 UNSIGNED_BYTE/UNSIGNED_SHORT/UNSIGNED_INT)
  List<int>? getIndices() {
    if (indicesAccessor == null) return null;
    final componentType = document.getAccessorComponentType(indicesAccessor!);
    if (componentType == GltfAccessor.UNSIGNED_BYTE || componentType == GltfAccessor.UNSIGNED_SHORT) {
      return document.getUint16Accessor(indicesAccessor!).toList();
    } else if (componentType == GltfAccessor.UNSIGNED_INT) {
      return document.getUint32Accessor(indicesAccessor!).toList();
    }
    return null;
  }

  /// 取得頂點數量
  int get vertexCount {
    if (positionAccessor == null) return 0;
    return document.getAccessorCount(positionAccessor!);
  }
}
