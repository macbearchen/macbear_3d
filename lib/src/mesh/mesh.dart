import 'dart:convert';

// Macbear3D engine
import '../m3_internal.dart';
import 'obj_loader.dart';
import 'animator.dart';

class M3SubMesh {
  /// The material properties (textures, colors, etc.)
  M3Material mtr;

  /// The geometric data (vertices, indices, etc.)
  M3Geom geom;

  Matrix4 localMatrix = Matrix4.identity();

  /// The index of the glTF node this submesh is associated with, used for node animations.
  int? nodeIndex;

  /// The skin deforming this submesh, or null for rigid submeshes.
  /// Per-submesh so multi-character files route each character to
  /// its own bone palette.
  M3Skin? skin;

  /// World bounding volume (AABB and Sphere) for culling
  final M3Bounding worldBounding = M3Bounding();

  M3SubMesh(this.geom, {M3Material? material}) : mtr = material ?? M3Material();
}

/// A light instance extracted from a glTF `KHR_lights_punctual` node.
class M3GltfLight {
  final GltfLight definition;
  final int nodeIndex;
  final Matrix4 localMatrix;

  M3GltfLight({required this.definition, required this.nodeIndex, required this.localMatrix});

  M3GltfLight clone() => M3GltfLight(definition: definition, nodeIndex: nodeIndex, localMatrix: localMatrix.clone());
}

/// Skeletal animation skin data containing bone matrices and inverse bind matrices.
///
/// Bone matrices represent the current pose of the character, while
/// inverse bind matrices transform vertices from model space to bone space.
class M3Skin {
  /// The current transformation matrices for each joint/bone.
  final List<Matrix4> boneMatrices;

  /// The inverse bind matrices for each joint, used in vertex skinning.
  final List<Matrix4>? inverseBindMatrices;

  /// The nodes associated with each joint (for tracking hierarchical transforms).
  final List<GltfNode>? jointNodes;

  /// Creates a skin for a specified number of bones.
  M3Skin(int boneCount, {this.inverseBindMatrices, this.jointNodes})
    : boneMatrices = List.generate(boneCount, (_) => Matrix4.identity());

  /// Returns the total number of bones in this skin.
  int get boneCount => boneMatrices.length;

  /// Updates the bone matrices based on the current transforms of the joint nodes.
  ///
  /// The [meshWorldMatrix] is the world-space transform of the mesh node itself.
  /// We need its inverse to transform the calculated joint world matrices back into
  /// the mesh's local space. This is essential because the vertex shader will
  /// apply the model's world transform (via the MVP matrix).
  ///
  /// Transformation flow for a vertex:
  /// `Vertex (Mesh Local) -> [IBM] -> Joint Bind Space -> [Joint World] -> World Space -> [Mesh World Inv] -> Mesh Local (deformed)`
  void update(Matrix4? meshWorldMatrix) {
    if (jointNodes == null) return;

    // By default, we assume the mesh matches the entity's local origin (Identity).
    // The inverse is used to "cancel out" the world matrix that the shader will re-apply.
    final meshWorldInv = meshWorldMatrix != null ? Matrix4.inverted(meshWorldMatrix) : Matrix4.identity();

    for (int i = 0; i < boneCount; i++) {
      final jointNode = jointNodes![i];
      final ibm = inverseBindMatrices != null ? inverseBindMatrices![i] : Matrix4.identity();

      // BoneMatrix = MeshWorldInverse * JointWorldMatrix * InverseBindMatrix
      // This transforms vertices from MeshLocal -> JointLocal(Bind) -> JointWorld -> MeshLocal
      boneMatrices[i].setFrom(meshWorldInv * jointNode.worldMatrix * ibm);
    }
  }

  /// Creates a copy of this skin pointing to a new set of joint nodes.
  M3Skin clone(List<GltfNode> newNodes) {
    return M3Skin(
      boneCount,
      inverseBindMatrices: inverseBindMatrices?.map((m) => m.clone()).toList(),
      jointNodes: newNodes,
    );
  }
}

