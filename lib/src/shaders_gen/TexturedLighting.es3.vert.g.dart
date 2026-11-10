// Generated file – do not edit.
// ignore: constant_identifier_names
const String TexturedLighting_vert = r"""
#version 300 es
// TexturedLighting vert-shader: ES3 //////////
// 1. 'glsl/Skinning.es3.vert' inserted here
// 2. 'glsl/Shadow.es3.vert' inserted here
// 3. define ENABLE_FOG for fog

#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;
layout(location = 2) in mediump vec3 inNormal;
#endif // ENABLE_SKINNING

layout(location = 3) in mediump vec2 inTexCoord;
layout(location = 6) in mediump vec4 inTangent; // xyz=tangent, w=handedness
uniform mediump vec4 uColor;

out highp vec3 vWorldPos;       // World Space Position
out mediump vec3 vWorldNormal;  // World Space Normal

#ifndef ENABLE_PIXEL_LIGHTING   // per-vertex lighting
uniform mediump vec4 ColorDiffuse;
uniform mediump vec4 ColorSpecular;
out mediump vec4 SpecularOut;
uniform mediump vec3 uLightDir; // parallel light in world space
#endif // ENABLE_PIXEL_LIGHTING

uniform mediump vec3 ColorAmbient;
uniform mediump vec3 uEyePos;   // eye as camera origin in world space

out mediump vec4 DestinationColor;
out mediump vec2 TextureCoordOut;
out mediump vec4 vTangent;  // xyz=tangent, w=handedness

uniform highp mat4 uModel;
uniform highp mat4 ModelviewProjection;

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

    // world space position and normal
    vWorldPos = (uModel * objVert).xyz;
    vWorldNormal = normalize(mat3(uModel) * objNormal);

    mediump vec3 eyeToVert = uEyePos - vWorldPos;
    highp float eyeToVertDist = length(eyeToVert);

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
    SpecularOut = vec4(ColorSpecular.rgb * sf, 0.0);
    
    mediump float df = max(0.0, dot(vWorldNormal, L));
    DestinationColor = vec4(ColorAmbient + ColorDiffuse.rgb * df, ColorDiffuse.a);
#endif // ENABLE_PIXEL_LIGHTING
    
#if defined(ENABLE_SHADOW_MAP) || defined(ENABLE_SHADOW_CSM_VS)
    ComputeShadowPosition(vWorldPos.xyz, vWorldNormal);
#endif // ENABLE_SHADOW_MAP or ENABLE_SHADOW_CSM_VS
    
#ifdef ENABLE_FOG
    fogDist = eyeToVertDist;
#endif // ENABLE_FOG

    TextureCoordOut = inTexCoord;
    vTangent = inTangent;
    gl_Position = ModelviewProjection * objVert;
}

""";
