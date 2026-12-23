// Macbear3D engine
import '../m3_internal.dart';

import '../shaders_gen/Mirror.es3.frag.g.dart';
// import '../shaders_gen/Mirror.es3.vert.g.dart';
import '../shaders_gen/Rect.es3.frag.g.dart';
import '../shaders_gen/Rect.es3.vert.g.dart';
import '../shaders_gen/Simple.es3.frag.g.dart';
import '../shaders_gen/Simple.es3.vert.g.dart';
import '../shaders_gen/SimpleLighting.es3.frag.g.dart';
import '../shaders_gen/SimpleLighting.es3.vert.g.dart';
import '../shaders_gen/Skybox.es3.frag.g.dart';
import '../shaders_gen/Skybox.es3.vert.g.dart';
import '../shaders_gen/SkyboxReflect.es3.vert.g.dart';
import '../shaders_gen/TexturedLighting.es3.frag.g.dart';
import '../shaders_gen/TexturedLighting.es3.vert.g.dart';
import '../shaders_gen/DepthMasked.es3.frag.g.dart';
import '../shaders_gen/DepthMasked.es3.vert.g.dart';
import '../shaders_gen/Water.es3.frag.g.dart';
import '../shaders_gen/Water.es3.vert.g.dart';
// GLSL functions include
import '../shaders_gen/glsl/FogFS.es3.glsl.g.dart';
import '../shaders_gen/glsl/LightFS.es3.glsl.g.dart';
import '../shaders_gen/glsl/PixelFS.es3.glsl.g.dart';
import '../shaders_gen/glsl/ShadowFS.es3.glsl.g.dart';
import '../shaders_gen/glsl/ShadowVS.es3.glsl.g.dart';
import '../shaders_gen/glsl/SkinningVS.es3.glsl.g.dart';
import '../shaders_gen/glsl/SurfaceGeometry.glsl.g.dart';

/// Compiles a shader program on first access instead of at engine
/// init; unused variants (masked/normalmap/water/...) cost nothing
/// until a scene actually draws with them.
class _LazyProgram<T extends M3Program> {
  T? _compiled;
  T Function()? _factory;
  void set(T Function() factory) {
    _compiled?.dispose();
    _compiled = null;
    _factory = factory;
  }

  T get value => _compiled ??= _compile();
  T _compile() {
    final prog = _factory!();
    // Attach active scene lights on first compile so a variant compiled
    // mid-frame (after attachAllProgramsLights) is still lit on frame 1.
    if (prog is M3ProgramLighting) {
      final scene = M3AppEngine.instance.activeScene;
      if (scene != null) {
        prog.attachSceneLights(scene);
      }
    }
    return prog;
  }

  T? get compiled => _compiled;
  void dispose() {
    _compiled?.dispose();
    _compiled = null;
  }
}

class M3ProgramManager {
  // Skinning vertex-shader prefix with the selected MAX_BONES.
  // The define must precede SkinningVS (which has #ifndef MAX_BONES).
  String get _skinningVS => '#define MAX_BONES ${M3Program.maxBones}\n$SkinningVS_glsl';
  // ignore: non_constant_identifier_names
  String get _SkinNormalVS_glsl => '#define ENABLE_NORMAL\n$_skinningVS';

  // ------------------------------
  // Programs
  // ------------------------------
  final _lazy_programSimple = _LazyProgram<M3Program>();
  M3Program get programSimple => _lazy_programSimple.value;
  final _lazy_programSkybox = _LazyProgram<M3Program>();
  M3Program get programSkybox => _lazy_programSkybox.value;
  final _lazy_programRectangle = _LazyProgram<M3Program>();
  M3Program get programRectangle => _lazy_programRectangle.value;
  final _lazy_programMirror = _LazyProgram<M3Program>();
  M3Program get programMirror => _lazy_programMirror.value;
  final _lazy_programWater = _LazyProgram<M3ProgramWater>();
  M3ProgramWater get programWater => _lazy_programWater.value;
  final _lazy_programWaterCSM = _LazyProgram<M3ProgramWaterCSM>();
  M3ProgramWaterCSM get programWaterCSM => _lazy_programWaterCSM.value;
  final _lazy_programSkyboxReflect = _LazyProgram<M3ProgramEye>();
  M3ProgramEye get programSkyboxReflect => _lazy_programSkyboxReflect.value;

