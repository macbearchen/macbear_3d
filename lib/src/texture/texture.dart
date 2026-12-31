import 'dart:async';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart' hide Matrix4;

// Macbear3D engine
import '../m3_internal.dart' hide Colors;
import 'ktx_info.dart';

// parts for texture
part 'text_texture.dart';

/// WebGL texture wrapper supporting 2D and cubemap textures.
///
/// Provides methods for loading from assets, creating solid colors, and checkerboard patterns.
class M3Texture {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  // default white pixel 1x1
  static final List<int> _cubeMapFaceTargets = [
    WebGL.TEXTURE_CUBE_MAP_POSITIVE_X,
    WebGL.TEXTURE_CUBE_MAP_NEGATIVE_X,
    WebGL.TEXTURE_CUBE_MAP_POSITIVE_Y,
    WebGL.TEXTURE_CUBE_MAP_NEGATIVE_Y,
    WebGL.TEXTURE_CUBE_MAP_POSITIVE_Z,
    WebGL.TEXTURE_CUBE_MAP_NEGATIVE_Z,
  ];

  String name = "noname";
  WebGLTexture? _texture;
  int? _pendingWrap;
  Vector4? _pendingSolidColor;

  /// GL texture, created lazily on first use so constructing an
  /// M3Texture needs no GL context (unit tests, pre-init setup).
  WebGLTexture get texture {
    if (_texture == null) {
      _texture = gl.createTexture();
      setParameters(wrap: _pendingWrap);
      final solid = _pendingSolidColor;
      if (solid != null) {
        _pendingSolidColor = null;
        allocateStorage(1, 1);
        if (target == WebGL.TEXTURE_CUBE_MAP) {
          for (int i = 0; i < 6; i++) {
            _initColorPixel(solid, faceTarget: _cubeMapFaceTargets[i]);
          }
        } else {
          _initColorPixel(solid);
        }
      }
    }
    return _texture!;
  }

  int get glId => texture.id;
  final bool _useMipmaps;
  final int target; // GL_TEXTURE_2D, GL_TEXTURE_CUBE_MAP
  int texW = 32;
  int texH = 32;

  /// glTexStorage2D 的 levels 參數（完整 mip 鏈層數）
  int get mipLevelCount => _useMipmaps ? max(1, max(texW, texH).bitLength) : 1;

  /// 最大 mip 層索引（GL_TEXTURE_MAX_LEVEL 用）
  int get maxMipLevel => _useMipmaps ? (mipLevelCount - 1) : 0;

  /// GPU 內部格式（texStorage2D 使用）。
  /// 未壓縮格式：[WebGL.RGBA8]（預設）、[WebGL.SRGB8_ALPHA8]。
  /// 壓縮格式：傳入 KTX/ASTC 對應的 glFormat 常數。
  final int _internalFormat;

  /// 是否為 sRGB 色彩空間（由 _internalFormat 推導）。
  bool get isSrgb =>
      _internalFormat == WebGL.SRGB8_ALPHA8 ||
      (_internalFormat >= M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR &&
          _internalFormat <= M3GL.COMPRESSED_SRGB8_ALPHA8_ASTC_12x12_KHR);

  M3Texture({this.target = WebGL.TEXTURE_2D, bool mipmaps = true, int internalFormat = WebGL.RGBA8, int? wrap})
    : _useMipmaps = mipmaps,
      _internalFormat = internalFormat {
    _pendingWrap = wrap;
  }

  /// Create a texture from a WebGL texture.
  M3Texture.fromWebGLTexture(
    WebGLTexture texture, {
    required this.texW,
    required this.texH,
    bool mipmaps = false,
    this.target = WebGL.TEXTURE_2D,
    int internalFormat = WebGL.RGBA8,
  }) : _useMipmaps = mipmaps,
       _internalFormat = internalFormat {
    _texture = texture;
  }

