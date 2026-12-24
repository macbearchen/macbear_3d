// ignore_for_file: constant_identifier_names
import 'dart:typed_data';

/// glTF Accessor 工具類別
/// 用於從 BufferView 中讀取特定類型的資料
///
/// Handles the full accessor model: interleaved attributes
/// (`bufferView.byteStride`), normalized integer attributes, sparse
/// accessors, accessors without a bufferView (all zeros), and
/// bufferViews referencing any buffer in [buffers] — not just
/// buffer 0. Tightly-packed float/ushort/uint accessors still return
/// zero-copy views into the buffer; everything else is deinterleaved
/// / converted into a fresh list. Out-of-bounds or malformed
/// accessors throw a descriptive [FormatException] instead of
/// returning garbage or a raw [RangeError].
class GltfAccessor {
  // Component types
  static const int BYTE = 5120;
  static const int UNSIGNED_BYTE = 5121;
  static const int SHORT = 5122;
  static const int UNSIGNED_SHORT = 5123;
  static const int UNSIGNED_INT = 5125;
  static const int FLOAT = 5126;

  static int _componentSize(int componentType) {
    switch (componentType) {
      case BYTE:
      case UNSIGNED_BYTE:
        return 1;
      case SHORT:
      case UNSIGNED_SHORT:
        return 2;
      case UNSIGNED_INT:
      case FLOAT:
        return 4;
      default:
        throw FormatException('Unsupported glTF accessor componentType: $componentType');
    }
  }

  static int _getComponentCount(String type) {
    switch (type) {
      case 'SCALAR':
        return 1;
      case 'VEC2':
        return 2;
      case 'VEC3':
        return 3;
      case 'VEC4':
        return 4;
      case 'MAT2':
        return 4;
      case 'MAT3':
        return 9;
      case 'MAT4':
        return 16;
      default:
        throw FormatException('Unsupported glTF accessor type: $type');
    }
  }

  /// Resolves and bounds-checks the byte range an accessor reads.
  ///
  /// Returns null when the accessor has no bufferView (spec: values
  /// are all zero, possibly with sparse overrides).
  static _AccessorSource? _resolve(
    Map<String, dynamic> gltf,
    List<Uint8List?> buffers,
    int accessorIndex,
    Map<String, dynamic> accessor,
  ) {
    final bufferViewIndex = accessor['bufferView'] as int?;
    if (bufferViewIndex == null) return null;

    final bufferViews = gltf['bufferViews'] as List<dynamic>?;
    if (bufferViews == null || bufferViewIndex < 0 || bufferViewIndex >= bufferViews.length) {
      throw FormatException('glTF accessor $accessorIndex references missing bufferView $bufferViewIndex.');
    }
    final bufferView = bufferViews[bufferViewIndex] as Map<String, dynamic>;
    final bufferIndex = bufferView['buffer'] as int? ?? 0;
    if (bufferIndex < 0 || bufferIndex >= buffers.length || buffers[bufferIndex] == null) {
      throw FormatException(
        'glTF accessor $accessorIndex references buffer $bufferIndex, '
        'which was not loaded (${buffers.length} buffer(s) available).',
      );
    }
    final buffer = buffers[bufferIndex]!;
    final viewOffset = bufferView['byteOffset'] as int? ?? 0;
    final viewLength = bufferView['byteLength'] as int?;
    if (viewLength == null || viewOffset < 0 || viewOffset + viewLength > buffer.length) {
      throw FormatException(
        'glTF bufferView $bufferViewIndex (offset $viewOffset, length $viewLength) '
        'is out of bounds for buffer $bufferIndex (${buffer.length} bytes).',
      );
    }

    final componentType = accessor['componentType'] as int;
    final type = accessor['type'] as String;
    final componentCount = _getComponentCount(type);
    // glTF column padding: MAT2/MAT3 columns are padded to a
    // multiple of 4 bytes (e.g. MAT3 of SHORT: 6 -> 8 bytes/col).
    final columns = switch (type) {
      'MAT2' => 2,
      'MAT3' => 3,
      'MAT4' => 4,
      _ => 1,
    };
    final rows = componentCount ~/ columns;
    final compSize = _componentSize(componentType);
    final columnBytes = columns == 1 ? rows * compSize : ((rows * compSize + 3) ~/ 4) * 4;
    final elementSize = columnBytes * columns;
    final count = accessor['count'] as int;
    final stride = bufferView['byteStride'] as int? ?? elementSize;
    if (stride < elementSize) {
      throw FormatException(
        'glTF bufferView $bufferViewIndex byteStride $stride is smaller than '
        'the accessor element size $elementSize.',
      );
    }
    final accessorOffset = accessor['byteOffset'] as int? ?? 0;
    final needed = count == 0 ? 0 : accessorOffset + stride * (count - 1) + elementSize;
    if (accessorOffset < 0 || needed > viewLength) {
      throw FormatException(
        'glTF accessor $accessorIndex needs $needed bytes but bufferView '
        '$bufferViewIndex is $viewLength bytes.',
      );
    }
    return _AccessorSource(
      buffer: buffer,
      start: viewOffset + accessorOffset,
      stride: stride,
      elementSize: elementSize,
      componentType: componentType,
      componentCount: componentCount,
      count: count,
      columns: columns,
      columnBytes: columnBytes,
    );
  }

