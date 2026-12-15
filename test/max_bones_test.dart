import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/program/program.dart';

void main() {
  group('M3Program.maxBones experiment switch', () {
    tearDown(() => M3Program.maxBones = 32);

    test('defaults to 32', () {
      expect(M3Program.maxBones, 32);
    });

    test('accepts 32, 48, 64', () {
      for (final v in [32, 48, 64]) {
        M3Program.maxBones = v;
        expect(M3Program.maxBones, v);
      }
    });

    test('rejects other values', () {
      expect(() => M3Program.maxBones = 16, throwsArgumentError);
      expect(() => M3Program.maxBones = 128, throwsArgumentError);
    });

    test('uniform budget vs ES 3.0 guaranteed 256 vertex vectors', () {
      // Worst-case skinning program (water + CSM shadow).
      expect(M3Program.vertexUniformVectorsWorstCase(32), 156);
      expect(M3Program.vertexUniformVectorsWorstCase(48), 220);
      expect(M3Program.vertexUniformVectorsWorstCase(64), 284);
      expect(M3Program.vertexUniformVectorsWorstCase(48), lessThanOrEqualTo(256));
      expect(M3Program.vertexUniformVectorsWorstCase(64), greaterThan(256));
    });
  });
}
