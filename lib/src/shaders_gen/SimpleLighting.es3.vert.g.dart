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

uniform mediump vec4 uColor;

// eye-space for camera-viewer
uniform highp mat4 uModel;
uniform mat4 ModelviewProjection;

// color combined by light and material
uniform mediump vec3 ColorAmbient;	// ambient RGB 
uniform mediump vec4 ColorDiffuse;	// diffuse RGBA
uniform mediump vec4 ColorSpecular;	// specular RGB, w: shininess

// object-space
uniform vec3 uEyePos;		// eye as camera origin
uniform vec3 uLightDir;		// parallel light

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

    // world space position and normal
    highp vec3 worldPos = (uModel * objVert).xyz;
    mediump vec3 worldNormal = normalize(mat3(uModel) * objNormal);

	// world-space: normal, light-position, eye-position
	vec3 N = worldNormal;
	vec3 L = uLightDir;						// parallel light source
	vec3 E = normalize(uEyePos - worldPos);	// vertex to eye
	vec3 H = normalize(L + E);

	float df = max(0.0, dot(N, L));
	float sf = max(0.0, dot(N, H));
	sf = pow(sf, ColorSpecular.w);

	mediump vec3 AmbientDiffuseSpecular = (ColorAmbient + ColorDiffuse.rgb * df) + ColorSpecular.rgb * sf;

	DestinationColor = vec4(AmbientDiffuseSpecular, uColor.a);
	gl_Position = ModelviewProjection * objVert;	// pre-compute Projection * Modelview
}

""";
