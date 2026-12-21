import 'dart:typed_data';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

// Macbear3D engine
import '../m3_internal.dart' hide Colors;
import '../input/keyboard.dart';

// Startup attribution splash, shown until the engine is initialized.
// Macbear 3D is MIT-licensed; see LICENSE for the terms.
Widget _buildSplashWidget() {
  return Container(
    color: Colors.grey,
    child: const Center(
      child: Text('Macbear 3D', style: TextStyle(color: Colors.white, fontSize: 20)),
    ),
  );
}

/// The main application engine singleton that manages the Flutter-ANGLE context.
///
/// Provides initialization, update loop, rendering, input handling, and scene management.
enum M3EngineState { uninitialized, ready }

class M3AppEngine with ChangeNotifier {
  static final M3AppEngine instance = M3AppEngine._internal();

  static const String version = "macbear3d-lib v0.14.3-1221 powered by ANGLE";
  final FlutterAngle _angle = FlutterAngle();
  FlutterAngleTexture? _sourceTexture; // main framebuffer
  static Framebuffer get mainFbo => Framebuffer(kIsWeb ? null : instance._sourceTexture?.fboId);
  static Vector3 backgroundColor = Vector3.zero();

  /// Bind main framebuffer.
  ///
  /// Clears to [backgroundColor] unless [clear] is false, for rebinding
  /// mid-frame after the scene has already been drawn into it.
  /// Reads back the main framebuffer as RGBA bytes (bottom-up,
  /// device pixels). For golden-image tests and screenshots;
  /// call after a frame has rendered. Returns null before init.
  Uint8List? capturePixels() {
    if (!_didInit) return null;
    final w = (appWidth * devicePixelRatio).toInt();
    final h = (appHeight * devicePixelRatio).toInt();
    final pixels = Uint8List(w * h * 4);
    renderEngine.gl.bindFramebuffer(WebGL.FRAMEBUFFER, mainFbo);
    renderEngine.gl.readPixels(0, 0, w, h, WebGL.RGBA, WebGL.UNSIGNED_BYTE, pixels);
    return pixels;
  }

  void bindMainFramebuffer({bool clear = true}) {
    _sourceTexture?.activate(); // main framebuffer
    if (kIsWeb) {
      final pixelW = (appWidth * devicePixelRatio).toInt();
      final pixelH = (appHeight * devicePixelRatio).toInt();
      renderEngine.gl.bindFramebuffer(WebGL.FRAMEBUFFER, mainFbo);
      renderEngine.gl.viewport(0, 0, pixelW, pixelH);
    }
    if (clear) {
      renderEngine.clearBackground(M3AppEngine.backgroundColor); // clear main FBO
    }
  }

  // did init engine completed
  /// Engine lifecycle: dispose is always resettable, never terminal.
  /// [dispose] returns to [M3EngineState.uninitialized] and a later
  /// [initApp] recreates everything.
  M3EngineState state = M3EngineState.uninitialized;
  bool get _didInit => state == M3EngineState.ready;
  Future<void> Function()? onDidInit;

  final M3RenderEngine renderEngine = M3RenderEngine();
  int initTick = 0;
  final M3TouchManager touchManager = M3TouchManager();
  final M3KeyboardManager keyboard = M3KeyboardManager();
  final M3ResourceManager resourceManager = M3ResourceManager();

  // update elspsed
  final Stopwatch _stopwatch = Stopwatch();

  // The active update/render ticker. It is created by the hosting M3View
  // (via its TickerProvider) on mount and released on unmount, so it is null
  // whenever no M3View is currently attached to this (singleton) engine.
  Ticker? ticker;
  Duration _lastElapsed = Duration.zero;
  double timeScale = 1.0; // global time scale

  bool _updating = false;

  // FPS counter
  int _fpsFrameCount = 0;
  int _fpsLastTime = 0;
  double _currentFps = 0.0;
  double get fps => _currentFps;

  // app windows size
  int appWidth = 64;
  int appHeight = 64;
  double devicePixelRatio = 1.0; // Device Pixel Ratio

  // inset edges
  int edgeInsetLeft = 0;
  int edgeInsetTop = 0;
  int edgeInsetRight = 0;
  int edgeInsetBottom = 0;

  // scene
  M3Scene? activeScene;

  // This named constructor is the "real" constructor
  // It'll be called exactly once, by the static property assignment above
  // it's also private, so it can only be called in this class
  M3AppEngine._internal();

