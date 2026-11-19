part of 'program.dart';

/// lighting program: lighting + fog
class M3ProgramLighting extends M3ProgramEye with M3LightingShader, M3MaterialShader, M3FogShader {
  M3ProgramLighting(super.strVert, super.strFrag, {super.reflectionType});

  @override
  void initLocation() {
    super.initLocation();

    initLightingLocation(program);
    initMaterialLocation(program);
    initFogLocation(program);
  }

  @override
  void applyFrameUniforms(M3Camera cam) {
    super.applyFrameUniforms(cam);

    setLightUniforms();
    setFogPlane();
  }

  void setLightTBN(Vector3 tangent, Vector3 binormal, Vector3 normal) {
    if (_dirLight != null) {
      Vector3 lightDir = _dirLight!.getDirection();
      Vector3 tbnDir = Vector3(lightDir.dot(tangent), lightDir.dot(binormal), lightDir.dot(normal));
      gl.uniform3fv(uniformLightDirection, tbnDir.storage);
    }
  }

  @override
  void setMaterial(M3Material mtr, Vector4 color) {
    super.setMaterial(mtr, color);

    setMaterialShader(mtr, color);

    // Vector4 outDiffuse = M3Light.blendRGBA(mtr.diffuse, color);
    Vector4 outDiffuse = mtr.diffuse;

    // ambient: RGB
    if (M3Program.isLocationValid(uniformAmbient)) {
      Vector3 outAmbient = M3Light.blendRGB(_ambient, outDiffuse.rgb);
      gl.uniform3fv(uniformAmbient, outAmbient.storage);
    }

    // diffuse: RGBA
    if (M3Program.isLocationValid(uniformDiffuse)) {
      gl.uniform4fv(uniformDiffuse, outDiffuse.storage);
    }

    // specular: RGB
    if (M3Program.isLocationValid(uniformSpecular)) {
      Vector3 outSpecular = M3Light.blendRGB(mtr.specular, color.rgb);
      outSpecular = M3Light.blendRGB(_dirLight!.color, outSpecular);

      // Pass as vec4: RGB, w = Shininess
      gl.uniform4f(uniformSpecular, outSpecular.x, outSpecular.y, outSpecular.z, mtr.shininess);
    }
  }
}