  // depth-only masked: skinning + alpha test (for shadow depth pass)
  final _lazy_programDepth = _LazyProgram<M3Program>();
  M3Program get programDepth => _lazy_programDepth.value;
  final _lazy_programDepthMasked = _LazyProgram<M3Program>();
  M3Program get programDepthMasked => _lazy_programDepthMasked.value;
  // with lighting
  final _lazy_programSimpleLighting = _LazyProgram<M3ProgramLighting>();
  M3ProgramLighting get programSimpleLighting => _lazy_programSimpleLighting.value;

  // with texture
  final _lazy_programTexture = _LazyProgram<M3ProgramLighting>();
  M3ProgramLighting get programTexture => _lazy_programTexture.value;
  final _lazy_programShadow = _LazyProgram<M3ProgramShadow>();
  M3ProgramShadow get programShadow => _lazy_programShadow.value;
  // with texture and normal map
  final _lazy_programTextureNormalmap = _LazyProgram<M3ProgramLighting>();
  M3ProgramLighting get programTextureNormalmap => _lazy_programTextureNormalmap.value;
  final _lazy_programShadowNormalmap = _LazyProgram<M3ProgramShadow>();
  M3ProgramShadow get programShadowNormalmap => _lazy_programShadowNormalmap.value;
  // with masked (alpha test)
  final _lazy_programTextureMasked = _LazyProgram<M3ProgramLighting>();
  M3ProgramLighting get programTextureMasked => _lazy_programTextureMasked.value;
  final _lazy_programShadowMasked = _LazyProgram<M3ProgramShadow>();
  M3ProgramShadow get programShadowMasked => _lazy_programShadowMasked.value;
  // with masked (alpha test) and normal map
  final _lazy_programTextureNormalmapMasked = _LazyProgram<M3ProgramLighting>();
  M3ProgramLighting get programTextureNormalmapMasked => _lazy_programTextureNormalmapMasked.value;
  final _lazy_programShadowNormalmapMasked = _LazyProgram<M3ProgramShadow>();
  M3ProgramShadow get programShadowNormalmapMasked => _lazy_programShadowNormalmapMasked.value;

  /// All currently compiled lighting programs.
  /// Uncompiled variants attach active scene lights upon first compile.
  Iterable<M3ProgramLighting> get lightingPrograms => [
    _lazy_programTexture.compiled,
    _lazy_programTextureNormalmap.compiled,
    _lazy_programShadow.compiled,
    _lazy_programShadowNormalmap.compiled,
    _lazy_programTextureMasked.compiled,
    _lazy_programTextureNormalmapMasked.compiled,
    _lazy_programShadowMasked.compiled,
    _lazy_programShadowNormalmapMasked.compiled,
  ].whereType<M3ProgramLighting>();

  /// Get the lighting program corresponding to the variant key combinations
  M3ProgramLighting getLightingProgramByVariant(int variantKey) {
    final bool hasAlpha = (variantKey & M3ShaderVariantBits.enableAlphaTest) != 0;
    final bool hasNormal = (variantKey & M3ShaderVariantBits.enableNormalMap) != 0;
    final bool hasShadow = (variantKey & M3ShaderVariantBits.enableShadowReceive) != 0;

    if (hasShadow) {
      if (hasNormal) {
        return hasAlpha ? programShadowNormalmapMasked : programShadowNormalmap;
      } else {
        return hasAlpha ? programShadowMasked : programShadow;
      }
    } else {
      if (hasNormal) {
        return hasAlpha ? programTextureNormalmapMasked : programTextureNormalmap;
      } else {
        return hasAlpha ? programTextureMasked : programTexture;
      }
    }
  }