/// A 3D mesh object that combines geometry, material properties, and optional skin for animation.
///
/// This class acts as the primary container for a renderable 3D object and supports
/// loading from various file formats (.obj, .gltf, .glb).
class M3Mesh {
  String name = "mesh";

  /// sub-meshes array
  List<M3SubMesh> subMeshes = [];

  /// Optional initial transform from glTF mesh node.
  Matrix4 initMatrix = Matrix4.identity();

  /// All skins used by this mesh's submeshes, in first-use order.
  /// One entry per distinct glTF skin referenced by a mesh node;
  /// submeshes sharing a skin share the instance.
  List<M3Skin> skins = [];

  /// The first skin, for compatibility. Setting it replaces the
  /// skin list with just that skin (or empty for null) and re-points
  /// submeshes that used the previous first skin.
  M3Skin? get skin => skins.isEmpty ? null : skins.first;
  set skin(M3Skin? value) {
    final old = skin;
    skins = value == null ? [] : [value];
    for (final sub in subMeshes) {
      if (identical(sub.skin, old)) sub.skin = value;
    }
  }

  /// Scene root node indices this mesh was built from (for clone).
  List<int>? sceneRoots;

  /// Lights extracted from glTF `KHR_lights_punctual` nodes.
  List<M3GltfLight> lights = [];

  /// Optional animator for playing back animations.
  M3Animator? animator;

  /// The skeletal hierarchy nodes for this mesh instance.
  List<GltfNode>? nodes;

  /// Creates a mesh from the given geometry and optional material.
  M3Mesh(M3Geom? geom, {M3Material? material}) {
    if (geom != null) {
      subMeshes.add(M3SubMesh(geom, material: material));
    }
  }

  /// Creates an [M3Mesh] from [text] with one [M3SubMesh] (and [M3TextGeom]) per character.
  ///
  /// Each character's geometry is positioned via [M3SubMesh.localMatrix] using
  /// the font's advance width, and all submeshes share [material] (or a default
  /// material if omitted). Repeated characters share the same [M3TextGeom] instance.
  static M3Mesh fromText(
    String text,
    M3TrueTypeParser parser, {
    double size = 1.0,
    double depth = 0.2,
    int curveSubdivisions = 3,
    double creaseAngle = 40.0,
    M3Material? material,
  }) {
    final mesh = M3Mesh(null)..name = text;
    final sharedMtr = material ?? M3Material();
    final geomCache = <int, M3TextGeom>{};
    double cursorX = 0.0;

    for (int i = 0; i < text.length; i++) {
      final charCode = text.codeUnitAt(i);
      final glyphIndex = parser.getGlyphIndex(charCode);
      final advance = parser.getAdvanceWidth(glyphIndex) * size;

      if (charCode != 32) {
        final geom = geomCache.putIfAbsent(
          charCode,
          () => M3TextGeom(
            text[i],
            parser,
            size: size,
            depth: depth,
            curveSubdivisions: curveSubdivisions,
            creaseAngle: creaseAngle,
          ),
        );
        if (geom.vertexCount > 0) {
          final sub = M3SubMesh(geom, material: sharedMtr)..localMatrix = Matrix4.translationValues(cursorX, 0.0, 0.0);
          mesh.subMeshes.add(sub);
        }
      }

      cursorX += advance;
    }

    return mesh;
  }

  /// Primary material for single-material meshes.
  M3Material? get material => subMeshes.isNotEmpty ? subMeshes[0].mtr : null;
  set material(M3Material? value) {
    if (subMeshes.isNotEmpty && value != null) {
      subMeshes[0].mtr = value;
    }
  }

