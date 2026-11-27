// Macbear3D engine
import '../m3_internal.dart';

/// The WebGL rendering engine that manages shaders, framebuffers, and scene rendering.
///
/// Handles shader program creation, shadow mapping, 2D overlay rendering, and viewport management.
class M3RenderEngine {
  late RenderingContext gl;

  // render pass
  late M3ScenePass scenePass;
  late M3BloomPass bloomPass;
  late M3CompositePass compositePass;
  late M3DofPass dofPass;
  late M3FxaaPass fxaaPass;

  // render target manager
  final M3RenderTargetManager renderTargets = M3RenderTargetManager();
  late M3ProgramManager programs;

  // reflection map
  late M3PlanarReflection planarReflection;

  // reflection probes
  final List<M3ReflectionProbe> probes = [];

  // shadow map
  M3ShadowMap? _directionalShadowMap;
  M3ShadowMap? get directionalShadowMap => _directionalShadowMap;
  set directionalShadowMap(M3ShadowMap? map) {
    if (_directionalShadowMap == map) return;
    _directionalShadowMap?.dispose();
    _directionalShadowMap = map;

    final scene = M3AppEngine.instance.activeScene;
    scene?.dirLight.setShadowMap(map);
  }

  M3ShadowMap? _spotLightShadowMap;
  M3ShadowMap? get spotLightShadowMap => _spotLightShadowMap;
  set spotLightShadowMap(M3ShadowMap? map) {
    if (_spotLightShadowMap == map) return;
    _spotLightShadowMap?.dispose();
    _spotLightShadowMap = map;

    final scene = M3AppEngine.instance.activeScene;
    if (scene != null) {
      for (final spot in scene.spotLights) {
        spot.setShadowMap(map);
      }
    }
  }

  bool get isShadowEnabled => options.useShadow && _directionalShadowMap != null;

  /// main context (scene render)
  final M3RenderContext mainContext = M3RenderContext();

  // for ortho-matrix to project to 2D screen
  final _projection2D = M3Projection();

  // render options, statistics
  final M3RenderOptions options = M3RenderOptions();
  final M3RenderStats stats = M3RenderStats();

  // constructor
  M3RenderEngine() {
    M3Log.i('M3RenderEngine', 'constructor');
  }

  void init(int width, int height, double dpr) {
    if (kIsWeb) {
      //EXT_color_buffer_float, needed for float textures in bloom pass
      if (!PlatformInfo.enableWebGLExtension('EXT_color_buffer_float')) {
        M3Log.w('M3RenderEngine', 'EXT_color_buffer_float extension NOT SUPPORTED.');
      }
      // if (!PlatformInfo.enableWebGLExtension('OES_texture_float_linear')) {
      //   M3Log.w('M3RenderEngine', 'OES_texture_float_linear extension NOT SUPPORTED.');
      // }
      if (!PlatformInfo.enableWebGLExtension('EXT_clip_control')) {
        M3Log.w('M3RenderEngine', 'EXT_clip_control extension NOT SUPPORTED.');
      }
    }

    // load programs
    programs = M3ProgramManager();

    // shadowmap: directional, spotlight
    initShadowMap(enableShadow: options.useShadow);

    // post process
    M3PostProcess.init();

    // resize
    resize(width, height, dpr);

    // create render passes
    scenePass = M3ScenePass('scene');
    bloomPass = M3BloomPass('bloom_ping');
    compositePass = M3CompositePass('composite');
    dofPass = M3DofPass('dof');
    fxaaPass = M3FxaaPass('fxaa');
    planarReflection = M3PlanarReflection('mirror');

    // UBO
    // final iweb = gl.getUniformBlockIndex(programs.programTexture.program, 'LightBlock');

    // final isUbo = M3UniformBuffer.isSupport(programs.programTexture);
    // M3Log.h('UBO', 'support UBO: $isUbo');
  }

  void initShadowMap({
    bool enableShadow = true,
    int width = 2048,
    int height = 4096,
    int smWidth = 512,
    int? smHeight,
  }) {
    options.useShadow = enableShadow;
    directionalShadowMap = enableShadow ? M3ShadowMap(width, height) : null;
    final spotHeight = smHeight ?? (smWidth * 8);
    spotLightShadowMap = enableShadow ? M3ShadowMap(smWidth, spotHeight) : null;
  }