  M3ProgramManager() {
    M3Log.i('M3ProgramManager', 'initializing shader programs...');
    // Auto-select MAX_BONES from the device uniform budget before
    // compiling any skinning program (manual override wins).
    try {
      final maxVectors = PlatformInfo.getGLInteger(WebGL.MAX_VERTEX_UNIFORM_VECTORS);
      if (maxVectors > 0) {
        final selected = M3Program.autoSelectMaxBones(maxVectors);
        M3Log.i('M3ProgramManager', 'MAX_VERTEX_UNIFORM_VECTORS=$maxVectors, MAX_BONES=$selected');
      } else {
        M3Log.w('M3ProgramManager', 'uniform-vector query unavailable ($maxVectors); MAX_BONES=${M3Program.maxBones}');
      }
    } catch (e) {
      M3Log.w('M3ProgramManager', 'uniform-vector query failed ($e); MAX_BONES=${M3Program.maxBones}');
    }
    _lazy_programSimple.set(() => M3Program(_skinningVS + Simple_vert, Simple_frag));
    _lazy_programSkybox.set(() => M3Program(Skybox_vert, Skybox_frag));
    _lazy_programRectangle.set(() => M3Program(Rect_vert, Rect_frag));
    _lazy_programSkyboxReflect.set(
      () =>
          M3ProgramEye(_SkinNormalVS_glsl + SkyboxReflect_vert, Skybox_frag, reflectionType: M3ReflectionType.cubemap),
    );
    _lazy_programSimpleLighting.set(
      () => M3ProgramLighting(_SkinNormalVS_glsl + SimpleLighting_vert, SimpleLighting_frag),
    );

    // plane reflection (mirror / water)
    // programMirror = M3Program(Mirror_vert, Mirror_frag);
    _lazy_programMirror.set(
      () => M3Program(_skinningVS + Simple_vert, Mirror_frag, reflectionType: M3ReflectionType.planar),
    );

    // depth-only masked: skinning + alpha test (for shadow depth pass)
    String vsDepth = _skinningVS + DepthMasked_vert;
    String fsDepth = DepthMasked_frag;
    _lazy_programDepth.set(() => M3Program(vsDepth, fsDepth)..name = 'Depth');
    _lazy_programDepthMasked.set(
      () =>
          M3Program('#define ENABLE_ALPHA_TEST \n$vsDepth', '#define ENABLE_ALPHA_TEST \n$fsDepth')
            ..name = 'DepthMasked',
    );

    // lighting related programs
    setLightingProgram(M3ShaderOptions());

    M3Log.i('M3ProgramManager', 'all programs initialized.');
  }

  String _getShadowFS(M3ShaderOptions options) {
    // shadow map, CSM, PCF
    String strShadowFS = ShadowFS_glsl;

    // PCF - 0:none, 1:default(4-tap), 2:3x3, 3:5x5
    if (options.pcf == 1) {
      strShadowFS = "#define ENABLE_PCF \n$strShadowFS";
    } else if (options.pcf == 2) {
      strShadowFS = "#define ENABLE_PCF_3x3 \n$strShadowFS";
    } else if (options.pcf == 3) {
      strShadowFS = "#define ENABLE_PCF_5x5 \n$strShadowFS";
    }
    return strShadowFS;
  }