  /// Loads a model from a file path or URL.
  ///
  /// Automatically detects the file format by extension (.obj, .gltf, .glb)
  /// and the source (asset or remote URL).
  static Future<M3Mesh> load(String path, {M3DownloadProgressCallback? onProgress, int? scene}) async {
    // Centrally fetch raw bytes via ResourceManager
    final buffer = await M3ResourceManager.loadBuffer(path, onProgress: onProgress);
    if (buffer.lengthInBytes == 0) {
      M3Log.e('M3Mesh', 'Failed to load model: $path');
      final mtr = M3Material()..diffuseTexture = M3Texture.createWarningTexture();
      return M3Mesh(M3Resources.unitCube, material: mtr);
    }

    // Normalize extension for detection (ignoring URL query params)
    final ext = path.split('.').last.toLowerCase().split('?').first;

    if (ext == 'obj') {
      return _meshFromObj(utf8.decode(buffer.asUint8List()), path);
    } else if (ext == 'gltf' || ext == 'glb') {
      // glTF/GLB are parsed as JSON or binary documents
      final doc = await M3GltfLoader.loadFromBytes(buffer.asUint8List(), path);
      return _meshFromGltfDoc(doc, scene: scene);
    } else {
      throw UnsupportedError('Unsupported format: $ext');
    }
  }

  /// OBJ with `mtllib`/`usemtl`: one submesh per face group, MTL
  /// materials applied (Kd/Ks/Ke/Ns/d/map_Kd). A missing MTL or
  /// texture logs a warning and falls back to defaults rather
  /// than failing the whole model.
  static Future<M3Mesh> _meshFromObj(String text, String path) async {
    final data = M3ObjLoader.parseData(text, path);
    String resolve(String relative) {
      final slash = path.lastIndexOf('/');
      return slash < 0 ? relative : '${path.substring(0, slash + 1)}$relative';
    }

    final mtl = <String, M3MtlMaterial>{};
    for (final lib in data.materialLibraries) {
      try {
        final bytes = await M3ResourceManager.loadBuffer(resolve(lib));
        mtl.addAll(M3ObjLoader.parseMtlData(utf8.decode(bytes.asUint8List()), lib));
      } catch (e) {
        M3Log.w('M3Mesh', 'OBJ mtllib "$lib" not loaded ($e); using default materials');
      }
    }

    final mesh = M3Mesh(null);
    final groups = data.groups.isEmpty ? [M3ObjGroup(null, null, data.indices)] : data.groups;
    for (final group in groups) {
      final geom = M3ObjGeom(data.vertices, data.normals, data.uvs, group.indices);
      geom.name = group.name ?? path;
      final mtr = M3Material();
      final def = group.materialName == null ? null : mtl[group.materialName];
      if (def != null) {
        if (def.diffuse != null) {
          mtr.diffuse.setValues(def.diffuse![0], def.diffuse![1], def.diffuse![2], def.opacity);
        } else {
          mtr.diffuse.w = def.opacity;
        }
        if (def.opacity < 1.0) mtr.alphaMode = M3AlphaMode.blend;
        if (def.specular != null) {
          mtr.specular.setValues(def.specular![0], def.specular![1], def.specular![2]);
        }
        if (def.emissive != null) {
          mtr.emissive.setValues(def.emissive![0], def.emissive![1], def.emissive![2]);
        }
        if (def.shininess != null) mtr.shininess = def.shininess!.clamp(1, 128).toDouble();
        if (def.diffuseMap != null) {
          try {
            mtr.diffuseTexture = await M3Texture.fromPath(resolve(def.diffuseMap!), isSrgb: true);
          } catch (e) {
            M3Log.w('M3Mesh', 'OBJ map_Kd "${def.diffuseMap}" not loaded ($e)');
          }
        }
      }
      mesh.subMeshes.add(M3SubMesh(geom, material: mtr));
    }
    return mesh;
  }

