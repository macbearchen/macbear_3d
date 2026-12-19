import 'package:flutter_test/flutter_test.dart';
import 'package:macbear_3d/src/util/platform/platform_info.dart';
// Native implementation directly: the regression is in its lazy
// glGetIntegerv resolution. (VM tests only; web uses the other impl.)
import 'package:macbear_3d/src/util/platform/platform_info_native.dart'
    as native_platform;

void main() {
  group('getGLCapability call order (#25)', () {
    test('does not throw before getGpuInfo has run', () {
      // Regression: _glGetIntegerv was `late` and only assigned inside
      // getGpuInfo(), so querying a capability first crashed with
      // LateInitializationError. On a host without a GLES library the
      // result is the -1 sentinel; with one it is a real value.
      // Either way it must not throw.
      final result =
          native_platform.getGLCapability(0x0D33 /* GL_MAX_TEXTURE_SIZE */);
      expect(result, isNotEmpty);
    });

    test('repeated calls are stable', () {
      final a = native_platform.getGLCapability(0x0D33 /* GL_MAX_TEXTURE_SIZE */);
      final b = native_platform.getGLCapability(0x0D33 /* GL_MAX_TEXTURE_SIZE */);
      expect(b, a);
    });
  });

  group('PlatformInfo.getGLInteger / getGLIntegerv', () {
    test('returns an int or -1 sentinel without throwing', () {
      final maxVectors =
          PlatformInfo.getGLInteger(0x8DFB /* GL_MAX_VERTEX_UNIFORM_VECTORS */);
      final list =
          PlatformInfo.getGLIntegerv(0x8DFB /* GL_MAX_VERTEX_UNIFORM_VECTORS */);
      expect(list, isNotEmpty);
      expect(maxVectors, list.first);
    });
  });
}