  /// Reads one raw component as a double (before normalization).
  static double _readRaw(ByteData data, int offset, int componentType) {
    switch (componentType) {
      case BYTE:
        return data.getInt8(offset).toDouble();
      case UNSIGNED_BYTE:
        return data.getUint8(offset).toDouble();
      case SHORT:
        return data.getInt16(offset, Endian.little).toDouble();
      case UNSIGNED_SHORT:
        return data.getUint16(offset, Endian.little).toDouble();
      case UNSIGNED_INT:
        return data.getUint32(offset, Endian.little).toDouble();
      case FLOAT:
        return data.getFloat32(offset, Endian.little);
      default:
        throw FormatException('Unsupported glTF accessor componentType: $componentType');
    }
  }

  /// Converts a raw integer component to its normalized float value.
  static double _normalize(double value, int componentType) {
    switch (componentType) {
      case BYTE:
        final v = value / 127.0;
        return v < -1.0 ? -1.0 : v;
      case UNSIGNED_BYTE:
        return value / 255.0;
      case SHORT:
        final v = value / 32767.0;
        return v < -1.0 ? -1.0 : v;
      case UNSIGNED_SHORT:
        return value / 65535.0;
      case UNSIGNED_INT:
        return value / 4294967295.0;
      default:
        return value;
    }
  }

  /// Applies sparse overrides onto [out] (already filled with the
  /// base values, or zeros when there is no bufferView).
  static void _applySparse(
    Map<String, dynamic> gltf,
    List<Uint8List?> buffers,
    int accessorIndex,
    Map<String, dynamic> accessor,
    List<double> out,
    bool normalized,
  ) {
    final sparse = accessor['sparse'] as Map<String, dynamic>?;
    if (sparse == null) return;
    final sparseCount = sparse['count'] as int;
    final componentType = accessor['componentType'] as int;
    final componentCount = _getComponentCount(accessor['type'] as String);
    final total = accessor['count'] as int;

    // Sparse indices: a tightly-packed integer accessor-like block.
    final indicesDef = sparse['indices'] as Map<String, dynamic>;
    final indicesType = indicesDef['componentType'] as int;
    if (indicesType != UNSIGNED_BYTE && indicesType != UNSIGNED_SHORT && indicesType != UNSIGNED_INT) {
      throw FormatException(
        'glTF accessor $accessorIndex sparse indices componentType $indicesType is not unsigned integer.',
      );
    }
    final indices = _readSparseBlock(gltf, buffers, accessorIndex, indicesDef, sparseCount, 1, indicesType);
    final valuesDef = sparse['values'] as Map<String, dynamic>;
    final values = _readSparseBlock(
      gltf,
      buffers,
      accessorIndex,
      valuesDef,
      sparseCount,
      componentCount,
      componentType,
    );

    for (int i = 0; i < sparseCount; i++) {
      final target = indices[i].toInt();
      if (target < 0 || target >= total) {
        throw FormatException('glTF accessor $accessorIndex sparse index $target is out of range (count $total).');
      }
      for (int c = 0; c < componentCount; c++) {
        final raw = values[i * componentCount + c];
        out[target * componentCount + c] = normalized ? _normalize(raw, componentType) : raw;
      }
    }
  }