  void setLightingProgram(M3ShaderOptions options) {
    // texture lighting program
    String strVert = _SkinNormalVS_glsl + TexturedLighting_vert;
    String strFrag = SurfaceGeometry_glsl + TexturedLighting_frag;

    // pixel lighting: phong shading, cartoon, PBR, IBL
    if (options.perPixel) {
      if (options.pbr) {
        // ES3 PBR: Use modern ES3 shaders
        strVert = "#define ENABLE_PBR \n$strVert";
        strFrag = "#define ENABLE_PBR \n$strFrag";
        if (options.ibl) {
          strFrag = "#define ENABLE_IBL \n$strFrag";
        }
      } else {
        // ES2 Lighting: phong shading, cartoon
        if (options.cartoon) {
          strFrag = "#define ENABLE_CARTOON \n$strFrag";
        }
      }
      // add pixel lighting shader to vertex/fragment shader for final result
      strVert = "#define ENABLE_PIXEL_LIGHTING \n$strVert";
      strFrag = "#define ENABLE_PIXEL_LIGHTING \n$strFrag";
      if (options.pointLights || options.spotLights) {
        // LightFS_glsl is appended once; defines select which code is active
        if (options.pointLights) {
          strFrag = "#define ENABLE_POINT_LIGHTS \n$strFrag";
        }
        if (options.spotLights) {
          strFrag = "#define ENABLE_SPOT_LIGHTS \n$strFrag";
        }
        strFrag = "$strFrag \n$LightFS_glsl";
      }
      strFrag = strFrag + PixelFS_glsl;
    }

    if (options.fog) {
      strVert = "#define ENABLE_FOG \n$strVert";
      strFrag = "#define ENABLE_FOG \n$strFrag \n$FogFS_glsl";
    }

    M3Log.i('setLightingProgram', 'prepare lighting');
    _lazy_programTexture.set(() => M3ProgramLighting(strVert, strFrag));
    final strFragMasked = "#define ENABLE_ALPHA_TEST \n$strFrag";
    _lazy_programTextureMasked.set(() => M3ProgramLighting(strVert, strFragMasked));

    // NormalMap variant programs
    final String strVertNormalmap = "#define ENABLE_NORMALMAP \n$strVert";
    final String strFragNormalmap = "#define ENABLE_NORMALMAP \n$strFrag";
    final String strFragNormalmapMasked = "#define ENABLE_NORMALMAP \n$strFragMasked";
    _lazy_programTextureNormalmap.set(() => M3ProgramLighting(strVertNormalmap, strFragNormalmap));
    _lazy_programTextureNormalmapMasked.set(() => M3ProgramLighting(strVertNormalmap, strFragNormalmapMasked));

    // PCF: Percentage Closer Filtering
    String strShadowFS = _getShadowFS(options);

    // shadow map, CSM
    String vsShadow = ShadowVS_glsl + strVert; // shadow vertex shader
    String fsShadow = strFrag + strShadowFS; // shadow fragment shader

    // ENABLE_SPOT_SHADOW must be prepended AFTER ShadowVS_glsl so the define
    // appears before ShadowVS_glsl in the final string (preprocessor reads top-down)
    final bool useShadow = M3AppEngine.instance.renderEngine.options.useShadow;
    if (options.spotLights && useShadow) {
      vsShadow = "#define ENABLE_SPOT_SHADOW \n$vsShadow";
      fsShadow = "#define ENABLE_SPOT_SHADOW \n$fsShadow";
    }

    // Shadow program: programShadowmap when csmCount == 0, programShadowCSM when csmCount > 0
    if (options.csmCount == 0) {
      M3Log.i('setLightingProgram', 'prepare shadowmap (CSM=0)');
      vsShadow = "#define ENABLE_SHADOW_MAP \n$vsShadow";
      fsShadow = "#define ENABLE_SHADOW_MAP \n$fsShadow";
      final fsShadowMasked = "#define ENABLE_ALPHA_TEST \n$fsShadow";
      {
        final vs = vsShadow, fs = fsShadow;
        _lazy_programShadow.set(() => M3ProgramShadowmap(vs, fs));
      }
      {
        final vs = vsShadow;
        _lazy_programShadowMasked.set(() => M3ProgramShadowmap(vs, fsShadowMasked));
      }

      String vsShadowNormalmap = "#define ENABLE_NORMALMAP \n$vsShadow";
      String fsShadowNormalmap = "#define ENABLE_NORMALMAP \n$fsShadow";
      _lazy_programShadowNormalmap.set(() => M3ProgramShadowmap(vsShadowNormalmap, fsShadowNormalmap));
      String fsShadowNormalmapMasked = "#define ENABLE_ALPHA_TEST \n$fsShadowNormalmap";
      _lazy_programShadowNormalmapMasked.set(() => M3ProgramShadowmap(vsShadowNormalmap, fsShadowNormalmapMasked));
    } else {
      M3Log.i('setLightingProgram', 'prepare shadow CSM (count=${options.csmCount})');
      final String csmDefine = options.csmOnFS ? "#define ENABLE_SHADOW_CSM_FS \n" : "#define ENABLE_SHADOW_CSM_VS \n";
      vsShadow = "$csmDefine \n$vsShadow";
      fsShadow = "$csmDefine \n$fsShadow";
      {
        final vs = vsShadow, fs = fsShadow;
        _lazy_programShadow.set(() => M3ProgramShadowCSM(vs, fs));
      }
      final fsShadowMasked = "#define ENABLE_ALPHA_TEST \n$fsShadow";
      {
        final vs = vsShadow;
        _lazy_programShadowMasked.set(() => M3ProgramShadowCSM(vs, fsShadowMasked));
      }

      String vsShadowNormalmap = "#define ENABLE_NORMALMAP \n$vsShadow";
      String fsShadowNormalmap = "#define ENABLE_NORMALMAP \n$fsShadow";
      _lazy_programShadowNormalmap.set(() => M3ProgramShadowCSM(vsShadowNormalmap, fsShadowNormalmap));
      String fsShadowNormalmapMasked = "#define ENABLE_ALPHA_TEST \n$fsShadowNormalmap";
      _lazy_programShadowNormalmapMasked.set(() => M3ProgramShadowCSM(vsShadowNormalmap, fsShadowNormalmapMasked));
    }

    _setWaterProgram(options);
  }

