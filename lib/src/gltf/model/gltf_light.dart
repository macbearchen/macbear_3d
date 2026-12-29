import 'dart:math' as math;
import 'package:vector_math/vector_math.dart';

/// Light type defined by the glTF `KHR_lights_punctual` extension.
enum GltfLightType { directional, point, spot }

/// glTF `KHR_lights_punctual` light definition.
class GltfLight {
  final String name;
  final GltfLightType type;
  final Vector3 color;
  final double intensity;
  final double? range;
  final double innerConeAngle; // radians
  final double outerConeAngle; // radians

  GltfLight({
    required this.name,
    required this.type,
    required this.color,
    required this.intensity,
    this.range,
    this.innerConeAngle = 0.0,
    this.outerConeAngle = math.pi / 4.0,
  });

  static GltfLight parse(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'point';
    final type = switch (typeStr) {
      'directional' => GltfLightType.directional,
      'spot' => GltfLightType.spot,
      _ => GltfLightType.point,
    };

    Vector3 color = Vector3.all(1.0);
    if (json['color'] is List) {
      final c = (json['color'] as List).cast<num>();
      if (c.length >= 3) {
        color = Vector3(c[0].toDouble(), c[1].toDouble(), c[2].toDouble());
      }
    }

    final intensity = (json['intensity'] as num?)?.toDouble() ?? 1.0;
    final range = (json['range'] as num?)?.toDouble();

    double innerConeAngle = 0.0;
    double outerConeAngle = math.pi / 4.0;
    final spot = json['spot'] as Map<String, dynamic>?;
    if (spot != null) {
      innerConeAngle = (spot['innerConeAngle'] as num?)?.toDouble() ?? 0.0;
      outerConeAngle = (spot['outerConeAngle'] as num?)?.toDouble() ?? (math.pi / 4.0);
    }

    return GltfLight(
      name: json['name'] as String? ?? '',
      type: type,
      color: color,
      intensity: intensity,
      range: range,
      innerConeAngle: innerConeAngle,
      outerConeAngle: outerConeAngle,
    );
  }
}