  Future<void> initApp({required int width, required int height, double dpr = 1.0}) async {
    if (_didInit) {
      M3Log.w('AppEngine', 'initApp: context already initialized');
      return;
    }
    initTick = DateTime.now().millisecondsSinceEpoch;

    M3Log.s('AppEngine', version);
    M3Log.s('AppEngine', '${PlatformInfo.getOS()}: initApp($width x $height) @ $dpr');
    appWidth = width;
    appHeight = height;
    devicePixelRatio = dpr;

    initKeyboard();

    // auto determine rendering backend (ANGLE vs Native GLES)
    PlatformInfo.init();

    // init angle: ANGLE by Google
    await _angle.init(false, PlatformInfo.useAngle);
    final options = AngleOptions(width: width, height: height, dpr: dpr, useSurfaceProducer: true);
    _sourceTexture = await _angle.createTexture(options);

    // init render engine and resources
    renderEngine.gl = _sourceTexture!.getContext();
    // PlatformInfo.checkGLExtensions();    // check OpenGL extensions
    await M3Resources.init();
    renderEngine.init(width, height, dpr);

    M3Log.s('AppEngine', 'render engine init done');

    state = M3EngineState.ready;
    if (onDidInit != null) {
      await onDidInit!();
    }
    notifyListeners();
  }

  void initKeyboard() {
    keyboard.start();
    keyboard.onKeyDown = (e) {
      M3Log.d('AppEngine', 'KeyDown: ${e.logicalKey}');
      activeScene?.inputController?.onKeyDown(e);
    };

    keyboard.onKeyRepeat = (key) {
      M3Log.d('AppEngine', 'Repeat: ${key.debugName}');
      activeScene?.inputController?.onKeyRepeat(key);
    };

    keyboard.onKeyUp = (e) {
      M3Log.d('AppEngine', 'KeyUp: $e');
      activeScene?.inputController?.onKeyUp(e);
    };

    keyboard.onActionDown = (action) {
      M3Log.d('AppEngine', 'Action: $action');
    };
  }

  /// Detaches an unmounting [M3View] from the engine without releasing any GL
  /// resources.
  ///
  /// Stops and disposes the view-owned [ticker] and leaves the ANGLE context,
  /// framebuffer texture and render engine resident, so that a later [M3View]
  /// mount can [remount] and resume rendering instantly (no ANGLE / texture /
  /// resource re-initialisation). This is the counterpart to [remount]; for a
  /// permanent, app-exit teardown of the whole engine call [dispose] instead.
  void unmount() {
    final t = ticker;
    if (t != null) {
      if (t.isActive) t.stop(canceled: true);
      t.dispose();
      ticker = null;
    }
    M3Log.s('AppEngine', 'unmount: view detached, engine kept warm');
  }

  /// Re-attaches the render loop after an [M3View] has (re)mounted.
  ///
  /// The heavy initialisation in [initApp] is skipped once the engine is
  /// already initialised, so remounting an [M3View] is cheap. Pairs with
  /// [unmount] to make the view lifecycle symmetric and self-documenting.
  void remount() {
    resume();
  }

  /// Tears down GL resources and returns to
  /// [M3EngineState.uninitialized]; safe before [initApp] and safe
  /// to call twice. Does not call `super.dispose()` — the singleton
  /// must stay usable as a [ChangeNotifier] after re-init.
  @override
  void dispose() {
    keyboard.stop();

    final t = ticker;
    if (t != null) {
      t.stop(canceled: true);
      t.dispose();
      ticker = null;
    }

    _sceneGeneration++;
    activeScene?.dispose();
    activeScene = null;

    if (state == M3EngineState.ready) {
      renderEngine.dispose();
      M3Resources.dispose();
      if (_sourceTexture != null) {
        _angle.deleteTexture(_sourceTexture!);
        _angle.dispose([_sourceTexture!]);
        _sourceTexture = null;
      }
    }
    state = M3EngineState.uninitialized;
  }

  bool _isLoadingScene = false;

  /// True while [setScene] is running. UI should disable scene switching.
  bool get isLoadingScene => _isLoadingScene;

  /// Switches the active scene. Re-entrant calls while a scene is loading are ignored.
  Future<void> setScene(M3Scene scene) async {
    if (_isLoadingScene) {
      M3Log.h('AppEngine', 'setScene ignored (busy): ${scene.name}');
      return;
    }
    _isLoadingScene = true;
    notifyListeners();
    try {
      await _setSceneImpl(scene);
    } finally {
      _isLoadingScene = false;
      notifyListeners();
    }
  }

  int _sceneGeneration = 0;

  void _discardProbesAddedSince(List<M3ReflectionProbe> before) {
    final added = renderEngine.probes.where((p) => !before.contains(p)).toList();
    for (final probe in added) {
      renderEngine.probes.remove(probe);
      probe.dispose();
    }
  }

