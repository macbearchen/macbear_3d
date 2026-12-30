// Macbear3D engine
import '../m3_internal.dart';

/// Controls how a depth attachment is created for an [M3RenderTarget].
enum M3DepthMode {
  /// No depth attachment.
  ///
  /// Use for post-process / bloom / compositing passes that only
  /// need the colour texture and never test depth.
  none,

  /// Depth stored in a **Renderbuffer** (non-sampleable, fastest).
  ///
  /// The GPU can read/write depth for hidden-surface removal, but the
  /// depth data **cannot** be sampled in a shader.  Ideal for normal
  /// opaque scene passes, mirrors, reflections, and refractions.
  renderBuffer,

  /// Depth stored in a **Texture** (sampleable, RenderToTexture).
  ///
  /// Allows the depth buffer to be read as a sampler2D / sampler2DShadow
  /// in subsequent shader passes.  Required for shadow maps, SSAO,
  /// depth-of-field, and other effects that reconstruct position from depth.
  renderTexture,
}

class M3RenderTarget {
  late M3Framebuffer _framebuffer;

  /// Width of the render target in pixels (after [renderScale] applied).
  int get width => texture.texW;

  /// Height of the render target in pixels (after [renderScale] applied).
  int get height => texture.texH;

  final bool _useMipmaps;
  final int _colorFormat;
  double _renderScale;

  /// The colour texture written to by this render target.
  M3Texture get texture => _framebuffer.colorTexture;

  /// When [depthMode] is [M3DepthMode.renderTexture], the depth data is
  /// also available as a sampleable texture; otherwise `null`.
  M3Texture? get depthTexture => _framebuffer.depthTexture;

  /// How the depth attachment is allocated for this target.
  /// See [M3DepthMode] for the three options.
  final M3DepthMode depthMode;

  M3RenderTarget(
    int width,
    int height, {
    required bool mipmaps,
    int format = WebGL.RGBA8,
    double renderScale = 0.5,
    this.depthMode = M3DepthMode.renderBuffer,
  }) : _useMipmaps = mipmaps,
       _colorFormat = format,
       _renderScale = renderScale {
    assert(renderScale > 0 && renderScale <= 1.0);
    width = max((width * _renderScale).toInt(), 2);
    height = max((height * _renderScale).toInt(), 2);
    _framebuffer = _createWithFallback(width, height);
  }

  /// Format fallback chains: HDR formats are not color-renderable
  /// everywhere (RGBA16F needs EXT_color_buffer_float on some
  /// WebGL2/ANGLE stacks). Try the requested format, degrade to
  /// the next renderable one instead of leaving an incomplete FBO.
  static const _fallbacks = <int, List<int>>{
    WebGL.RGBA16F: [WebGL.RGBA16F, WebGL.R11F_G11F_B10F, WebGL.RGBA8],
    WebGL.R11F_G11F_B10F: [WebGL.R11F_G11F_B10F, WebGL.RGBA16F, WebGL.RGBA8],
    WebGL.R32F: [WebGL.R32F, WebGL.R16F, WebGL.RGBA8],
  };

  M3Framebuffer _createWithFallback(int width, int height) {
    final chain = _fallbacks[_colorFormat] ?? [_colorFormat];
    for (final format in chain) {
      final fb = M3Framebuffer(width, height)..createColorTexture(mipmaps: _useMipmaps, format: format);
      _framebuffer = fb;
      _attachDepth();
      if (fb.isComplete) {
        if (format != _colorFormat) {
          M3Log.w(
            'RenderTarget',
            'format 0x${_colorFormat.toRadixString(16)} not renderable, '
                'using 0x${format.toRadixString(16)}',
          );
        }
        return fb;
      }
      fb.dispose();
    }
    // Last resort already tried; recreate so callers have an object
    // and the incomplete status is logged by _checkStatus.
    final fb = M3Framebuffer(width, height)..createColorTexture(mipmaps: _useMipmaps, format: WebGL.RGBA8);
    _framebuffer = fb;
    _attachDepth();
    return fb;
  }

