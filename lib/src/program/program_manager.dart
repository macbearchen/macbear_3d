// Macbear3D engine
import '../m3_internal.dart';

import '../shaders_gen/Mirror.es3.frag.g.dart';
// import '../shaders_gen/Mirror.es3.vert.g.dart';
import '../shaders_gen/Rect.es3.frag.g.dart';
import '../shaders_gen/Rect.es3.vert.g.dart';
import '../shaders_gen/Simple.es3.frag.g.dart';
import '../shaders_gen/Simple.es3.vert.g.dart';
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

class M3ProgramManager {
  // ignore: non_constant_identifier_names
  final _SkinNormalVS_glsl = "#define ENABLE_NORMAL \n$SkinningVS_glsl";

  // ------------------------------
  // Programs
  // ------------------------------
  late M3Program programSimple;
  late M3Program programSkybox;
  late M3Program programRectangle;
  late M3Program programMirror; // plane reflection (mirror / water)
  late M3ProgramWater programWater; // water no shadow
  late M3ProgramWaterCSM programWaterCSM; // water shadow CSM
  late M3ProgramEye programSkyboxReflect;

  // depth-only masked: skinning + alpha test (for shadow depth pass)
  late M3Program programDepthMasked;
  // with lighting
  late M3ProgramLighting programSimpleLighting;

  // with texture
  late M3ProgramLighting programTexture;
  late M3ProgramShadow programShadow;
  // with texture and normal map
  late M3ProgramLighting programTextureNormalmap;
  late M3ProgramShadow programShadowNormalmap;
  // with masked (alpha test)
  late M3ProgramLighting programTextureMasked;
  late M3ProgramShadow programShadowMasked;
  // with masked (alpha test) and normal map
  late M3ProgramLighting programTextureNormalmapMasked;
  late M3ProgramShadow programShadowNormalmapMasked;

  // instanced variants
  late M3ProgramLighting programTextureInstanced;
  late M3ProgramShadow programShadowInstanced;
  late M3ProgramLighting programTextureNormalmapInstanced;
  late M3ProgramShadow programShadowNormalmapInstanced;
  late M3ProgramLighting programTextureMaskedInstanced;
  late M3ProgramShadow programShadowMaskedInstanced;
  late M3ProgramLighting programTextureNormalmapMaskedInstanced;
  late M3ProgramShadow programShadowNormalmapMaskedInstanced;

  /// All currently initialized lighting programs
  Iterable<M3ProgramLighting> get lightingPrograms => [
    programTexture,
    programTextureNormalmap,
    programShadow,
    programShadowNormalmap,
    programTextureMasked,
    programTextureNormalmapMasked,
    programShadowMasked,
    programShadowNormalmapMasked,
    programTextureInstanced,
    programTextureNormalmapInstanced,
    programShadowInstanced,
    programShadowNormalmapInstanced,
    programTextureMaskedInstanced,
    programTextureNormalmapMaskedInstanced,
    programShadowMaskedInstanced,
    programShadowNormalmapMaskedInstanced,
  ];