  /// Reads a sparse indices/values block: `{bufferView, byteOffset}`
  /// of tightly-packed components. Bounds-checked like an accessor.
  static List<double> _readSparseBlock(
    Map<String, dynamic> gltf,
    List<Uint8List?> buffers,
    int accessorIndex,
    Map<String, dynamic> def,
    int count,
    int componentCount,
    int componentType,
  ) {
    final fakeAccessor = <String, dynamic>{
      'bufferView': def['bufferView'],
      'byteOffset': def['byteOffset'] ?? 0,
      'componentType': componentType,
      'count': count,
      'type': switch (componentCount) {
        1 => 'SCALAR',
        2 => 'VEC2',
        3 => 'VEC3',
        4 => 'VEC4',
        _ => throw FormatException('glTF sparse accessor with $componentCount components is not supported.'),
      },
    };
    // Sparse blocks are tightly packed by spec; a byteStride on the
    // referenced bufferView must not apply. Temporarily resolve with
    // a stride-free view by checking element size directly.
    final source = _resolve(gltf, buffers, accessorIndex, fakeAccessor)!;
    final data = ByteData.sublistView(source.buffer);
    final compSize = _componentSize(componentType);
    return List<double>.generate(count * componentCount, (i) {
      final element = i ~/ componentCount;
      final comp = i % componentCount;
      // _resolve may have picked up a byteStride; sparse data is
      // defined tightly packed, so step by elementSize.
      return _readRaw(data, source.start + element * source.elementSize + comp * compSize, componentType);
    });
  }

  /// Core reader: every component as a double, normalization applied
  /// when the accessor declares it. Fast paths in the typed getters
  /// bypass this for tightly-packed data.
  static List<double> _readDoubles(Map<String, dynamic> gltf, List<Uint8List?> buffers, int accessorIndex) {
    final accessors = gltf['accessors'] as List<dynamic>?;
    if (accessors == null || accessorIndex < 0 || accessorIndex >= accessors.length) {
      throw FormatException('glTF accessor $accessorIndex does not exist.');
    }
    final accessor = accessors[accessorIndex] as Map<String, dynamic>;
    final componentType = accessor['componentType'] as int;
    final componentCount = _getComponentCount(accessor['type'] as String);
    final count = accessor['count'] as int;
    final normalized = accessor['normalized'] as bool? ?? false;
    final out = List<double>.filled(count * componentCount, 0.0);

    final source = _resolve(gltf, buffers, accessorIndex, accessor);
    if (source != null) {
      final data = ByteData.sublistView(source.buffer);
      final compSize = _componentSize(componentType);
      for (int i = 0; i < count; i++) {
        final elementStart = source.start + i * source.stride;
        final rows = componentCount ~/ source.columns;
        for (int c = 0; c < componentCount; c++) {
          final offset = elementStart + (c ~/ rows) * source.columnBytes + (c % rows) * compSize;
          final raw = _readRaw(data, offset, componentType);
          out[i * componentCount + c] = normalized ? _normalize(raw, componentType) : raw;
        }
      }
    }
    _applySparse(gltf, buffers, accessorIndex, accessor, out, normalized);
    return out;
  }