  void setParameters({int? wrap, int? wrapS, int? wrapT}) {
    final bool isCubemap = target == WebGL.TEXTURE_CUBE_MAP;
    final int wrapMode = wrap ?? (isCubemap ? WebGL.CLAMP_TO_EDGE : WebGL.REPEAT);
    final int sMode = wrapS ?? wrapMode;
    final int tMode = wrapT ?? wrapMode;

    bind();
    // wrap: (s, t, r)
    gl.texParameteri(target, WebGL.TEXTURE_WRAP_S, sMode);
    gl.texParameteri(target, WebGL.TEXTURE_WRAP_T, tMode);
    if (isCubemap) {
      gl.texParameteri(target, WebGL.TEXTURE_WRAP_R, wrapMode);
    }

    if (!_useMipmaps) {
      gl.texParameteri(target, WebGL.TEXTURE_MAX_LEVEL, 0);
    }

    // filter: (min, mag) NEAREST, LINEAR, GL_LINEAR_MIPMAP_LINEAR
    int minFilter = _useMipmaps ? WebGL.LINEAR_MIPMAP_LINEAR : WebGL.LINEAR;
    int magFilter = WebGL.LINEAR;

    if (_internalFormat == WebGL.R32F) {
      // non-filter supported format : R32F
      minFilter = WebGL.NEAREST;
      magFilter = WebGL.NEAREST;
    }
    gl.texParameteri(target, WebGL.TEXTURE_MIN_FILTER, minFilter);
    gl.texParameteri(target, WebGL.TEXTURE_MAG_FILTER, magFilter);
    if (minFilter == WebGL.LINEAR_MIPMAP_LINEAR && target == WebGL.TEXTURE_2D) {
      gl.texParameterf(WebGL.TEXTURE_2D, WebGL.TEXTURE_MAX_ANISOTROPY_EXT, M3RenderEngine.anisotropy);
    }
    gl.pixelStorei(WebGL.UNPACK_ALIGNMENT, 1);
  }

  void allocateStorage(int width, int height) {
    texW = width;
    texH = height;
    bind(); // ensure this texture is bound before texStorage2D
    gl.texStorage2D(target, mipLevelCount, _internalFormat, width, height);
  }

  void dispose() {
    if (_texture != null) gl.deleteTexture(_texture!);
  }

  /// attach texture to framebuffer
  void attachToFramebuffer(int attachment, int texTarget) {
    gl.framebufferTexture2D(WebGL.FRAMEBUFFER, attachment, texTarget, texture, 0);
  }

  /// bind texture
  void bind() {
    gl.bindTexture(target, texture);
  }

  static final WebGLTexture _textureNone = WebGLTexture(kIsWeb ? null : 0);
  void unbind() {
    return;
    // ignore: dead_code
    gl.bindTexture(target, _textureNone); // seems not necessary
  }

  /// Generate mipmaps for the texture.
  void generateMipmap() {
    if (_useMipmaps) {
      bind();
      gl.generateMipmap(target);
    }
  }

  @override
  String toString() {
    final targetName = switch (target) {
      WebGL.TEXTURE_2D => '2D',
      WebGL.TEXTURE_CUBE_MAP => 'CubeMap',
      _ => 'Unknown',
    };
    final colorSpace = isSrgb ? "sRGB" : "Linear";
    return 'Texture($colorSpace/$_internalFormat) $targetName ($texW x $texH): "$name"';
  }