  /// Get the lighting program corresponding to the 16 variant key combinations
  M3ProgramLighting getLightingProgramByVariant(int variantKey) {
    final bool hasAlpha = (variantKey & M3ShaderVariantBits.enableAlphaTest) != 0;
    final bool hasNormal = (variantKey & M3ShaderVariantBits.enableNormalMap) != 0;
    final bool hasShadow = (variantKey & M3ShaderVariantBits.enableShadowReceive) != 0;
    final bool hasInstancing = (variantKey & M3ShaderVariantBits.enableInstancing) != 0;

    if (hasInstancing) {
      if (hasShadow) {
        if (hasNormal) {
          return hasAlpha ? programShadowNormalmapMaskedInstanced : programShadowNormalmapInstanced;
        } else {
          return hasAlpha ? programShadowMaskedInstanced : programShadowInstanced;
        }
      } else {
        if (hasNormal) {
          return hasAlpha ? programTextureNormalmapMaskedInstanced : programTextureNormalmapInstanced;
        } else {
          return hasAlpha ? programTextureMaskedInstanced : programTextureInstanced;
        }
      }
    }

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
    programSimple = M3Program(SkinningVS_glsl + Simple_vert, Simple_frag);
    programSkybox = M3Program(Skybox_vert, Skybox_frag);
    programRectangle = M3Program(Rect_vert, Rect_frag);
    programSkyboxReflect = M3ProgramEye(
      _SkinNormalVS_glsl + SkyboxReflect_vert,
      Skybox_frag,
      reflectionType: M3ReflectionType.cubemap,
    );
    programSimpleLighting = M3ProgramLighting(_SkinNormalVS_glsl + SimpleLighting_vert, Simple_frag);

    // plane reflection (mirror / water)
    // programMirror = M3Program(Mirror_vert, Mirror_frag);
    programMirror = M3Program(SkinningVS_glsl + Simple_vert, Mirror_frag, reflectionType: M3ReflectionType.planar);

    // depth-only masked: skinning + alpha test (for shadow depth pass)
    programDepthMasked = M3Program(SkinningVS_glsl + DepthMasked_vert, '#define ENABLE_ALPHA_TEST \n$DepthMasked_frag');
    programDepthMasked.name = 'DepthMasked';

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

  bool _isLightingInitialized = false;

  void setLightingProgram(M3ShaderOptions options) {
    if (_isLightingInitialized) {
      programTexture.dispose();
      programShadow.dispose();
      programTextureMasked.dispose();
      programShadowMasked.dispose();

      programTextureNormalmap.dispose();
      programShadowNormalmap.dispose();
      programTextureNormalmapMasked.dispose();
      programShadowNormalmapMasked.dispose();

      programTextureInstanced.dispose();
      programShadowInstanced.dispose();
      programTextureMaskedInstanced.dispose();
      programShadowMaskedInstanced.dispose();

      programTextureNormalmapInstanced.dispose();
      programShadowNormalmapInstanced.dispose();
      programTextureNormalmapMaskedInstanced.dispose();
      programShadowNormalmapMaskedInstanced.dispose();
    }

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
    programTexture = M3ProgramLighting(strVert, strFrag);
    final strFragMasked = "#define ENABLE_ALPHA_TEST \n$strFrag";
    programTextureMasked = M3ProgramLighting(strVert, strFragMasked);

    // Instanced variants (no shadow)
    final String strVertInstanced = "#define ENABLE_INSTANCING \n$strVert";
    programTextureInstanced = M3ProgramLighting(strVertInstanced, strFrag);
    programTextureMaskedInstanced = M3ProgramLighting(strVertInstanced, strFragMasked);

    // NormalMap variant programs
    final String strVertNormalmap = "#define ENABLE_NORMALMAP \n$strVert";
    final String strFragNormalmap = "#define ENABLE_NORMALMAP \n$strFrag";
    final String strFragNormalmapMasked = "#define ENABLE_NORMALMAP \n$strFragMasked";
    programTextureNormalmap = M3ProgramLighting(strVertNormalmap, strFragNormalmap);
    programTextureNormalmapMasked = M3ProgramLighting(strVertNormalmap, strFragNormalmapMasked);

    final String strVertNormalmapInstanced = "#define ENABLE_NORMALMAP \n$strVertInstanced";
    programTextureNormalmapInstanced = M3ProgramLighting(strVertNormalmapInstanced, strFragNormalmap);
    programTextureNormalmapMaskedInstanced = M3ProgramLighting(strVertNormalmapInstanced, strFragNormalmapMasked);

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
      programShadow = M3ProgramShadowmap(vsShadow, fsShadow);
      programShadowMasked = M3ProgramShadowmap(vsShadow, fsShadowMasked);

      final vsShadowInstanced = "#define ENABLE_INSTANCING \n$vsShadow";
      programShadowInstanced = M3ProgramShadowmap(vsShadowInstanced, fsShadow);
      programShadowMaskedInstanced = M3ProgramShadowmap(vsShadowInstanced, fsShadowMasked);

      String vsShadowNormalmap = "#define ENABLE_NORMALMAP \n$vsShadow";
      String fsShadowNormalmap = "#define ENABLE_NORMALMAP \n$fsShadow";
      programShadowNormalmap = M3ProgramShadowmap(vsShadowNormalmap, fsShadowNormalmap);
      String fsShadowNormalmapMasked = "#define ENABLE_ALPHA_TEST \n$fsShadowNormalmap";
      programShadowNormalmapMasked = M3ProgramShadowmap(vsShadowNormalmap, fsShadowNormalmapMasked);

      String vsShadowNormalmapInstanced = "#define ENABLE_NORMALMAP \n$vsShadowInstanced";
      programShadowNormalmapInstanced = M3ProgramShadowmap(vsShadowNormalmapInstanced, fsShadowNormalmap);
      programShadowNormalmapMaskedInstanced = M3ProgramShadowmap(vsShadowNormalmapInstanced, fsShadowNormalmapMasked);
    } else {
      M3Log.i('setLightingProgram', 'prepare shadow CSM (count=${options.csmCount})');
      final String csmDefine = options.csmOnFS ? "#define ENABLE_SHADOW_CSM_FS \n" : "#define ENABLE_SHADOW_CSM_VS \n";
      vsShadow = "$csmDefine \n$vsShadow";
      fsShadow = "$csmDefine \n$fsShadow";
      programShadow = M3ProgramShadowCSM(vsShadow, fsShadow);
      final fsShadowMasked = "#define ENABLE_ALPHA_TEST \n$fsShadow";
      programShadowMasked = M3ProgramShadowCSM(vsShadow, fsShadowMasked);

      final vsShadowInstanced = "#define ENABLE_INSTANCING \n$vsShadow";
      programShadowInstanced = M3ProgramShadowCSM(vsShadowInstanced, fsShadow);
      programShadowMaskedInstanced = M3ProgramShadowCSM(vsShadowInstanced, fsShadowMasked);

      String vsShadowNormalmap = "#define ENABLE_NORMALMAP \n$vsShadow";
      String fsShadowNormalmap = "#define ENABLE_NORMALMAP \n$fsShadow";
      programShadowNormalmap = M3ProgramShadowCSM(vsShadowNormalmap, fsShadowNormalmap);
      String fsShadowNormalmapMasked = "#define ENABLE_ALPHA_TEST \n$fsShadowNormalmap";
      programShadowNormalmapMasked = M3ProgramShadowCSM(vsShadowNormalmap, fsShadowNormalmapMasked);

      String vsShadowNormalmapInstanced = "#define ENABLE_NORMALMAP \n$vsShadowInstanced";
      programShadowNormalmapInstanced = M3ProgramShadowCSM(vsShadowNormalmapInstanced, fsShadowNormalmap);
      programShadowNormalmapMaskedInstanced = M3ProgramShadowCSM(vsShadowNormalmapInstanced, fsShadowNormalmapMasked);
    }

    _setWaterProgram(options);
    _isLightingInitialized = true;
  }

