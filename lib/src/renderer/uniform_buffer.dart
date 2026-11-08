// Macbear3D engine
import '../m3_internal.dart';

class M3UniformBuffer {
  static bool isSupport(M3Program prog) {
    final RenderingContext gl = M3AppEngine.instance.renderEngine.gl;

    // M3Capabilities.detect() 內
    bool supportsUbo = false;
    try {
      Float32List data = Float32List(16);

      final buf = gl.createBuffer();
      gl.bindBuffer(WebGL.UNIFORM_BUFFER, buf);
      gl.bufferData(WebGL.UNIFORM_BUFFER, toF32List(data), WebGL.DYNAMIC_DRAW);
      gl.bindBufferBase(WebGL.UNIFORM_BUFFER, 0, buf);

      final err = gl.getError();
      supportsUbo = err == WebGL.NO_ERROR;
      gl.bindBuffer(WebGL.UNIFORM_BUFFER, null);
      gl.deleteBuffer(buf);
    } catch (_) {
      supportsUbo = false; // binding 沒有對應方法
    }
    return supportsUbo;
  }
}
