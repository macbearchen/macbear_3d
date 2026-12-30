import 'dart:typed_data';

// Macbear3D engine
import '../m3_internal.dart';

/// A WebGL framebuffer object for off-screen rendering (e.g., shadow maps).
///
/// Creates and manages a depth texture attached to a framebuffer.
class M3Framebuffer {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  final int frameW;
  final int frameH;

  late Framebuffer _fbo;
  Renderbuffer? _depthRenderbuffer;
  M3Texture? _colorTexture;
  M3Texture? _depthTexture;

  M3Texture get depthTexture => _depthTexture!;
  M3Texture get colorTexture => _colorTexture!;

  M3Framebuffer(this.frameW, this.frameH) {
    // Create FBO
    _fbo = gl.createFramebuffer();
    gl.bindFramebuffer(WebGL.FRAMEBUFFER, _fbo);
  }

  /// Create color texture
  M3Texture? createColorTexture({
    int target = WebGL.TEXTURE_2D,
    required bool mipmaps,
    int format = WebGL.SRGB8_ALPHA8,
  }) {
    final isCubemap = target == WebGL.TEXTURE_CUBE_MAP;
    final texTarget = isCubemap ? WebGL.TEXTURE_CUBE_MAP_POSITIVE_X : WebGL.TEXTURE_2D;
    final texName = isCubemap ? 'RTT_Cube' : 'RTT_2d';
    M3Texture tex = M3Texture(target: target, mipmaps: mipmaps, wrap: WebGL.CLAMP_TO_EDGE, internalFormat: format)
      ..name = "${texName}_${frameW}x$frameH"
      ..allocateStorage(frameW, frameH)
      ..attachToFramebuffer(WebGL.COLOR_ATTACHMENT0, texTarget);

    _colorTexture?.dispose();
    _colorTexture = tex;
    _checkStatus();
    return tex;
  }

  /// Create depth texture
  /// internal format: DEPTH_COMPONENT16, (DEPTH_COMPONENT24), DEPTH_COMPONENT32F
  /// with stencil format: DEPTH24_STENCIL8
  M3Texture createDepthTexture({int depthFormat = WebGL.DEPTH_COMPONENT24, bool isCompareRef = true}) {
    final attachment = switch (depthFormat) {
      WebGL.DEPTH24_STENCIL8 => WebGL.DEPTH_STENCIL_ATTACHMENT,
      WebGL.DEPTH32F_STENCIL8 => WebGL.DEPTH_STENCIL_ATTACHMENT,
      _ => WebGL.DEPTH_ATTACHMENT,
    };

    M3Texture tex = M3Texture(mipmaps: false, wrap: WebGL.CLAMP_TO_EDGE, internalFormat: depthFormat)
      ..name = 'RT_depth_${frameW}x$frameH'
      ..allocateStorage(frameW, frameH)
      ..attachToFramebuffer(attachment, WebGL.TEXTURE_2D);

    if (isCompareRef) {
      // depth-Z compare mode (for shadow maps)
      gl.texParameteri(WebGL.TEXTURE_2D, WebGL.TEXTURE_COMPARE_MODE, WebGL.COMPARE_REF_TO_TEXTURE);
      gl.texParameteri(WebGL.TEXTURE_2D, WebGL.TEXTURE_COMPARE_FUNC, WebGL.LESS);
    } else {
      // sampleable depth texture (e.g. for scene depth buffer / soft particles / water edge)
      gl.texParameteri(WebGL.TEXTURE_2D, WebGL.TEXTURE_COMPARE_MODE, WebGL.NONE);
      gl.texParameteri(WebGL.TEXTURE_2D, WebGL.TEXTURE_MIN_FILTER, WebGL.NEAREST);
      gl.texParameteri(WebGL.TEXTURE_2D, WebGL.TEXTURE_MAG_FILTER, WebGL.NEAREST);
    }

    _depthTexture?.dispose();
    _depthTexture = tex;
    _checkStatus();
    return tex;
  }

  /// Create depth renderbuffer: DEPTH_COMPONENT24, (DEPTH24_STENCIL8)
  void createDepthRenderbuffer({int format = WebGL.DEPTH24_STENCIL8}) {
    _depthRenderbuffer = gl.createRenderbuffer();
    gl.bindRenderbuffer(WebGL.RENDERBUFFER, _depthRenderbuffer!);
    gl.renderbufferStorage(WebGL.RENDERBUFFER, format, frameW, frameH);

    final attachment = switch (format) {
      WebGL.DEPTH24_STENCIL8 => WebGL.DEPTH_STENCIL_ATTACHMENT,
      _ => WebGL.DEPTH_ATTACHMENT,
    };
    gl.framebufferRenderbuffer(WebGL.FRAMEBUFFER, attachment, WebGL.RENDERBUFFER, _depthRenderbuffer!);

    _checkStatus();
  }

  /// True when the FBO is complete and renderable.
  bool get isComplete => gl.checkFramebufferStatus(WebGL.FRAMEBUFFER) == WebGL.FRAMEBUFFER_COMPLETE;

  void _checkStatus() {
    final status = gl.checkFramebufferStatus(WebGL.FRAMEBUFFER);
    if (status != WebGL.FRAMEBUFFER_COMPLETE) {
      final msg = switch (status) {
        WebGL.FRAMEBUFFER_INCOMPLETE_ATTACHMENT => 'missing attachment',
        WebGL.FRAMEBUFFER_INCOMPLETE_DIMENSIONS => 'incomplete dimensions',
        WebGL.FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT => 'incomplete missing attachment',
        WebGL.FRAMEBUFFER_UNSUPPORTED => 'unsupported',
        _ => '0x${status.toRadixString(16).toUpperCase()} unknown',
      };
      M3Log.e('Framebuffer', 'FBO error: $msg');
    }
  }

  /// Bind this FBO and set viewport size
  void bind() {
    gl.bindFramebuffer(WebGL.FRAMEBUFFER, _fbo);
    gl.viewport(0, 0, frameW, frameH);

    if (_colorTexture == null) {
      gl.drawBuffers(Uint32List.fromList([WebGL.NONE]));
    }
  }

  /// Blits the color attachment of this FBO into [dst] and rebinds this FBO.
  void blitColorTo(M3Framebuffer dst) {
    gl.bindFramebuffer(WebGL.READ_FRAMEBUFFER, _fbo);
    gl.bindFramebuffer(WebGL.DRAW_FRAMEBUFFER, dst._fbo);
    gl.blitFramebuffer(0, 0, frameW, frameH, 0, 0, dst.frameW, dst.frameH, WebGL.COLOR_BUFFER_BIT, WebGL.NEAREST);
    gl.bindFramebuffer(WebGL.FRAMEBUFFER, _fbo);
    gl.viewport(0, 0, frameW, frameH);
  }

  void dispose() {
    _colorTexture?.dispose();
    _depthTexture?.dispose();
    if (_depthRenderbuffer != null) gl.deleteRenderbuffer(_depthRenderbuffer!);
    gl.deleteFramebuffer(_fbo);
  }
}
