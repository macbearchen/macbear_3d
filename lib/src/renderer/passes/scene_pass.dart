// Macbear3D engine
import '../../m3_internal.dart';

/// scene render pass
class M3ScenePass {
  final renderEngine = M3AppEngine.instance.renderEngine;

  /// FBO render target
  final String _keyRt;
  late M3RenderTarget _target;
  M3Texture get texture => _target.texture;

  M3RenderTarget? _targetColor;
  late M3RenderTarget _targetDepth;

  /// renderTarget from manager by key.
  M3ScenePass(String keyRt) : _keyRt = keyRt {
    _target = renderEngine.renderTargets.get(keyRt);
    _targetDepth = renderEngine.renderTargets.get('${keyRt}Depth');
  }

  /// main scene render
  void render(M3Scene scene) {
    final options = renderEngine.options;

    _target.bind();
    renderEngine.clearBackground(M3AppEngine.backgroundColor);

    final gl = renderEngine.gl;
    // Set default GL state before anything draws (skybox included),
    // so no pass inherits last frame's post-process/2D state.
    gl.frontFace(WebGL.CCW);
    gl.enable(WebGL.CULL_FACE);
    gl.enable(WebGL.DEPTH_TEST);
    gl.depthMask(true);
    gl.depthFunc(WebGL.LEQUAL);

    gl.disable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA); // WebGL.ONE

    // draw skybox
    if (scene.skybox != null) {
      scene.skybox!.drawSkybox(scene.camera);
      // skybox toggles depth/cull/blend; restore scene defaults
      gl.enable(WebGL.CULL_FACE);
      gl.enable(WebGL.DEPTH_TEST);
      gl.depthMask(true);
      gl.disable(WebGL.BLEND);
    }

    if (!options.debug.wireframe) {
      // get scene program
      final prog = renderEngine.getSceneProgram(scene);
      final mainContext = renderEngine.mainContext;

      // 1. Opaque + Masked pass
      mainContext.renderOpaquePass(prog);

      // 2. Snapshot opaque sceneColor for transmission & water refraction
      final needsWaterRefraction = scene.water != null && scene.water!.visible && scene.water!.refractionEnabled;
      if (mainContext.needsTransmissionPass || needsWaterRefraction) {
        _targetColor ??= renderEngine.renderTargets.get('${_keyRt}Color');
        _target.blitColorTo(_targetColor!);
      }

      // 3. Transmission + Transparent passes
      mainContext.renderTransmissionPass(prog);
      mainContext.renderTransparentPass(prog);

      // scene depth
      final sceneDepth = _target.depthTexture;
      if (sceneDepth != null) {
        gl.disable(WebGL.DEPTH_TEST);
        _targetDepth.bind();
        renderEngine.clearBackground(M3AppEngine.backgroundColor);
        M3PostProcess.drawFullscreen(sceneDepth, program: M3PostProcess.programSceneDepth, tonemapMode: .none);
        gl.enable(WebGL.DEPTH_TEST);
        gl.enable(WebGL.CULL_FACE);
        gl.depthMask(true);
      }

      // Rebind scene target; don't clear because the scene is already drawn.
      _target.bind();
      // reflection pass:
      // 1. cubemap reflection (only if not using single-pass IBL)
      // 2. planar reflection
      if (options.usePlanarReflection) {
        renderEngine.mainContext.renderReflectionPass();
      }

      // post render water
      scene.water?.render();
    } else {
      // wireframe
      renderEngine.mainContext.renderWireframePass();
      // water wireframe
      scene.water?.render(fillMode: .wireframe);
    }

    // helper
    _renderHelper(scene);

    // apply post process effects
    final useBloom = options.useBloom;
    final useFxaa = options.useFxaa;
    final useDof = options.useDof && _target.depthTexture != null;

    // Optional: Pre-composite / Pre-tonemap Depth of Field (DOF) in HDR space
    M3Texture colorInput = _target.texture;
    if (useDof) {
      final cam = scene.camera;
      renderEngine.dofPass.render(
        colorInput,
        _target.depthTexture!,
        near: cam.nearClip,
        far: cam.farClip,
        focusDistance: options.dofFocusDistance,
        focusRange: options.dofFocusRange,
        bokehRadius: options.dofBokehRadius,
      );
      colorInput = renderEngine.dofPass.texture;
    }

    if (useBloom) {
      // 1. Run Bloom Pass (bright pass extraction + pingpong blur)
      renderEngine.bloomPass.render(colorInput);

      if (useFxaa) {
        // Composite to LDR intermediate target first
        final ldrTarget = renderEngine.renderTargets.get('ldr_post');
        ldrTarget.bind();
        M3PostProcess.drawComposite(
          colorInput,
          renderEngine.bloomPass.texture,
          bloomIntensity: options.bloomIntensity,
          tonemapMode: options.tonemapMode,
          exposure: options.exposure,
        );

        // Apply FXAA directly to default framebuffer
        M3AppEngine.instance.bindMainFramebuffer();
        M3PostProcess.drawFxaa(ldrTarget.texture);
      } else {
        // Composite directly to screen
        M3AppEngine.instance.bindMainFramebuffer();
        M3PostProcess.drawComposite(
          colorInput,
          renderEngine.bloomPass.texture,
          bloomIntensity: options.bloomIntensity,
          tonemapMode: options.tonemapMode,
          exposure: options.exposure,
        );
      }
    } else {
      if (useFxaa) {
        // Tonemap to LDR intermediate target first
        final ldrTarget = renderEngine.renderTargets.get('ldr_post');
        ldrTarget.bind();
        M3PostProcess.drawFullscreen(colorInput, tonemapMode: options.tonemapMode, exposure: options.exposure);

        // Apply FXAA directly to default framebuffer
        M3AppEngine.instance.bindMainFramebuffer();
        M3PostProcess.drawFxaa(ldrTarget.texture);
      } else {
        // Bind default framebuffer and draw fullscreen with tonemap directly to screen
        M3AppEngine.instance.bindMainFramebuffer();
        M3PostProcess.drawFullscreen(colorInput, tonemapMode: options.tonemapMode, exposure: options.exposure);
      }
    }
  }

  void _renderHelper(M3Scene scene) {
    final progSimple = renderEngine.programs.programSimple;

    // draw debug: only implement when needed
    scene.debugDraw();

    final debugOptions = renderEngine.options.debug;

    // draw Helper
    if (debugOptions.showHelpers != M3HelperType.none) {
      scene.drawHelper(debugOptions.showHelpers);
    }

    // draw camera frustums
    if (debugOptions.showCamera) {
      scene.drawCameraHelper();
      // for debug camera frustum only
      M3Resources.debugCamera?.drawHelper(progSimple, scene.camera);

      if (renderEngine.mainContext.needsPlanarReflectionPass()) {
        // renderEngine.planarReflection.drawReflectionCamera(scene.camera); // remark for ignore
      }
    }

    // draw light helper
    if (debugOptions.showLight) {
      if (M3Resources.debugCamera != null) {
        // for debug directional light frustum only
        scene.dirLight.updateShadowCascades(M3Resources.debugCamera!);
      }
      scene.dirLight.drawHelper(progSimple, scene.camera);
      scene.drawLightHelper(drawBulb: false);
    }
    if (debugOptions.lightBulb) {
      scene.drawLightHelper();
    }
  }
}