  /// Transactional scene switch: the new scene loads fully before
  /// the old one is disposed. If loading throws, the old scene
  /// stays active and rendering resumes; the partially loaded new
  /// scene is disposed. A generation counter discards the result
  /// if the engine was disposed mid-load.
  Future<void> _setSceneImpl(M3Scene scene) async {
    final wasPaused = isPaused;
    if (!wasPaused) {
      pause(); // app ticker pause
    }
    final generation = ++_sceneGeneration;
    // Probes belong to scenes (added in scene.load), so snapshot the
    // pre-load set: at swap only those are freed, never the new
    // scene's; on failure, probes added by the failed load are freed.
    final probesBeforeLoad = List.of(renderEngine.probes);
    try {
      M3Log.h('AppEngine', 'load scene: ${scene.name}');
      await scene.load();
      if (generation != _sceneGeneration) {
        // Engine disposed (or superseded) while loading.
        _discardProbesAddedSince(probesBeforeLoad);
        scene.dispose();
        return;
      }
      // reset scene to initial state
      scene.savePhysicsStates(); // Initial state for interpolation
      scene.update(0.0);

      // Swap only after successful load, then free the old scene.
      final oldScene = activeScene;
      activeScene = scene;
      resizeCameraViewport();
      for (final probe in probesBeforeLoad) {
        if (renderEngine.probes.remove(probe)) probe.dispose();
      }
      if (oldScene != null && !identical(oldScene, scene)) {
        oldScene.dispose();
      }
      notifyListeners();
    } catch (e) {
      M3Log.e('AppEngine', 'setScene failed, keeping current scene: $e');
      _discardProbesAddedSince(probesBeforeLoad);
      scene.dispose();
      rethrow;
    } finally {
      if (!wasPaused) {
        resume(); // app ticker resume, success or failure
      }
    }
  }

  void resizeCameraViewport() {
    if (activeScene != null) {
      int pixelW = (appWidth * devicePixelRatio).toInt();
      int pixelH = (appHeight * devicePixelRatio).toInt();
      activeScene!.camera.setViewport(0, 0, pixelW, pixelH);
    }
  }

  /// Triggers a rebuild of the engine UI by notifying listeners.
  void refresh() {
    notifyListeners();
  }

  bool get isPaused => ticker == null || !ticker!.isActive;

  void pause() {
    if (!_didInit) {
      return;
    }
    final t = ticker;
    if (t != null && t.isActive) {
      t.stop();
    }
    M3Log.s('AppEngine', 'app pause');
  }

  void resume() {
    if (!_didInit) {
      return;
    }
    final t = ticker;
    if (t != null && !t.isActive) {
      t.start();
      _lastElapsed = Duration.zero;
    }
    M3Log.s('AppEngine', 'app resume');
  }

  double _getTime() => DateTime.now().millisecondsSinceEpoch / 1000.0;

