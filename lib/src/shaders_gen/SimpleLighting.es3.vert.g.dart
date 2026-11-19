// Generated file – do not edit.
// ignore: constant_identifier_names
const String SimpleLighting_vert = r"""
#version 300 es
// Simple-lighting vert-shader ES3 //////////
// NOTICE: "Skinning.es3.vert" must be added before this file
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
layout(location = 2) in mediump vec3 inNormal;
#endif // ENABLE_SKINNING

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
// 10: instance color
layout(location = 10) in mediump vec4 instColor;

uniform mediump vec4 uColor;

// eye-space for camera-viewer
uniform highp mat4 ViewProjection;

// color combined by light and material
uniform mediump vec3 ColorAmbient;	// ambient RGB 
uniform mediump vec4 ColorDiffuse;	// diffuse RGBA
uniform mediump vec4 ColorSpecular;	// specular RGB, w: shininess

// world-space
uniform mediump vec3 uEyePos;   // eye as camera origin in world space
uniform mediump vec3 uLightDir; // parallel light
uniform mediump vec3 uLightColor;  // light color RGB

// shader variable: from vert to frag
out mediump vec4 DestinationColor;

void main(void) {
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

	// world-space: normal, light-position, eye-position
	vec3 N = worldNormal;
	vec3 L = uLightDir;						// parallel light source
	vec3 E = normalize(uEyePos - worldPos);	// vertex to eye
	vec3 H = normalize(L + E);

	float df = max(0.0, dot(N, L));
	float sf = max(0.0, dot(N, H));
	sf = pow(sf, ColorSpecular.w);

	DestinationColor = instColor;
	DestinationColor.rgb *= (ColorAmbient + ColorDiffuse.rgb * df + ColorSpecular.rgb * sf);

	gl_Position = ViewProjection * vec4(worldPos, 1.0);
}

""";