  void _setWaterProgram(M3ShaderOptions options) {
    if (_isLightingInitialized) {
      programWater.dispose();
      programWaterCSM.dispose();
    }

    // water program without shadow
    String vsWater = SkinningVS_glsl + Water_vert;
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
    programWater = M3ProgramWater(vsWater, fsWater);

    // water program with shadow CSM and PCF(Percentage Closer Filtering)
    final String csmDefine = options.csmOnFS ? "#define ENABLE_SHADOW_CSM_FS \n" : "#define ENABLE_SHADOW_CSM_VS \n";
    vsWater = "$csmDefine \n$ShadowVS_glsl \n$vsWater";
    fsWater = "$csmDefine \n$fsWater \n${_getShadowFS(options)}";
    programWaterCSM = M3ProgramWaterCSM(vsWater, fsWater);
  }

  void checkUpdate(M3ShaderOptions options) {
    if (options.isDirty) {
      setLightingProgram(options);
      options.isDirty = false;
    }
  }

  void dispose() {
    // Programs
    programSimple.dispose();
    programSkybox.dispose();
    programRectangle.dispose();
    programMirror.dispose();
    programWater.dispose();
    programWaterCSM.dispose();
    programSkyboxReflect.dispose();
    programDepthMasked.dispose();
    programSimpleLighting.dispose();

    // lighting related programs
    programTexture.dispose();
    programShadow.dispose();
    programTextureMasked.dispose();
    programShadowMasked.dispose();

    programTextureNormalmap.dispose();
    programShadowNormalmap.dispose();
    programTextureNormalmapMasked.dispose();
    programShadowNormalmapMasked.dispose();
  }
}