  /// Internal helper to construct an [M3Mesh] from a parsed [GltfDocument].
  ///
  /// Currently only processes the first primitive of the first mesh in the document.
  static M3Mesh _meshFromGltfDoc(dynamic doc, {int? scene}) {
    // 1. Resolve scene roots and compute world matrices from them.
    // Nodes outside the selected scene are not rendered.
    final roots = (doc.sceneRoots(scene) as List<int>);
    final identity = Matrix4.identity();
    for (final rootIndex in roots) {
      doc.nodes[rootIndex].computeWorldMatrix(identity);
    }
    final reachable = <int>{};
    void collect(int index) {
      if (!reachable.add(index)) return;
      for (final child in doc.nodes[index].children as List<int>) {
        collect(child);
      }
    }

    for (final rootIndex in roots) {
      collect(rootIndex);
    }

    // Skins are built lazily, one per distinct skinIndex referenced
    // by a reachable mesh node, shared by its submeshes.
    final skinByIndex = <int, M3Skin>{};
    M3Skin? skinFor(int? skinIndex) {
      if (skinIndex == null || skinIndex >= doc.skins.length) return null;
      return skinByIndex.putIfAbsent(skinIndex, () {
        final gltfSkin = doc.skins[skinIndex];
        final ibm = gltfSkin.getInverseBindMatrices();
        final List<Matrix4>? inverseMatrices = ibm != null
            ? List.generate(gltfSkin.joints.length, (i) {
                return Matrix4.fromFloat32List(ibm.sublist(i * 16, i * 16 + 16));
              })
            : null;
        return M3Skin(
          gltfSkin.joints.length,
          inverseBindMatrices: inverseMatrices,
          jointNodes: (gltfSkin.joints as List<int>).map<GltfNode>((index) => doc.nodes[index] as GltfNode).toList(),
        );
      });
    }

    // 2. Process primitives and lights of reachable nodes
    final List<M3SubMesh> primitives = [];
    final List<M3GltfLight> lights = [];
    for (int i = 0; i < doc.nodes.length; i++) {
      if (!reachable.contains(i)) continue;
      final node = doc.nodes[i];
      if (node.lightIndex != null && node.lightIndex! < doc.lights.length) {
        lights.add(
          M3GltfLight(
            definition: doc.lights[node.lightIndex!] as GltfLight,
            nodeIndex: i,
            localMatrix: (node.worldMatrix as Matrix4).clone(),
          ),
        );
      }
      if (node.meshIndex != null && node.meshIndex! < doc.meshes.length) {
        final gltfMesh = doc.meshes[node.meshIndex!];
        for (final primitive in gltfMesh.primitives) {
          final gltfMat = (primitive.materialIndex != null && primitive.materialIndex! < doc.materials.length)
              ? doc.materials[primitive.materialIndex!]
              : null;
          final geom = M3GltfGeom.fromPrimitive(primitive, texCoordIndex: gltfMat?.effectiveTexCoord ?? 0);
          final mtr = gltfMat != null ? M3Material.fromGltf(gltfMat, doc) : M3Material();
          final subMesh = M3SubMesh(geom, material: mtr);
          subMesh.nodeIndex = i;
          subMesh.skin = skinFor(node.skinIndex as int?);

          if (node.skinIndex != null) {
            // Skinned submesh uses identity localMatrix (bone matrices handle the transforms relative to entity origin)
            subMesh.localMatrix = Matrix4.identity();
          } else {
            // Rigid submesh uses node's computed worldMatrix
            subMesh.localMatrix.setFrom(node.worldMatrix);
          }
          primitives.add(subMesh);
        }
      }
    }

    // Fallback: If no nodes reference any meshes directly, load primitives of the first mesh with identity
    if (primitives.isEmpty && doc.meshes.isNotEmpty) {
      final gltfMesh = doc.meshes[0];
      for (final primitive in gltfMesh.primitives) {
        final gltfMat = (primitive.materialIndex != null && primitive.materialIndex! < doc.materials.length)
            ? doc.materials[primitive.materialIndex!]
            : null;
        final geom = M3GltfGeom.fromPrimitive(primitive, texCoordIndex: gltfMat?.effectiveTexCoord ?? 0);
        final mtr = gltfMat != null ? M3Material.fromGltf(gltfMat, doc) : null;
        primitives.add(M3SubMesh(geom, material: mtr));
      }
    }

    final mesh = M3Mesh(null);
    mesh.skins = skinByIndex.values.toList();
    mesh.sceneRoots = roots;
    mesh.lights = lights;
    mesh.subMeshes = primitives;
    mesh.initMatrix = Matrix4.identity(); // Node transforms are flattened into submesh localMatrix
    mesh.nodes = doc.nodes;

    // 4. Initialize Animator
    if (doc.animations.isNotEmpty) {
      final nodeMap = {for (int i = 0; i < doc.nodes.length; i++) i: doc.nodes[i]};
      mesh.animator = M3Animator(
        (doc.animations as List).cast<GltfAnimation>(),
        nodeMap.cast<int, GltfNode>(),
        rootIndices: roots,
      );
    }

    return mesh;
  }

