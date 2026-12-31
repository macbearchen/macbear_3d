// Generated file – do not edit.
// ignore: constant_identifier_names
const String TexturedLighting_vert = r"""
#version 300 es
invariant gl_Position;
// TexturedLighting vert-shader: ES3 //////////
// 1. 'glsl/Skinning.es3.vert' inserted here
// 2. 'glsl/Shadow.es3.vert' inserted here
// 3. define ENABLE_FOG for fog

#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;
layout(location = 2) in mediump vec3 inNormal;
#endif // ENABLE_SKINNING
layout(location = 3) in mediump vec2 inTexCoord;
// 4: bone index, 5: bone weight
layout(location = 6) in mediump vec4 inTangent; // xyz=tangent, w=handedness

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
// 10: instance color
layout(location = 10) in mediump vec4 instColor;
// 11: light indices for instanced lighting
// 4 * 8bit = 32bit: R,G = 8 points; B,A = 8 spots
layout(location = 11) in highp uvec4 instPointSpotIndex;

out highp vec3 vWorldPos;       // World Space Position
out mediump vec3 vWorldNormal;  // World Space Normal
#ifdef ENABLE_NORMALMAP
out mediump vec4 vWorldTangent;  // xyz=world tangent, w=handedness
#endif // ENABLE_NORMALMAP

#ifndef ENABLE_PIXEL_LIGHTING   // per-vertex lighting
uniform mediump vec4 ColorSpecular;
uniform mediump vec3 uLightDir; // parallel light in world space
out mediump vec4 vLightingVert; // per-vertex lighting: rgb = specular RGB, a = diffuse factor
#endif // ENABLE_PIXEL_LIGHTING

uniform mediump vec3 ColorAmbient;
uniform mediump vec3 uEyePos;   // eye as camera origin in world space

flat out mediump vec4 vInstColor;
flat out highp uvec2 vInstPointIndex;
flat out highp uvec2 vInstSpotIndex;
#ifdef ENABLE_TRANSMISSION
flat out mediump float vModelScale;
#endif // ENABLE_TRANSMISSION

out mediump vec2 TextureCoordOut;
uniform highp mat3 uTexMatrix; // texture-matrix (uv mapping)

uniform highp mat4 ViewProjection;

#ifdef ENABLE_FOG
out highp float fogDist;   // distance: eye to world-vertex
#endif // ENABLE_FOG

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
    vWorldPos = (modelMat * objVert).xyz;
    vWorldNormal = normalize(mat3(modelMat) * objNormal);
#ifdef ENABLE_NORMALMAP
    // Transform tangent from object space to world space (preserve handedness in w)
    vWorldTangent = vec4(normalize(mat3(modelMat) * inTangent.xyz), inTangent.w);
#endif // ENABLE_NORMALMAP

    mediump vec3 eyeToVert = uEyePos - vWorldPos;
    highp float eyeToVertDist = length(eyeToVert);
    vInstColor = instColor;
    vInstPointIndex = instPointSpotIndex.xy;
    vInstSpotIndex = instPointSpotIndex.zw;
#ifdef ENABLE_TRANSMISSION
    vModelScale = length(modelMat[0].xyz);
    // vModelScale = (vModelScale + length(modelMat[1].xyz) + length(modelMat[2].xyz)) / 3.0;
#endif // ENABLE_TRANSMISSION
    
#ifndef ENABLE_PIXEL_LIGHTING   // per-vertex lighting
    mediump vec3 L = uLightDir;
    mediump vec3 E = eyeToVert / max(eyeToVertDist, 1e-4);

    #ifdef BLINN_PHONG_SPECULAR
    mediump vec3 H = normalize(L + E);
    mediump float sf = max(0.0, dot(vWorldNormal, H));
    #else
    mediump vec3 R = reflect(-L, vWorldNormal);
    mediump float sf = max(0.0, dot(R, E));
    #endif

    sf = pow(sf, ColorSpecular.w);
    mediump float df = max(0.0, dot(vWorldNormal, L));
    vLightingVert = vec4(ColorSpecular.rgb * sf, df);
#endif // ENABLE_PIXEL_LIGHTING
    
#if defined(ENABLE_SHADOW_MAP) || defined(ENABLE_SHADOW_CSM_VS)
    ComputeShadowPosition(vWorldPos.xyz, vWorldNormal);
#endif // ENABLE_SHADOW_MAP or ENABLE_SHADOW_CSM_VS
    
#ifdef ENABLE_FOG
    fogDist = eyeToVertDist;
#endif // ENABLE_FOG

    TextureCoordOut = (uTexMatrix * vec3(inTexCoord, 1.0)).xy;

    gl_Position = ViewProjection * vec4(vWorldPos, 1.0);
}

""";
