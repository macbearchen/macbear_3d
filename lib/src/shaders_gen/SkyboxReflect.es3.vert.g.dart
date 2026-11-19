// Generated file – do not edit.
// ignore: constant_identifier_names
const String SkyboxReflect_vert = r"""
#version 300 es
invariant gl_Position;

// Skybox Reflect vert-shader ES3 //////////
// NOTICE 1: ENABLE_NORMAL must be defined first
// NOTICE 2: "Skinning.es3.vert" must be added for skinning
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
layout(location = 2) in mediump vec3 inNormal;
#endif // ENABLE_SKINNING

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;

// object space
uniform mediump vec3 uEyePos;	// eye as camera origin
uniform mediump vec4 uColor;

out mediump vec4 DestinationColor;
out mediump vec3 TexCoordDirOut;

// space transformation
uniform highp mat4 ViewProjection;

void main(void)
{
	highp vec4 objVert = vec4(inVertex, 1.0);
	mediump vec3 objNormal = inNormal;

#ifdef ENABLE_SKINNING
	if (BoneCount > 0)
	{
		ComputeSkinningVertex(objVert, objNormal);
	}
#endif // ENABLE_SKINNING

    highp mat4 modelMat = mat4(
        vec4(instModelRow0.x, instModelRow1.x, instModelRow2.x, 0.0),
        vec4(instModelRow0.y, instModelRow1.y, instModelRow2.y, 0.0),
        vec4(instModelRow0.z, instModelRow1.z, instModelRow2.z, 0.0),
        vec4(instModelRow0.w, instModelRow1.w, instModelRow2.w, 1.0)
    );

    // world space position and normal
    highp vec3 worldPos = (modelMat * objVert).xyz;
    mediump vec3 worldNormal = normalize(mat3(modelMat) * objNormal);

    // world space compute reflected vector (view ray -> normal -> reflected ray)
	mediump vec3 eyeDir = normalize(worldPos - uEyePos);
	mediump vec3 reflectDir = reflect(eyeDir, worldNormal);

	// Swizzle to match skybox-cubemap orientation (rotXNeg90)
	TexCoordDirOut.x = -reflectDir.x;
	TexCoordDirOut.y = reflectDir.z;
	TexCoordDirOut.z = -reflectDir.y;

	DestinationColor = uColor;

    gl_Position = ViewProjection * vec4(worldPos, 1.0);
}

""";
