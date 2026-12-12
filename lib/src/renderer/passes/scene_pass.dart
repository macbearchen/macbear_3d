// Macbear3D engine
import '../../m3_internal.dart';

/// scene render pass
class M3ScenePass {
  final renderEngine = M3AppEngine.instance.renderEngine;

  /// FBO render target
  late M3RenderTarget _target;
  M3Texture get texture => _target.texture;

  late M3RenderTarget _targetDepth;

  /// renderTarget from manager by key.
  M3ScenePass(String keyRt) {
    _target = renderEngine.renderTargets.get(keyRt);
    _targetDepth = renderEngine.renderTargets.get('${keyRt}Depth');
  }

  /// main scene render
  void render(M3Scene scene) {
    final options = renderEngine.options;

    if (options.usePostProcess) {
      _target.bind();
      renderEngine.clearBackground(M3AppEngine.backgroundColor);
    }

    // draw skybox
    if (scene.skybox != null) {
      scene.skybox!.drawSkybox(scene.camera);
    }

    final gl = renderEngine.gl;
    // set default GL state
    gl.frontFace(WebGL.CCW);
    gl.enable(WebGL.CULL_FACE);
    gl.enable(WebGL.DEPTH_TEST);
    gl.depthMask(true);
    gl.depthFunc(WebGL.LEQUAL);

    gl.disable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA); // WebGL.ONE

    if (!options.debug.wireframe) {
      // get scene program
      final prog = renderEngine.getSceneProgram(scene);

      // main context render pass
      renderEngine.mainContext.renderColorPass(prog);

      // scene depth
      final sceneDepth = _target.depthTexture;
      if (sceneDepth != null) {
        gl.disable(WebGL.DEPTH_TEST);
        _targetDepth.bind();
        renderEngine.clearBackground(M3AppEngine.backgroundColor);
        M3PostProcess.drawFullscreen(sceneDepth, program: M3PostProcess.programSceneDepth, tonemapMode: .none);
        gl.enable(WebGL.DEPTH_TEST);
      }

      // Rebind the framebuffer the scene was rendered into. With post
      // processing off that is the main framebuffer; binding _target
      // here would send reflection/water/helper into a target that is
      // never presented. Don't clear: the scene is already drawn.
      if (options.usePostProcess) {
        _target.bind();
      } else {
        M3AppEngine.instance.bindMainFramebuffer(clear: false);
      }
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
    if (!options.usePostProcess) {
      return;
    }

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