  /// Create a solid color texture (2D) with specified color.
  static M3Texture createSolidColor(Vector4 color) {
    return M3Texture(mipmaps: false, internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = "solid_color"
      .._pendingSolidColor = color;
  }

  /// Create a solid color cubemap (cube) with specified color.
  static M3Texture createSolidColorCube(Vector4 color) {
    return M3Texture(target: WebGL.TEXTURE_CUBE_MAP, mipmaps: false, internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = "solid_color_cube"
      .._pendingSolidColor = color;
  }

  /// Create a default IBL cubemap with simple sky/ground gradient colors.
  static M3Texture createDefaultIBLCube() {
    const int size = 16;
    M3Texture tex = M3Texture(target: WebGL.TEXTURE_CUBE_MAP, mipmaps: true, internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = "default_ibl_cube"
      ..allocateStorage(size, size);

    final colorSky = Vector4(0.5, 0.7, 0.9, 1.0); // Light bluish sky
    final colorGround = Vector4(0.2, 0.2, 0.2, 1.0); // Dark neutral gray ground
    final colorHorizon = Vector4(0.5, 0.5, 0.5, 1.0); // Neutral gray horizon

    Vector4 lerpColor(Vector4 a, Vector4 b, double t) {
      return Vector4(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, a.w + (b.w - a.w) * t);
    }

    final Uint8List data = Uint8List(size * size * 4);

    for (int faceIndex = 0; faceIndex < 6; faceIndex++) {
      final faceTarget = _cubeMapFaceTargets[faceIndex];
      int offset = 0;

      for (int j = 0; j < size; j++) {
        final double v = (j + 0.5) / size * 2.0 - 1.0;
        for (int i = 0; i < size; i++) {
          final double u = (i + 0.5) / size * 2.0 - 1.0;

          // Determine the 3D direction vector based on WebGL/OpenGL cubemap face conventions:
          // https://www.khronos.org/opengl/wiki/Cubemap_Texture
          double x = 0;
          double y = 0;
          double z = 0;

          switch (faceIndex) {
            case 0: // +X (Right)
              x = 1.0;
              y = -v;
              z = -u;
              break;
            case 1: // -X (Left)
              x = -1.0;
              y = -v;
              z = u;
              break;
            case 2: // +Y (Top)
              x = u;
              y = 1.0;
              z = v;
              break;
            case 3: // -Y (Bottom)
              x = u;
              y = -1.0;
              z = -v;
              break;
            case 4: // +Z (Back/Front)
              x = u;
              y = -v;
              z = 1.0;
              break;
            case 5: // -Z (Front/Back)
              x = -u;
              y = -v;
              z = -1.0;
              break;
          }

          final double len = sqrt(x * x + y * y + z * z);
          final double dx = x / len;
          final double dy = y / len;

          Vector4 color;
          if (dy >= 0.0) {
            color = lerpColor(colorHorizon, colorSky, sqrt(dy));
          } else {
            color = lerpColor(colorHorizon, colorGround, sqrt(-dy));
          }

          // Apply directional color biases:
          // - +X and -X directions get a subtle red bias (proportional to |dx|)
          // - +Y and -Y directions get a subtle green bias (proportional to |dy|)
          final double r = (color.r + dx.abs() * 0.15).clamp(0.0, 1.0);
          final double g = (color.g + dy.abs() * 0.10).clamp(0.0, 1.0);
          final double b = color.b;
          final double a = color.a;

          data[offset] = (r * 255.0).round().clamp(0, 255);
          data[offset + 1] = (g * 255.0).round().clamp(0, 255);
          data[offset + 2] = (b * 255.0).round().clamp(0, 255);
          data[offset + 3] = (a * 255.0).round().clamp(0, 255);
          offset += 4;
        }
      }

      tex.gl.texSubImage2D(faceTarget, 0, 0, 0, size, size, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(data));
    }

    tex.generateMipmap();
    return tex;
  }

  void _initColorPixel(Vector4 color, {int faceTarget = WebGL.TEXTURE_2D}) {
    // Fill the texture with a 1x1 white pixel.
    final pixel = Uint8List.fromList([
      (color.r * 255).round().clamp(0, 255),
      (color.g * 255).round().clamp(0, 255),
      (color.b * 255).round().clamp(0, 255),
      (color.a * 255).round().clamp(0, 255),
    ]);
    gl.texSubImage2D(faceTarget, 0, 0, 0, 1, 1, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(pixel));
  }

  void _initCheckerboard(int gridCount, Vector4 lightColor, Vector4 darkColor, {int faceTarget = WebGL.TEXTURE_2D}) {
    gl.texParameteri(target, WebGL.TEXTURE_MIN_FILTER, WebGL.NEAREST); // NEAREST, GL_LINEAR_MIPMAP_LINEAR
    gl.texParameteri(target, WebGL.TEXTURE_MAG_FILTER, WebGL.NEAREST); // NEAREST

    // Fill the texture with a checkerboard pattern.
    final lightPixel = Uint8List.fromList([
      (lightColor.r * 255).round().clamp(0, 255),
      (lightColor.g * 255).round().clamp(0, 255),
      (lightColor.b * 255).round().clamp(0, 255),
      (lightColor.a * 255).round().clamp(0, 255),
    ]);
    final darkPixel = Uint8List.fromList([
      (darkColor.r * 255).round().clamp(0, 255),
      (darkColor.g * 255).round().clamp(0, 255),
      (darkColor.b * 255).round().clamp(0, 255),
      (darkColor.a * 255).round().clamp(0, 255),
    ]);

    final data = Uint8List.fromList(List.generate(gridCount * gridCount * 4, (index) => 0));
    for (int i = 0; i < gridCount; i++) {
      for (int j = 0; j < gridCount; j++) {
        final pixel = (i + j) % 2 == 0 ? lightPixel : darkPixel;
        final index = (i * gridCount + j) * 4;
        data[index] = pixel[0];
        data[index + 1] = pixel[1];
        data[index + 2] = pixel[2];
        data[index + 3] = pixel[3];
      }
    }

    gl.texSubImage2D(faceTarget, 0, 0, 0, gridCount, gridCount, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(data));
  }

  static M3Texture createWarningTexture() {
    return createCheckerboard(size: 4, lightColor: Vector4(.9, .2, .1, 1), darkColor: Vector4(.7, .6, .5, 1));
  }

  /// Create a checkerboard texture (2D) with specified size and colors.
  static M3Texture createCheckerboard({
    int size = 4,
    Vector4? lightColor,
    Vector4? darkColor,
    int faceTarget = WebGL.TEXTURE_2D,
  }) {
    lightColor ??= Vector4(0.8, 0.8, 0.8, 1);
    darkColor ??= Vector4(0.5, 0.5, 0.5, 1);
    M3Texture tex = M3Texture(internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = 'checkerboard_2d($size)'
      ..allocateStorage(size, size);

    tex._initCheckerboard(size, lightColor, darkColor, faceTarget: faceTarget);
    tex.generateMipmap();
    return tex;
  }

  /// Create a sampler cubemap for texture sampling test.
  static M3Texture createSampleCubemap({int gridCount = 8}) {
    M3Texture tex = M3Texture(target: WebGL.TEXTURE_CUBE_MAP, internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = 'sample_cubemap'
      ..allocateStorage(gridCount, gridCount);

    List<Vector4> colors = [
      Vector4(0.8, 0.3, 0.3, 1),
      Vector4(0.6, 0.4, 0.4, 1),
      Vector4(0.3, 0.8, 0.3, 1),
      Vector4(0.2, 0.5, 0.2, 1),
      Vector4(0.3, 0.3, 0.8, 1),
      Vector4(0.4, 0.4, 0.6, 1),
    ];

    for (int i = 0; i < 6; i++) {
      tex._initCheckerboard(
        gridCount,
        colors[i],
        i % 2 == 0 ? Vector4(0.6, 0.6, 0.6, 1) : Vector4(0.3, 0.3, 0.3, 1),
        faceTarget: _cubeMapFaceTargets[i],
      );
    }
    tex.generateMipmap();
    return tex;
  }

  /// Create a texture from bytes.
  static Future<M3Texture> fromBytes(Uint8List bytes, String name, {bool isSrgb = false}) async {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        return fromPackageImages([decoded], isSrgb: isSrgb)..name = name;
      }
    } catch (e) {
      M3Log.e('M3Texture', 'decodeImage failed for $name: $e');
    }

    M3Log.e('M3Texture', 'Failed to create texture from bytes for $name');
    return M3Texture.createWarningTexture();
  }

  /// Create a texture from package:image Image list (e.g. for Cubemap or 2D).
  static M3Texture fromPackageImages(List<img.Image> images, {bool mipmaps = true, bool isSrgb = false}) {
    final fmt = isSrgb ? WebGL.SRGB8_ALPHA8 : WebGL.RGBA8;
    final int target = (images.length == 6) ? WebGL.TEXTURE_CUBE_MAP : WebGL.TEXTURE_2D;
    final first = toRgba8Image(images[0]);
    M3Texture tex = M3Texture(target: target, mipmaps: mipmaps, internalFormat: fmt)
      ..name = "package_images(${images.length})"
      ..allocateStorage(first.width, first.height);

    if (target == WebGL.TEXTURE_2D) {
      tex.updateFromPackageImage(first);
    } else if (target == WebGL.TEXTURE_CUBE_MAP) {
      for (int i = 0; i < images.length; i++) {
        tex.updateFromPackageImage(images[i], faceTarget: _cubeMapFaceTargets[i]);
      }
    }

    tex.generateMipmap();
    return tex;
  }

  /// Load a texture from the given URL.
  /// [isSrgb] 控制色彩空間：
  ///   - PNG/JPG：決定 internalFormat（SRGB8_ALPHA8 或 RGBA8）
  ///   - KTX/ASTC：傳給 parseKtx，決定 COMPRESSED_SRGB8_* 或 COMPRESSED_RGBA_*
  static Future<M3Texture> fromPath(String url, {bool isSrgb = false}) async {
    final lowerName = url.toLowerCase();
    M3Texture tex;

    try {
      if (lowerName.endsWith('.ktx') || lowerName.endsWith('.ktx2') || lowerName.endsWith('.astc')) {
        if (kIsWeb) {
          if (!PlatformInfo.enableWebGLExtension('WEBGL_compressed_texture_astc')) {
            M3Log.w('M3Texture', 'ASTC extension NOT SUPPORTED, use checkerboard instead');
            return M3Texture.createWarningTexture();
          }
        }
        final ktxInfo = await KtxInfo.parseKtx(url, isSrgb: isSrgb);
        tex = fromKtx(ktxInfo);
        // } else if (lowerName.endsWith('.pvr')) {
        // PVR compressed texture
      } else {
        final image = await M3ResourceManager.loadImage(url);
        tex = fromPackageImages([image], isSrgb: isSrgb);
      }
    } catch (e) {
      M3Log.e('M3Texture', 'Asset not found: $url');
      return M3Texture.createWarningTexture();
    }

    tex.name = url;
    M3Log.i('M3Texture', tex.toString());
    return tex;
  }

  /// Create a texture from KTX.
  /// KtxInfo.glFormat 已包含 sRGB/linear 資訊（由 parseKtx 決定），
  /// 直接作為 internalFormat 傳入，isSrgb getter 會自動從 _internalFormat 推導。
  static M3Texture fromKtx(KtxInfo ktxInfo) {
    final target = ktxInfo.isCubemap ? WebGL.TEXTURE_CUBE_MAP : WebGL.TEXTURE_2D;
    final ktxW = ktxInfo.width;
    final ktxH = ktxInfo.height;
    M3Texture tex = M3Texture(target: target, mipmaps: false, internalFormat: ktxInfo.glFormat)
      ..name = "ktx($ktxW x $ktxH)"
      ..texW = ktxW
      ..texH = ktxH;

    final gl = tex.gl;
    tex.bind(); // ensure lazy GL texture is created and bound before texStorage2D
    // A) immutable: storage already allocated, just sub-upload the data
    gl.texStorage2D(target, ktxInfo.mipCount, ktxInfo.glFormat, ktxW, ktxH);
    for (int level = 0; level < ktxInfo.levelData.length; level++) {
      final levelW = ktxW >> level < 1 ? 1 : ktxW >> level;
      final levelH = ktxH >> level < 1 ? 1 : ktxH >> level;
      if (ktxInfo.isCubemap) {
        for (int face = 0; face < 6; face++) {
          gl.compressedTexSubImage2D(
            _cubeMapFaceTargets[face],
            level,
            0,
            0,
            levelW,
            levelH,
            ktxInfo.glFormat,
            ktxInfo.faceSlice(level, face),
          );
        }
      } else {
        gl.compressedTexSubImage2D(target, level, 0, 0, levelW, levelH, ktxInfo.glFormat, ktxInfo.levelData[level]);
      }
    }

    // B) mutable (alternative)：
    // gl.compressedTexImage2D(target, 0, ktxInfo.glFormat, ktxInfo.width, ktxInfo.height, 0, ktxInfo.texData);
    // tex.generateMipmap();

    M3Log.i('M3Texture', tex.toString());
    return tex;
  }

  Future<void> updateFromImage(ui.Image image, {int faceTarget = WebGL.TEXTURE_2D}) async {
    // Macbear note: texImage2DfromImage not working on web
    // await gl.texImage2DfromImage(
    //   faceTarget,
    //   image,
    //   format: pixelFormat,
    //   internalformat: pixelFormat,
    //   type: WebGL.UNSIGNED_BYTE,
    // );

    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) {
      M3Log.e('M3Texture', 'M3Texture.toByteData returned null');
      return;
    }
    M3Log.h('M3Texture(straightRGBA)', 'updateFromImage');
    final pixels = byteData.buffer.asUint8List();
    // Re-bind after the async gap — the GL binding state may have changed
    // during the await above (e.g., the render loop bound a different texture).
    bind();
    gl.texSubImage2D(faceTarget, 0, 0, 0, image.width, image.height, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(pixels));
  }

  /// Converts any `package:image` [Image] (including sub-byte, 16-bit, or paletted) to non-paletted RGBA8.
  static img.Image toRgba8Image(img.Image image) {
    if (image.format == img.Format.uint8 && image.numChannels == 4 && !image.hasPalette) {
      return image;
    }
    return image.convert(format: img.Format.uint8, numChannels: 4);
  }

  /// Update texture from package:image Image synchronously without GPU/Flutter async gap.
  void updateFromPackageImage(img.Image image, {int faceTarget = WebGL.TEXTURE_2D}) {
    final rgba = toRgba8Image(image);
    bind();
    gl.texSubImage2D(
      faceTarget,
      0,
      0,
      0,
      rgba.width,
      rgba.height,
      WebGL.RGBA,
      WebGL.UNSIGNED_BYTE,
      toU8List(rgba.getBytes()),
    );
  }

  /// Create a procedural water normal map texture of a specified size and strength.
  static M3Texture createWaterNormalMap({int size = 256, double strength = 5.0}) {
    M3Texture tex = M3Texture(mipmaps: true)
      ..name = "procedural_water_normal"
      ..allocateStorage(size, size);

    final data = Uint8List(size * size * 4);
    final p = List<int>.filled(512, 0);
    for (int i = 0; i < 256; i++) {
      p[i] = p[i + 256] = M3Constants.permutation[i];
    }

    double fade(double t) => t * t * t * (t * (t * 6 - 15) + 10);
    double lerp(double t, double a, double b) => a + t * (b - a);
    double grad(int hash, double x, double y) {
      int h = hash & 15;
      double u = h < 8 ? x : y;
      double v = h < 4 ? y : (h == 12 || h == 14 ? x : 0.0);
      return ((h & 1) == 0 ? u : -u) + ((h & 2) == 0 ? v : -v);
    }

    // Custom 2D tiling noise that wraps at the given integer period.
    double tilingNoise(double x, double y, int period) {
      final int prd = period.clamp(1, 256);

      int intX = x.floor();
      int intY = y.floor();

      double xf = x - intX;
      double yf = y - intY;

      int x0 = intX % prd;
      if (x0 < 0) x0 += prd;
      int x1 = (x0 + 1) % prd;

      int y0 = intY % prd;
      if (y0 < 0) y0 += prd;
      int y1 = (y0 + 1) % prd;

      double u = fade(xf);
      double v = fade(yf);

      int a0 = p[x0] + y0;
      int a1 = p[x0] + y1;
      int b0 = p[x1] + y0;
      int b1 = p[x1] + y1;

      int aa = p[a0];
      int ab = p[a1];
      int ba = p[b0];
      int bb = p[b1];

      return lerp(
        v,
        lerp(u, grad(aa, xf, yf), grad(ba, xf - 1, yf)),
        lerp(u, grad(ab, xf, yf - 1), grad(bb, xf - 1, yf - 1)),
      );
    }

    // Height function helper that wraps periodically on [0, 1]
    double getWarpedHeight(double u, double v) {
      double wrapU = u % 1.0;
      double wrapV = v % 1.0;
      if (wrapU < 0.0) wrapU += 1.0;
      if (wrapV < 0.0) wrapV += 1.0;

      // 1. Domain warping: perturb coordinates using low-frequency Perlin noise.
      final double dx =
          tilingNoise(wrapU * 4.0 + 1.2, wrapV * 4.0 + 3.4, 4) * 0.15 +
          tilingNoise(wrapU * 8.0 + 5.6, wrapV * 8.0 + 7.8, 8) * 0.07;
      final double dy =
          tilingNoise(wrapU * 4.0 + 9.1, wrapV * 4.0 + 2.3, 4) * 0.15 +
          tilingNoise(wrapU * 8.0 + 4.5, wrapV * 8.0 + 6.7, 8) * 0.07;

      final double warpedU = wrapU + dx;
      final double warpedV = wrapV + dy;

      // 2. Ridged noise: sum multiple octaves for crisp, organic ripple peaks
      double h = 0.0;
      double amp = 1.0;
      int period = 6;
      double maxAmp = 0.0;

      for (int i = 0; i < 4; i++) {
        final double n = tilingNoise(warpedU * period, warpedV * period, period);
        final double ridge = 1.0 - n.abs();
        h += ridge * ridge * amp;
        maxAmp += amp;
        period *= 2;
        amp *= 0.5;
      }
      h /= maxAmp;

      // 3. High-frequency micro-noise for extra detail/texture
      final double micro =
          tilingNoise(wrapU * 64.0, wrapV * 64.0, 64) * 0.05 +
          tilingNoise(wrapU * 128.0 + 0.5, wrapV * 128.0 + 0.5, 128) * 0.025;
      h += micro;

      return h;
    }

    final double eps = 1.0 / size;

    for (int y = 0; y < size; y++) {
      final double v = y / size;
      for (int x = 0; x < size; x++) {
        final double u = x / size;

        // Sample heights at center, right, and down to compute numerical derivatives
        final double hCenter = getWarpedHeight(u, v);
        final double hRight = getWarpedHeight(u + eps, v);
        final double hDown = getWarpedHeight(u, v + eps);

        // Compute derivatives scaled by the strength multiplier
        final double dhdu = (hRight - hCenter) * strength;
        final double dhdv = (hDown - hCenter) * strength;

        // Normal vector in tangent space: N = (-dh/du, -dh/dv, 1.0)
        double nx = -dhdu;
        double ny = -dhdv;
        double nz = 1.0;

        // Normalize to get unit length
        final double len = sqrt(nx * nx + ny * ny + nz * nz);
        nx /= len;
        ny /= len;
        nz /= len;

        // Map from [-1.0, 1.0] to [0, 255]
        final int r = ((nx + 1.0) * 127.5).round().clamp(0, 255);
        final int g = ((ny + 1.0) * 127.5).round().clamp(0, 255);
        final int b = ((nz + 1.0) * 127.5).round().clamp(0, 255);

        final int idx = (y * size + x) * 4;
        data[idx] = r;
        data[idx + 1] = g;
        data[idx + 2] = b;
        data[idx + 3] = 255;
      }
    }

    tex.gl.texSubImage2D(WebGL.TEXTURE_2D, 0, 0, 0, size, size, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(data));
    tex.generateMipmap();
    return tex;
  }

  /// Create a wood texture with specified size.
  static M3Texture createWoodTexture({int size = 512}) {
    final pixels = _generateWoodPixels(size: size);
    M3Texture tex = M3Texture(internalFormat: WebGL.SRGB8_ALPHA8)
      ..name = "procedural_wood"
      ..allocateStorage(size, size);

    tex.bind();
    tex.gl.texSubImage2D(WebGL.TEXTURE_2D, 0, 0, 0, size, size, WebGL.RGBA, WebGL.UNSIGNED_BYTE, toU8List(pixels));
    tex.generateMipmap();
    return tex;
  }

  // 生成高品質木紋紋理 (Advanced Procedural Wood)
  static Uint8List _generateWoodPixels({int size = 512}) {
    final Uint8List pixels = Uint8List(size * size * 4);

    // 核心噪點函數 (Deterministic Hash)
    double noise(double x, double y) {
      int n = (x.toInt() * 12345 + y.toInt() * 67890);
      n = (n << 13) ^ n;
      return (1.0 - ((n * (n * n * 15731 + 789221) + 1376312589) & 0x7fffffff) / 1073741824.0);
    }

    // 平滑插值噪點
    double smoothNoise(double x, double y) {
      double corners = (noise(x - 1, y - 1) + noise(x + 1, y - 1) + noise(x - 1, y + 1) + noise(x + 1, y + 1)) / 16;
      double sides = (noise(x - 1, y) + noise(x + 1, y) + noise(x, y - 1) + noise(x, y + 1)) / 8;
      double center = noise(x, y) / 4;
      return corners + sides + center;
    }

    // 擾動 (Turbulence)
    double getTurbulence(double x, double y, double size) {
      double value = 0.0, initialSize = size;
      while (size >= 1) {
        value += smoothNoise(x / size, y / size) * size;
        size /= 2;
      }
      return (128.0 * value / initialSize);
    }

    // Wood Colors (更好的木質感配色)
    final colBase = [160, 110, 60]; // 中等木色
    final colDark = [70, 35, 10]; // 深色紋路
    final colLight = [200, 160, 110]; // 亮部

    for (int y = 0; y < size; y++) {
      for (int x = 0; x < size; x++) {
        double nx = x.toDouble();
        double ny = y.toDouble();

        // 1. 取得擾動值
        double turb = getTurbulence(nx, ny, 64.0);

        // 2. 核心紋路邏輯：歪斜的 Sine 波
        // 模擬木材縱向生長，增加橫向的隨機偏移
        double dist = (nx * 0.1) + (ny * 0.02) + (turb * 0.1);
        double val = (sin(dist * pi * 0.2) + 1.0) / 2.0;

        // 3. 調整曲線讓紋路更銳利一點
        val = pow(val, 0.5).toDouble();

        // 4. 三色插值
        double r, g, b;
        if (val < 0.5) {
          double t = val * 2.0;
          r = colDark[0] * (1 - t) + colBase[0] * t;
          g = colDark[1] * (1 - t) + colBase[1] * t;
          b = colDark[2] * (1 - t) + colBase[2] * t;
        } else {
          double t = (val - 0.5) * 2.0;
          r = colBase[0] * (1 - t) + colLight[0] * t;
          g = colBase[1] * (1 - t) + colLight[1] * t;
          b = colBase[2] * (1 - t) + colLight[2] * t;
        }

        // 5. 疊加垂直導管 (Pores) 與表面細紋
        double pores = smoothNoise(nx * 5, ny * 0.2);
        if (pores > 0.7) {
          double pVal = (pores - 0.7) * 2.0;
          r *= (1.0 - pVal * 0.3);
          g *= (1.0 - pVal * 0.3);
          b *= (1.0 - pVal * 0.3);
        }

        // 6. 微觀隨機噪點
        double grain = 1.0 + (noise(nx, ny) * 0.03);
        r *= grain;
        g *= grain;
        b *= grain;

        final int index = (y * size + x) * 4;
        pixels[index] = r.toInt().clamp(0, 255);
        pixels[index + 1] = g.toInt().clamp(0, 255);
        pixels[index + 2] = b.toInt().clamp(0, 255);
        pixels[index + 3] = 255;
      }
    }

    return pixels;
  }

  /// debug draw on screen
  void debugDraw(double x, double y, double scaleX, double scaleY) {
    final Matrix4 mat = Matrix4.compose(Vector3(x, y, 0.0), Quaternion.identity(), Vector3(scaleX, scaleY, 1.0));
    M3Shape2D.drawImage(this, mat);
  }
}