  void _attachDepth() {
    switch (depthMode) {
      case M3DepthMode.renderBuffer:
        _framebuffer.createDepthRenderbuffer();
      case M3DepthMode.renderTexture:
        _framebuffer.createDepthTexture(depthFormat: WebGL.DEPTH_COMPONENT32F, isCompareRef: false);
        if (!_framebuffer.isComplete) {
          _framebuffer.createDepthTexture(depthFormat: WebGL.DEPTH_COMPONENT24, isCompareRef: false);
        }
      case M3DepthMode.none:
        break;
    }
  }

  void setRenderScale(double scale) {
    assert(scale > 0 && scale <= 1.0);
    _renderScale = scale;

    resize(M3AppEngine.instance.appWidth, M3AppEngine.instance.appHeight);
  }

  /// Recreates framebuffer attachments to match the new [width]/[height]
  /// (before [renderScale] is applied).  No-ops if the resolved size is
  /// unchanged.
  void resize(int width, int height) {
    width = max((width * _renderScale).toInt(), 2);
    height = max((height * _renderScale).toInt(), 2);
    if (width == this.width && height == this.height) return;

    dispose();
    _framebuffer = _createWithFallback(width, height);
  }

  void bind() {
    _framebuffer.bind();
  }

  /// Blits this target's colour buffer into [dst] and regenerates [dst] mipmaps
  /// when [dst] was created with mipmaps enabled.
  void blitColorTo(M3RenderTarget dst) {
    _framebuffer.blitColorTo(dst._framebuffer);
    if (dst._useMipmaps) {
      dst.texture.generateMipmap();
    }
  }

  void dispose() {
    _framebuffer.dispose();
  }
}

/// render target manager
class _TargetSpec {
  final bool mipmaps;
  final M3DepthMode depthMode;
  final int format;
  final double renderScale;
  const _TargetSpec(this.mipmaps, this.depthMode, this.format, this.renderScale);
}

class M3RenderTargetManager {
  final Map<String, M3RenderTarget> _targets = {};

  int _viewportWidth = 0;
  int _viewportHeight = 0;

  /// Target definitions. Allocation is lazy (#22): a target is
  /// created on first [get], not at init/resize, so scenes that
  /// never use bloom/DOF/mirror/etc. don't pay GPU memory for them.
  static const _specs = <String, _TargetSpec>{
    'scene': _TargetSpec(false, M3DepthMode.renderTexture, WebGL.RGBA16F, 1.0),
    'sceneColor': _TargetSpec(true, M3DepthMode.none, WebGL.RGBA16F, 1.0),
    'sceneDepth': _TargetSpec(false, M3DepthMode.none, WebGL.R32F, 1.0),
    'mirror': _TargetSpec(true, M3DepthMode.renderBuffer, WebGL.RGBA8, 0.5),
    'reflection': _TargetSpec(false, M3DepthMode.renderBuffer, WebGL.RGBA8, 0.5),
    'bloom_ping': _TargetSpec(false, M3DepthMode.none, WebGL.R11F_G11F_B10F, 0.5),
    'bloom_pong': _TargetSpec(false, M3DepthMode.none, WebGL.R11F_G11F_B10F, 0.5),
    'dof': _TargetSpec(false, M3DepthMode.none, WebGL.RGBA16F, 1.0),
    'ldr_post': _TargetSpec(false, M3DepthMode.none, WebGL.RGBA8, 1.0),
  };

  /// Records viewport size; resizes only already-allocated targets.
  void resize(int width, int height) {
    if (_viewportWidth == width && _viewportHeight == height) return;
    _viewportWidth = width;
    _viewportHeight = height;
    for (final rt in _targets.values) {
      rt.resize(width, height);
    }
  }

  M3RenderTarget get(String key) {
    final existing = _targets[key];
    if (existing != null) return existing;
    final spec = _specs[key];
    assert(spec != null, 'Unknown RenderTarget $key.');
    assert(_viewportWidth > 0, 'RenderTarget $key requested before resize/init.');
    final rt = M3RenderTarget(
      _viewportWidth,
      _viewportHeight,
      mipmaps: spec!.mipmaps,
      format: spec.format,
      depthMode: spec.depthMode,
      renderScale: spec.renderScale,
    );
    _targets[key] = rt;
    return rt;
  }

  void dispose() {
    for (var rt in _targets.values) {
      rt.dispose();
    }
    _targets.clear();
    // Reset cached size so re-init at the same size recreates targets
    // instead of early-returning in resize() with an empty map.
    _viewportWidth = 0;
    _viewportHeight = 0;
  }
}
