import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:vector_math/vector_math.dart';

void main() {
  test('assignment marks dirty and updates world matrix', () {
    final node = M3Node();
    node.position = Vector3(5, 0, 0);
    expect(node.worldMatrix.getTranslation().x, 5);
  });

  test('in-place edit + markDirty updates world matrix (#9 option 2)', () {
    final node = M3Node();
    node.position = Vector3(1, 0, 0);
    expect(node.worldMatrix.getTranslation().x, 1);
    node.position.x = 7;
    node.markDirty();
    expect(node.worldMatrix.getTranslation().x, 7);
  });
}
