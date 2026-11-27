// Generated file – do not edit.
// ignore: constant_identifier_names
const String Water_vert = r"""
#version 300 es
invariant gl_Position;
// Water vert-shader ES3 //////////
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
#endif // ENABLE_SKINNING

layout(location = 3) in mediump vec2 inTexCoord;

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
// 10: instance color
layout(location = 10) in mediump vec4 instColor;

uniform highp mat4 ViewProjection;
// object-space (same as world-space here)
uniform mediump vec3 uEyePos;	// eye as camera origin

uniform mediump vec4 BumpTranslateScale0;	// xy: translate, zw: scale
uniform mediump vec4 BumpTranslateScale1;	// xy: translate, zw: scale

// tangent-space by plane
uniform lowp vec3 AxisTangent;		// as X-axis
uniform lowp vec3 AxisBinormal;		// as Y-axis
uniform lowp vec3 AxisNormal;		// as Z-axis

// shader variable: from vert to frag
out mediump vec2 BumpCoord0;
out mediump vec2 BumpCoord1;
out highp vec3 eyeToObj;		// interpolate from vert to frag: must be highp in iPad3 
out highp float eyeToObjDist;
out highp vec3 vWorldPos;       // World Space Position

#ifdef ENABLE_FOG
out highp float fogDist;   // distance: eye to obj-vertex
#endif // ENABLE_FOG

void main(void)
{
	highp vec4 objVert = vec4(inVertex, 1.0);
#ifdef ENABLE_SKINNING
	if (BoneCount > 0)
	{
		ComputeSkinningVertex(objVert);
	}
#endif // ENABLE_SKINNING

    highp mat4 modelMat = mat4(
        vec4(instModelRow0.x, instModelRow1.x, instModelRow2.x, 0.0),
        vec4(instModelRow0.y, instModelRow1.y, instModelRow2.y, 0.0),
        vec4(instModelRow0.z, instModelRow1.z, instModelRow2.z, 0.0),
        vec4(instModelRow0.w, instModelRow1.w, instModelRow2.w, 1.0)
    );

    // world space position and normal
    vWorldPos = (modelMat * objVert).xyz;

#if defined(ENABLE_SHADOW_MAP) || defined(ENABLE_SHADOW_CSM_VS)
    ComputeShadowPosition(vWorldPos.xyz, AxisNormal);
#endif // ENABLE_SHADOW_MAP or ENABLE_SHADOW_CSM_VS

    gl_Position = ViewProjection * vec4(vWorldPos, 1.0);
	
	// Scale and translate texture coordinates used to sample the normal map - section 2.2 of white paper
	BumpCoord0 = (inTexCoord * BumpTranslateScale0.zw) + BumpTranslateScale0.xy;
	BumpCoord1 = (inTexCoord * BumpTranslateScale1.zw) + BumpTranslateScale1.xy;
	
	// The water to eye vector is used to calculate the Fresnel term
	// and to fade out perturbations based on distance from the viewer
	eyeToObj = uEyePos - vWorldPos.xyz;
	eyeToObjDist = length(eyeToObj);
	
	// tangent-space
	eyeToObj = vec3(dot(AxisTangent, eyeToObj), dot(AxisBinormal, eyeToObj), dot(AxisNormal, eyeToObj));

#ifdef ENABLE_FOG
    fogDist = eyeToObjDist;
#endif // ENABLE_FOG
}

""";