  void _setWaterProgram(M3ShaderOptions options) {
    // water program without shadow
    String vsWater = _skinningVS + Water_vert;
    String fsWater = SurfaceGeometry_glsl + Water_frag;
    fsWater = "#define ENABLE_WATER_SPECULAR \n$fsWater";

    if (options.pointLights || options.spotLights) {
      if (options.pointLights) {
        fsWater = "#define ENABLE_POINT_LIGHTS \n$fsWater";
      }
      if (options.spotLights) {
        fsWater = "#define ENABLE_SPOT_LIGHTS \n$fsWater";
      }
      fsWater = "$fsWater \n$LightFS_glsl";
    }
    if (options.fog) {
      vsWater = "#define ENABLE_FOG \n$vsWater";
      fsWater = "#define ENABLE_FOG \n$fsWater \n$FogFS_glsl";
    }
    M3Log.i('setLightingProgram', 'prepare water');
    {
      final vs = vsWater, fs = fsWater;
      _lazy_programWater.set(() => M3ProgramWater(vs, fs));
    }

    // water program with shadow CSM and PCF(Percentage Closer Filtering)
    final String csmDefine = options.csmOnFS ? "#define ENABLE_SHADOW_CSM_FS \n" : "#define ENABLE_SHADOW_CSM_VS \n";
    vsWater = "$csmDefine \n$ShadowVS_glsl \n$vsWater";
    fsWater = "$csmDefine \n$fsWater \n${_getShadowFS(options)}";
    _lazy_programWaterCSM.set(() => M3ProgramWaterCSM(vsWater, fsWater));
  }

  void checkUpdate(M3ShaderOptions options) {
    if (options.isDirty) {
      setLightingProgram(options);
      options.isDirty = false;
    }
  }

  void dispose() {
    // Only compiled programs hold GL objects; uncompiled variants
    // dispose as no-ops.
    for (final lazy in [
      _lazy_programSimple,
      _lazy_programSkybox,
      _lazy_programRectangle,
      _lazy_programMirror,
      _lazy_programWater,
      _lazy_programWaterCSM,
      _lazy_programSkyboxReflect,
      _lazy_programSimpleLighting,
      _lazy_programDepth,
      _lazy_programDepthMasked,
      _lazy_programTexture,
      _lazy_programShadow,
      _lazy_programTextureMasked,
      _lazy_programShadowMasked,
      _lazy_programTextureNormalmap,
      _lazy_programShadowNormalmap,
      _lazy_programTextureNormalmapMasked,
      _lazy_programShadowNormalmapMasked,
    ]) {
      lazy.dispose();
    }
  }
}
