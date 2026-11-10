part of 'program.dart';

// add reflection by skybox-cubemap
class M3ProgramEye extends M3Program {
  late UniformLocation uniformEyePosition; // eye position as camera origin

  M3ProgramEye(super.strVert, super.strFrag, {super.reflectionType});

  @override
  void initLocation() {
    super.initLocation();

    uniformEyePosition = gl.getUniformLocation(program, "uEyePos");
  }

  @override
  void applyFrameUniforms(M3Camera cam) {
    super.applyFrameUniforms(cam);

    // eye position: camera world position
    if (M3Program.isLocationValid(uniformEyePosition)) {
      gl.uniform3fv(uniformEyePosition, cam.position.storage);
    }
  }
}
