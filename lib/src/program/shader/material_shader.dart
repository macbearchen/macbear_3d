part of '../program.dart';

/// material shader in program (material lighting uniforms)
mixin M3MaterialShader {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  late UniformLocation uniformAmbient; // "ColorAmbient" = inColor * LightAmbient * MaterialDiffuse
  late UniformLocation uniformDiffuse; // "ColorDiffuse" = inColor * LightDiffuse * MaterialDiffuse
  late UniformLocation uniformSpecular; // "ColorSpecular" = inColor * LightDiffuse * MaterialSpecular (w: Shininess)

  late UniformLocation uniformSamplerNormal; // texture "SamplerNormal"
  late UniformLocation uniformSamplerORM; // texture "SamplerORM"
  late UniformLocation uniformSamplerEmissive; // texture "SamplerEmissive"
  late UniformLocation uniformColorEmissive; // "ColorEmissive" for emissive factor
  late UniformLocation uniformNormalScale; // "uNormalScale" for normal-scale factor

  void initMaterialLocation(Program prog) {
    uniformAmbient = gl.getUniformLocation(prog, "ColorAmbient");
    uniformDiffuse = gl.getUniformLocation(prog, "ColorDiffuse");
    uniformSpecular = gl.getUniformLocation(prog, "ColorSpecular");

    uniformSamplerNormal = gl.getUniformLocation(prog, "SamplerNormal");
    uniformSamplerORM = gl.getUniformLocation(prog, "SamplerORM");
    uniformSamplerEmissive = gl.getUniformLocation(prog, "SamplerEmissive");
    uniformColorEmissive = gl.getUniformLocation(prog, "ColorEmissive");
    uniformNormalScale = gl.getUniformLocation(prog, "uNormalScale");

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

    // restore texure-unit0
    gl.activeTexture(WebGL.TEXTURE0);
  }

  void setMaterialShader(M3Material mtr, Vector4 color) {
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
      (mtr.emissiveTexture ?? M3Resources.texBlack).bind();
    }
    if (M3Program.isLocationValid(uniformColorEmissive)) {
      gl.uniform3fv(uniformColorEmissive, (mtr.emissive * mtr.emissiveStrength).storage);
    }

    // restore texure-unit0
    gl.activeTexture(WebGL.TEXTURE0);

    // normal-scale
    if (M3Program.isLocationValid(uniformNormalScale)) {
      gl.uniform1f(uniformNormalScale, mtr.normalScale);
    }
  }
}