  /// Whether the accessor can be returned as a zero-copy typed view:
  /// tightly packed, matching component type, not normalized/sparse.
  static _AccessorSource? _tightSource(
    Map<String, dynamic> gltf,
    List<Uint8List?> buffers,
    int accessorIndex,
    int wantedComponentType,
  ) {
    final accessors = gltf['accessors'] as List<dynamic>?;
    if (accessors == null || accessorIndex < 0 || accessorIndex >= accessors.length) {
      throw FormatException('glTF accessor $accessorIndex does not exist.');
    }
    final accessor = accessors[accessorIndex] as Map<String, dynamic>;
    if (accessor['componentType'] != wantedComponentType) return null;
    if (accessor['normalized'] == true || accessor['sparse'] != null) return null;
    final source = _resolve(gltf, buffers, accessorIndex, accessor);
    if (source == null || source.stride != source.elementSize) return null;
    if (source.columnBytes * source.columns != source.componentCount * _componentSize(wantedComponentType)) return null;
    // Typed views need natural alignment within the backing buffer.
    final compSize = _componentSize(wantedComponentType);
    if ((source.buffer.offsetInBytes + source.start) % compSize != 0) return null;
    return source;
  }

  /// 取得 Float32List (用於 POSITION, NORMAL, TEXCOORD 等)
  ///
  /// Integer accessors are converted; `normalized` ones are scaled
  /// to [0, 1] / [-1, 1] per spec.
  static Float32List getFloatList(Map<String, dynamic> gltf, List<Uint8List?> buffers, int accessorIndex) {
    final tight = _tightSource(gltf, buffers, accessorIndex, FLOAT);
    if (tight != null) {
      return tight.buffer.buffer.asFloat32List(
        tight.buffer.offsetInBytes + tight.start,
        tight.count * tight.componentCount,
      );
    }
    return Float32List.fromList(_readDoubles(gltf, buffers, accessorIndex));
  }

  /// 取得 Uint16List (用於 indices, JOINTS_0)
  static Uint16List getUint16List(Map<String, dynamic> gltf, List<Uint8List?> buffers, int accessorIndex) {
    final tight = _tightSource(gltf, buffers, accessorIndex, UNSIGNED_SHORT);
    if (tight != null) {
      return tight.buffer.buffer.asUint16List(
        tight.buffer.offsetInBytes + tight.start,
        tight.count * tight.componentCount,
      );
    }
    final values = _readDoubles(gltf, buffers, accessorIndex);
    final out = Uint16List(values.length);
    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v < 0 || v > 65535 || v != v.roundToDouble()) {
        throw FormatException('glTF accessor $accessorIndex value $v does not fit in Uint16.');
      }
      out[i] = v.toInt();
    }
    return out;
  }

  /// 取得 Uint32List (用於 indices, UNSIGNED_INT)
  static Uint32List getUint32List(Map<String, dynamic> gltf, List<Uint8List?> buffers, int accessorIndex) {
    final tight = _tightSource(gltf, buffers, accessorIndex, UNSIGNED_INT);
    if (tight != null) {
      return tight.buffer.buffer.asUint32List(
        tight.buffer.offsetInBytes + tight.start,
        tight.count * tight.componentCount,
      );
    }
    final values = _readDoubles(gltf, buffers, accessorIndex);
    final out = Uint32List(values.length);
    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v < 0 || v > 4294967295 || v != v.roundToDouble()) {
        throw FormatException('glTF accessor $accessorIndex value $v does not fit in Uint32.');
      }
      out[i] = v.toInt();
    }
    return out;
  }
}

class _AccessorSource {
  final Uint8List buffer;
  final int start; // byte offset within [buffer]
  final int stride;
  final int elementSize;
  final int componentType;
  final int componentCount;
  final int count;
  final int columns;
  final int columnBytes;

  const _AccessorSource({
    required this.buffer,
    required this.start,
    required this.stride,
    required this.elementSize,
    required this.componentType,
    required this.componentCount,
    required this.count,
    this.columns = 1,
    this.columnBytes = 0,
  });
}
