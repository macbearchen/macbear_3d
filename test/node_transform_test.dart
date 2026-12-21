import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/macbear_3d.dart';
import 'package:vector_math/vector_math.dart';

void main() {
  test('position/rotation/scale getters return copies (#9)', () {
    final node = M3Node();
    node.position = Vector3(1, 2, 3);
    node.position.x = 99; // in-place edit of the copy: no effect
    expect(node.position.x, 1);

    node.scale = Vector3.all(2);
    node.scale.setValues(9, 9, 9);
    expect(node.scale.x, 2);

    final q = Quaternion.axisAngle(Vector3(0, 1, 0), 1.0);
    node.rotation = q;
    node.rotation.setFrom(Quaternion.identity());
    expect(node.rotation.y, closeTo(q.y, 1e-9));
  });

  test('assignment marks dirty and updates world matrix', () {
    final node = M3Node();
    node.position = Vector3(5, 0, 0);
    expect(node.worldMatrix.getTranslation().x, 5);
    node.position = Vector3(-3, 0, 0);
    expect(node.worldMatrix.getTranslation().x, -3);
  });
}