  void cleanProbes() {
    for (final probe in probes) {
      probe.dispose();
    }
    probes.clear();
  }

  void dispose() {
    renderTargets.dispose();

    _directionalShadowMap?.dispose();
    _spotLightShadowMap?.dispose();
    cleanProbes();

    M3PostProcess.dispose();
    programs.dispose();
  }

  /// Bind default framebuffer
  void bindDefaultFramebuffer() {
    final engine = M3AppEngine.instance;
    final pixelW = (engine.appWidth * engine.devicePixelRatio).toInt();
    final pixelH = (engine.appHeight * engine.devicePixelRatio).toInt();
    gl.bindFramebuffer(WebGL.FRAMEBUFFER, M3AppEngine.mainFbo);
    gl.viewport(0, 0, pixelW, pixelH);
  }

  /// resize rendering engine when application size changed
  void resize(int width, int height, double dpr) {
    M3Log.h('M3RenderEngine', 'App resize ($width x $height) dpr: $dpr');

    final pixelW = (width * dpr).toInt();
    final pixelH = (height * dpr).toInt();

    // all render-targets resize
    renderTargets.resize(width, height);

    // camera viewport by pixel size
    final scene = M3AppEngine.instance.activeScene;
    if (scene != null) {
      scene.camera.setViewport(0, 0, pixelW, pixelH);
    }

    // projection 2D viewport by screen size
    _projection2D.setViewport(0, height, width, -height, fovy: 0, near: -1.0, far: 1.0);
    gl.lineWidth(dpr * 2.0);
  }

  /// clear color buffer and depth buffer
  ///
  /// Use sRGB-linear conversion.
  void clearBackground(Vector3 bgColor) {
    final r = pow(bgColor.r, 2.2).toDouble();
    final g = pow(bgColor.g, 2.2).toDouble();
    final b = pow(bgColor.b, 2.2).toDouble();
    gl.clearColor(r, g, b, 1.0);
    gl.clear(WebGL.COLOR_BUFFER_BIT | WebGL.DEPTH_BUFFER_BIT);
  }

  /// Render shadow map
  void renderShadowMap(M3Scene scene) {
    if (options.debug.wireframe || !options.useShadow) return;
    // directional light (ex: sun, moon)
    scene.dirLight.shadowMap?.renderDepth(scene, scene.dirLight);

    // spot lights (render all into atlas)
    spotLightShadowMap?.renderSpotDepths(scene, scene.spotLights);
  }

  /// get program shader for scene rendering
  M3ProgramLighting getSceneProgram(M3Scene scene) {
    M3ProgramLighting prog = programs.programTexture; // texture shader

    if (isShadowEnabled) {
      prog = programs.programShadow;
    }

    // M3ProgramLighting prog = M3Resources.programSimpleLighting!; // for debug
    return prog;
  }

  void attachAllProgramsLights(M3Scene scene) {
    for (final prog in programs.lightingPrograms) {
      prog.attachSceneLights(scene);
    }
  }

  /// Render 2D overlay, e.g. debug texts or other 2D elements
  void render2D() {
    // ortho-param: left, right, top, bottom, near, far (flip Y-axis by swap top/bottom)
    gl.disable(WebGL.DEPTH_TEST);
    gl.disable(WebGL.CULL_FACE);
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);

    // fullscreen post processing: test on going...
    // M3PostProcess.drawFullscreen(M3Resources.text2D.mtr.diffuseTexture);

    final prog2D = programs.programRectangle;
    gl.useProgram(prog2D.program);
    prog2D.setProjectionMatrix(_projection2D.projectionMatrix);

    gl.enableVertexAttribArray(prog2D.attribVertex.id);
    gl.enableVertexAttribArray(prog2D.attribUV.id);

    // draw rectangle full-screen
    final engine = M3AppEngine.instance;
    if (engine.activeScene != null) {
      engine.activeScene!.render2D();
    }