  Widget buildAppWidget() {
    M3Log.s('AppEngine', 'buildAppWidget');
    if (!_didInit) {
      return _buildSplashWidget();
    }

    Widget textureSurface = kIsWeb
        ? HtmlElementView(viewType: _sourceTexture!.textureId.toString())
        : _flipY(Texture(textureId: _sourceTexture!.textureId));

    return Listener(
      onPointerDown: (event) {
        M3TouchPoint point = M3TouchPoint(
          Vector2(event.localPosition.dx, event.localPosition.dy),
          event.buttons,
          _getTime(),
        );
        M3Log.d('AppEngine', 'Pointer(${event.pointer}: down at ${point.toString()}');
        final touch = touchManager.onTouchDown(event.pointer, point);
        activeScene?.inputController?.onTouchDown(touch);
      },
      onPointerMove: (event) {
        M3TouchPoint point = M3TouchPoint(
          Vector2(event.localPosition.dx, event.localPosition.dy),
          event.buttons,
          _getTime(),
        );
        // M3Log.d('AppEngine', 'Pointer(${event.pointer}: move at ${point.toString()}');
        final touch = touchManager.onTouchMove(event.pointer, point);
        if (touch != null) {
          activeScene?.inputController?.onTouchMove(touch);
        }
      },
      onPointerUp: (event) {
        M3TouchPoint point = M3TouchPoint(
          Vector2(event.localPosition.dx, event.localPosition.dy),
          event.buttons,
          _getTime(),
        );
        M3Log.d('AppEngine', 'Pointer(${event.pointer}: up at ${point.toString()}');
        final touch = touchManager.onTouchUp(event.pointer, point);
        if (touch != null) {
          activeScene?.inputController?.onTouchUp(touch);
        }
        touchManager.clearInactive();
      },
      onPointerCancel: (event) {
        final Vector2 posTouch = Vector2(event.localPosition.dx, event.localPosition.dy);
        M3Log.d('AppEngine', 'Pointer(${event.pointer}) cancel at: $posTouch');
        touchManager.touches.remove(event.pointer);
      },
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          M3Log.d('AppEngine', 'Pointer(${event.pointer}) scroll: ${event.scrollDelta.dy}');
          activeScene?.inputController?.onScroll(event.scrollDelta.dy);
        }
      },
      child: textureSurface,
    );
  }

  Future<bool> onResize(int width, int height, double dpr) async {
    M3Log.i('AppEngine', 'onResize: ($width x $height) dpr: $dpr (init=$_didInit)');
    if (!_didInit) {
      return false;
    }

    if (width == appWidth && height == appHeight && dpr == devicePixelRatio) {
      M3Log.w('AppEngine', 'onResize: ignore');
      return false;
    }

    // so resize it
    final options = AngleOptions(width: width, height: height, dpr: dpr, useSurfaceProducer: true);
    if (PlatformInfo.isAndroid) {
      await _angle.deleteTexture(_sourceTexture!);
      _sourceTexture = await _angle.createTexture(options);
      // Fix: after an Android resize the GL context may change, so we must
      // update renderEngine.gl. Without this, all subsequent texture GL calls
      // (texStorage2D, texSubImage2D, etc.) will operate on the stale context
      // and silently fail, causing textures to appear missing.
      renderEngine.gl = _sourceTexture!.getContext();
    } else {
      await _angle.resize(_sourceTexture!, options);
    }

    appWidth = width;
    appHeight = height;
    devicePixelRatio = dpr;

    renderEngine.resize(width, height, dpr);
    resizeCameraViewport();
    // touch manager reset
    touchManager.clearAll();
    return true;
  }

  // application update and render
  // elapsed time since ticker started (absolute duration)
  Future<void> updateRender(Duration elapsed) async {
    if (!_updating && _didInit) {
      _updating = true;

      try {
        // delta time since last frame (relative duration)
        Duration delta = elapsed - _lastElapsed;
        final Duration maxDelta = Duration(milliseconds: 40);
        if (delta > maxDelta) {
          delta = maxDelta;
        }
        _lastElapsed = elapsed;

        _stopwatch.reset();
        _stopwatch.start();

        // check shader update if dirty
        renderEngine.programs.checkUpdate(renderEngine.options.shader);
        // application update then render
        _update(delta);
        await _render();

        _stopwatch.stop();

        // FPS calculation
        _fpsFrameCount++;
        int now = DateTime.now().millisecondsSinceEpoch;
        if (now - _fpsLastTime >= 1000) {
          _currentFps = _fpsFrameCount * 1000.0 / (now - _fpsLastTime);
          _fpsLastTime = now;
          _fpsFrameCount = 0;
        }
      } catch (e) {
        M3Log.e('AppEngine', 'updateRender: $e');
      } finally {
        _updating = false;
      }
    } else {
      M3Log.w('AppEngine', 'Too slow');
    }
  }

  // application update
  void _update(Duration delta) {
    double dt = delta.inMicroseconds / 1000000.0;
    double sdt = dt * timeScale;
    // M3Log.d('AppEngine', 'update= $delta');

    final scene = activeScene;
    if (scene != null) {
      scene.inputController?.update(dt);
      scene.update(sdt);
    }
  }

  // application render
  Future<void> _render() async {
    final scene = activeScene;
    if (scene != null) {
      // 0. attach scene lights for all lighting programs per-frame
      renderEngine.attachAllProgramsLights(scene);

      // 1. pre-render: shadow map, reflection, etc.
      // shadow map
      renderEngine.renderShadowMap(scene);

      // prepare render queue
      renderEngine.stats.enabled = true;
      renderEngine.stats.reset();
      renderEngine.mainContext.prepareRenderQueue(scene, scene.camera);
      renderEngine.stats.enabled = false;

      // capture reflection probe (environment map)
      if (renderEngine.mainContext.needsReflectionProbePass()) {
        for (var probe in renderEngine.probes) {
          probe.captureProbe(scene);
        }
      }
      // capture planar reflection
      if (renderEngine.mainContext.needsPlanarReflectionPass()) {
        renderEngine.planarReflection.capture(scene, M3PlanarPass.reflection); // above the plane
      }

      final water = scene.water;
      if (water != null) {
        water.captureWater();
      }
    }

    // 2. render active scene
    if (scene != null) {
      renderEngine.scenePass.render(scene);
    } else {
      bindMainFramebuffer();
    }

    // 3. render 2D: UI, text etc.
    renderEngine.stats.frames++;
    renderEngine.render2D();

    final gl = renderEngine.gl;
    gl.flush();
    // gl.finish(); // Macbear note: discard it

    // await _angle.updateTexture(_sourceTexture);

    await _sourceTexture!.signalNewFrameAvailable();
  }

  Widget _flipY(Widget widgetSrc) {
    // Flip Y only for Metal/iOS, Windows
    if (PlatformInfo.isIOS || PlatformInfo.isMacOS || PlatformInfo.isWindows) {
      return Transform.scale(scaleY: -1.0, child: widgetSrc);
    } else {
      return widgetSrc;
    }
  }
}