  /// Copies state from another mesh.
  /// Heavy resources like [subMeshes] are referenced, while transform and animator state are copied.
  void setFrom(M3Mesh other) {
    initMatrix.setFrom(other.initMatrix);
    // subMeshes are usually shared or setup during construction
    if (animator != null && other.animator != null) {
      animator!.playRate = other.animator!.playRate;
    }
  }

  /// Creates a deep copy of this mesh instance suitable for independent animation.
  /// Heavy resources like [geom] and materials are shared, while [skin], [animator],
  /// and skeletal [nodes] are duplicated.
  M3Mesh clone() {
    final Map<GltfNode, GltfNode> nodeCloneMap = {};
    final List<GltfNode>? clonedNodes = nodes?.map((n) {
      final cn = n.clone();
      nodeCloneMap[n] = cn;
      return cn;
    }).toList();

    final clonedSkinByOriginal = <M3Skin, M3Skin>{};
    M3Skin? cloneSkin(M3Skin? original) {
      if (original == null) return null;
      return clonedSkinByOriginal.putIfAbsent(
        original,
        () => original.clone(
          clonedNodes == null
              ? List<GltfNode>.of(original.jointNodes ?? [])
              : (original.jointNodes as List<GltfNode>).map((n) => nodeCloneMap[n]!).toList(),
        ),
      );
    }

    final clonedMesh = M3Mesh(null);
    clonedMesh.skins = skins.map((s) => cloneSkin(s)).whereType<M3Skin>().toList();
    clonedMesh.sceneRoots = sceneRoots;
    clonedMesh.lights = lights.map((l) => l.clone()).toList();
    for (final sub in subMeshes) {
      clonedMesh.subMeshes.add(
        M3SubMesh(sub.geom, material: sub.mtr)
          ..localMatrix.setFrom(sub.localMatrix)
          ..nodeIndex = sub.nodeIndex
          ..skin = cloneSkin(sub.skin),
      );
    }
    clonedMesh.nodes = clonedNodes;
    clonedMesh.setFrom(this);

    if (animator != null && clonedNodes != null) {
      final clonedNodeMap = {for (int i = 0; i < clonedNodes.length; i++) i: clonedNodes[i]};
      clonedMesh.animator = M3Animator(
        animator!.animations,
        clonedNodeMap,
        allNodes: clonedNodes,
        rootIndices: sceneRoots,
      );
      clonedMesh.animator!.copyStateFrom(animator!);
    }

    return clonedMesh;
  }

  /// Update the local transformations of rigid (non-skinned) submeshes from their associated glTF nodes.
  void updateSubMeshTransforms() {
    if (nodes == null) return;
    for (final subMesh in subMeshes) {
      if (subMesh.nodeIndex != null && subMesh.nodeIndex! < nodes!.length) {
        final node = nodes![subMesh.nodeIndex!];
        if (node.skinIndex == null) {
          subMesh.localMatrix.setFrom(node.worldMatrix);
        }
      }
    }
  }
}
