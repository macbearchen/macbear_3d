part of '../program.dart';

/// material shader in program (material lighting uniforms)
mixin M3MaterialShader {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  late UniformLocation uniformAmbient; // "ColorAmbient" = LightAmbient
  late UniformLocation uniformSpecular; // "ColorSpecular" = inColor * MaterialSpecular (w: Shininess)

  late UniformLocation uniformSamplerNormal; // texture "SamplerNormal"
  late UniformLocation uniformSamplerORM; // texture "SamplerORM"
  late UniformLocation uniformSamplerEmissive; // texture "SamplerEmissive"
  late UniformLocation uniformColorEmissive; // "ColorEmissive" for emissive factor
  late UniformLocation uniformNormalScale; // "uNormalScale" for normal-scale factor
  late UniformLocation uniformSamplerSceneColor; // texture "SamplerSceneColor" (slot 7)
  late UniformLocation uniformSamplerTransmission; // texture "SamplerTransmission" (slot 8)
  late UniformLocation uniformSamplerThickness; // texture "SamplerThickness" (slot 9)
  late UniformLocation uniformParamTransmission; // "uParamTransmission" (transmission, ior, maxMip, thicknessFactor)
  late UniformLocation uniformParamVolume; // "uParamVolume" (attenuationColor.rgb, invAttenuationDistance)
  late UniformLocation uniformSamplerSheenColor; // texture "SamplerSheenColor" (slot 10)
  late UniformLocation uniformSamplerSheenRoughness; // texture "SamplerSheenRoughness" (slot 11)
  late UniformLocation uniformParamSheen; // "uParamSheen" (sheenColor.rgb, sheenRoughness)

  void initMaterialLocation(Program prog) {
    uniformAmbient = gl.getUniformLocation(prog, "ColorAmbient");
    uniformSpecular = gl.getUniformLocation(prog, "ColorSpecular");

    uniformSamplerNormal = gl.getUniformLocation(prog, "SamplerNormal");
    uniformSamplerORM = gl.getUniformLocation(prog, "SamplerORM");
    uniformSamplerEmissive = gl.getUniformLocation(prog, "SamplerEmissive");
    uniformColorEmissive = gl.getUniformLocation(prog, "ColorEmissive");
    uniformNormalScale = gl.getUniformLocation(prog, "uNormalScale");
    uniformSamplerSceneColor = gl.getUniformLocation(prog, "SamplerSceneColor");
    uniformSamplerTransmission = gl.getUniformLocation(prog, "SamplerTransmission");
    uniformSamplerThickness = gl.getUniformLocation(prog, "SamplerThickness");
    uniformParamTransmission = gl.getUniformLocation(prog, "uParamTransmission");
    uniformParamVolume = gl.getUniformLocation(prog, "uParamVolume");
    uniformSamplerSheenColor = gl.getUniformLocation(prog, "SamplerSheenColor");
    uniformSamplerSheenRoughness = gl.getUniformLocation(prog, "SamplerSheenRoughness");
    uniformParamSheen = gl.getUniformLocation(prog, "uParamSheen");

    if (M3Program.isLocationValid(uniformColorEmissive)) {
      gl.uniform3f(uniformColorEmissive, 0.0, 0.0, 0.0);
    }

    if (M3Program.isLocationValid(uniformSamplerNormal)) {
      gl.activeTexture(WebGL.TEXTURE1);
      gl.uniform1i(uniformSamplerNormal, 1); // GL_TEXTURE1 for normal map
    }

    if (M3Program.isLocationValid(uniformSamplerORM)) {
      gl.activeTexture(WebGL.TEXTURE5);
      gl.uniform1i(uniformSamplerORM, 5); // GL_TEXTURE5 for ORM map
    }

    if (M3Program.isLocationValid(uniformSamplerEmissive)) {
      gl.activeTexture(WebGL.TEXTURE6);
      gl.uniform1i(uniformSamplerEmissive, 6); // GL_TEXTURE6 for emissive map
    }

    if (M3Program.isLocationValid(uniformSamplerSceneColor)) {
      gl.activeTexture(WebGL.TEXTURE7);
      gl.uniform1i(uniformSamplerSceneColor, 7); // GL_TEXTURE7 for sceneColor snapshot
    }

    if (M3Program.isLocationValid(uniformSamplerTransmission)) {
      gl.activeTexture(WebGL.TEXTURE8);
      gl.uniform1i(uniformSamplerTransmission, 8); // GL_TEXTURE8 for transmission mask
    }

    if (M3Program.isLocationValid(uniformSamplerThickness)) {
      gl.activeTexture(WebGL.TEXTURE9);
      gl.uniform1i(uniformSamplerThickness, 9); // GL_TEXTURE9 for volume thickness (G channel)
    }

    if (M3Program.isLocationValid(uniformSamplerSheenColor)) {
      gl.activeTexture(WebGL.TEXTURE10);
      gl.uniform1i(uniformSamplerSheenColor, 10); // GL_TEXTURE10 for sheen color (RGB)
    }

    if (M3Program.isLocationValid(uniformSamplerSheenRoughness)) {
      gl.activeTexture(WebGL.TEXTURE11);
      gl.uniform1i(uniformSamplerSheenRoughness, 11); // GL_TEXTURE11 for sheen roughness (A channel)
    }

    if (M3Program.isLocationValid(uniformParamSheen)) {
      gl.uniform4f(uniformParamSheen, 0.0, 0.0, 0.0, 0.0);
    }

    // restore texure-unit0
    gl.activeTexture(WebGL.TEXTURE0);
  }

  void setMaterialShader(M3Material mtr) {
    // normal-texture: GL_TEXTURE1
    if (M3Program.isLocationValid(uniformSamplerNormal)) {
      gl.activeTexture(WebGL.TEXTURE1);
      (mtr.normalTexture ?? M3Resources.texDefaultNormal).bind();
    }

    // ORM-texture: GL_TEXTURE5
    if (M3Program.isLocationValid(uniformSamplerORM)) {
      gl.activeTexture(WebGL.TEXTURE5);
      (mtr.ormTexture ?? M3Resources.texDefaultORM).bind();
    }

    // Emissive-texture: GL_TEXTURE6
    if (M3Program.isLocationValid(uniformSamplerEmissive)) {
      gl.activeTexture(WebGL.TEXTURE6);
      (mtr.emissiveTexture ?? M3Resources.texWhite).bind();
    }
    if (M3Program.isLocationValid(uniformColorEmissive)) {
      gl.uniform3fv(uniformColorEmissive, (mtr.emissive * mtr.emissiveStrength).storage);
    }

    // Transmission & Volume: GL_TEXTURE7 (sceneColor) + GL_TEXTURE8 (transmissionTexture) + GL_TEXTURE9 (thicknessTexture)
    if (M3Program.isLocationValid(uniformSamplerSceneColor)) {
      final sceneColorRt = M3AppEngine.instance.renderEngine.renderTargets.get('sceneColor');
      gl.activeTexture(WebGL.TEXTURE7);
      sceneColorRt.texture.bind();
      if (M3Program.isLocationValid(uniformParamTransmission)) {
        gl.uniform4f(
          uniformParamTransmission,
          mtr.transmission,
          mtr.ior,
          sceneColorRt.texture.maxMipLevel.toDouble(),
          mtr.thicknessFactor,
        );
      }
      if (M3Program.isLocationValid(uniformParamVolume)) {
        final invAttenDist = (mtr.attenuationDistance.isFinite && mtr.attenuationDistance > 0.0)
            ? (1.0 / mtr.attenuationDistance)
            : 0.0;
        gl.uniform4f(
          uniformParamVolume,
          mtr.attenuationColor.r,
          mtr.attenuationColor.g,
          mtr.attenuationColor.b,
          invAttenDist,
        );
      }
    }
    if (M3Program.isLocationValid(uniformSamplerTransmission)) {
      gl.activeTexture(WebGL.TEXTURE8);
      (mtr.transmissionTexture ?? M3Resources.texWhite).bind();
    }
    if (M3Program.isLocationValid(uniformSamplerThickness)) {
      gl.activeTexture(WebGL.TEXTURE9);
      (mtr.thicknessTexture ?? M3Resources.texWhite).bind();
    }

    // Sheen: uParamSheen + GL_TEXTURE10/11 (only bind textures when sheen is active)
    if (M3Program.isLocationValid(uniformParamSheen)) {
      gl.uniform4f(uniformParamSheen, mtr.sheenColor.r, mtr.sheenColor.g, mtr.sheenColor.b, mtr.sheenRoughness);
    }
    if (mtr.hasSheen) {
      if (M3Program.isLocationValid(uniformSamplerSheenColor)) {
        gl.activeTexture(WebGL.TEXTURE10);
        (mtr.sheenColorTexture ?? M3Resources.texWhite).bind();
      }
      if (M3Program.isLocationValid(uniformSamplerSheenRoughness)) {
        gl.activeTexture(WebGL.TEXTURE11);
        (mtr.sheenRoughnessTexture ?? M3Resources.texWhite).bind();
      }
    }

    // Sheen: uParamSheen + GL_TEXTURE10/11 (only bind textures when sheen is active)
    if (M3Program.isLocationValid(uniformParamSheen)) {
      gl.uniform4f(uniformParamSheen, mtr.sheenColor.r, mtr.sheenColor.g, mtr.sheenColor.b, mtr.sheenRoughness);
    }
    if (mtr.hasSheen) {
      if (M3Program.isLocationValid(uniformSamplerSheenColor)) {
        gl.activeTexture(WebGL.TEXTURE10);
        (mtr.sheenColorTexture ?? M3Resources.texWhite).bind();
      }
      if (M3Program.isLocationValid(uniformSamplerSheenRoughness)) {
        gl.activeTexture(WebGL.TEXTURE11);
        (mtr.sheenRoughnessTexture ?? M3Resources.texWhite).bind();
      }
    }

    // restore texure-unit0
    gl.activeTexture(WebGL.TEXTURE0);

    // normal-scale
    if (M3Program.isLocationValid(uniformNormalScale)) {
      gl.uniform1f(uniformNormalScale, mtr.normalScale);
    }
  }
}