    // 2D helper
    if (options.debug.showMaps) {
      gl.disable(WebGL.BLEND);
      double x = 5;
      if (!options.debug.wireframe && options.useShadow) {
        final sm = directionalShadowMap;
        if (sm != null) {
          final width = 200 / sm.mapH * sm.mapW;
          sm.debugDrawDepth(x, engine.appHeight - 210, width, 200);
          x += width + 5;
        }

        final sm2 = spotLightShadowMap;
        if (sm2 != null) {
          final width = 200 / sm2.mapH * sm2.mapW;
          sm2.debugDrawDepth(x, engine.appHeight - 210, width, 200);
          x += width + 5;
        }
      }

      // show scene depth texture
      final targetScene = renderTargets.get('scene');
      final texDepth = targetScene.depthTexture;
      double depthX = 0;
      if (texDepth != null) {
        final width = 200 / targetScene.height * targetScene.width;
        final scale = Vector3(width / texDepth.texW, 200 / texDepth.texH, 1.0);
        texDepth.debugDraw(depthX, 0, scale.x, scale.y);
        depthX += width + 5;
      }

      final targetDepth = renderTargets.get('sceneDepth');
      final texSceneDepth = targetDepth.texture;
      final width = 200 / targetDepth.height * targetDepth.width;
      final scale = Vector3(width / texSceneDepth.texW, 200 / texSceneDepth.texH, 1.0);
      texSceneDepth.debugDraw(depthX, 0, scale.x, scale.y);
      depthX += width + 5;

      // show planar reflection
      if (mainContext.needsPlanarReflectionPass()) {
        final engine = M3AppEngine.instance;
        final y = engine.appHeight - 210.0;
        planarReflection.debugDrawReflection(x, y, 0.33);
      }

      final water = engine.activeScene?.water;
      if (water != null) {
        water.debugDraw();
      }

      prog2D.setModelMatrix(Matrix4.identity());

      // draw test: triangle, line, touches
      M3Shape2D.drawTouches(engine.touchManager);
    }
    // Render Statistics
    Matrix4 matStats = Matrix4.identity();
    if (options.debug.showStats) {
      gl.enable(WebGL.BLEND);
      matStats.setTranslation(Vector3(M3AppEngine.instance.appWidth - 110, 40, 0));
      matStats.scaleByVector3(Vector3.all(0.45));
      String strStats = '$stats\nprobes: ${probes.length}';
      // Render Stats, reflection probes info
      M3Resources.text2D.drawText(strStats, matStats, color: Vector4(1, 1, 1, 1));

      if (engine.activeScene != null) {
        final scene = engine.activeScene!;

        final shadowText =
            '''
shadow:${options.useShadow ? 'Y' : 'N'}
$directionalShadowMap
csm=${scene.camera.csmCount}''';
        matStats.setTranslation(Vector3(M3AppEngine.instance.appWidth - 90, 200, 0));
        // Shadow Info
        M3Resources.text2D.drawText(shadowText, matStats, color: Vector4(1, 1, 0, 1));
      }

      // FPS
      final fpsX = engine.appWidth * 0.5 - 20;
      matStats.scaleByVector3(Vector3.all(1.4));
      final fpsText = engine.fps.toStringAsFixed(2);
      matStats.setTranslation(Vector3(fpsX + 1, 51, 0));
      M3Resources.text2D.drawText(fpsText, matStats, color: Vector4(0, 0, 0, 1));
      matStats.setTranslation(Vector3(fpsX, 50, 0));
      final fpsColor = engine.fps > 30 ? Vector4(0, 1, 0, 1) : Vector4(1, 0, 0, 1);
      M3Resources.text2D.drawText(fpsText, matStats, color: fpsColor);
    }

    // Physics Statistics
    final physicsInfo = M3AppEngine.instance.activeScene?.physicsSystem.info;
    if (options.debug.showPhysicsStats && physicsInfo != null) {
      matStats.setTranslation(Vector3(10, 300, 0));
      M3Resources.text2D.drawText(physicsInfo, matStats, color: Vector4(1, 0, 1, 1));
    }

    gl.disableVertexAttribArray(prog2D.attribVertex.id);
    gl.disableVertexAttribArray(prog2D.attribUV.id);
  }
}
