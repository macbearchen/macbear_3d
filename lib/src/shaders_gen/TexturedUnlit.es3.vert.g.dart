// Generated file – do not edit.
// ignore: constant_identifier_names
const String TexturedUnlit_vert = r"""
#version 300 es
invariant gl_Position;
// TexturedUnlit vert-shader: ES3 //////////
// 1. 'glsl/SkinningVS.es3.glsl' inserted here
// 2. define ENABLE_FOG for fog

#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;
#endif // ENABLE_SKINNING
layout(location = 3) in mediump vec2 inTexCoord;

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
// 10: instance color
layout(location = 10) in mediump vec4 instColor;

flat out mediump vec4 vInstColor;
out mediump vec2 TextureCoordOut;

uniform highp mat3 uTexMatrix; // texture-matrix (uv mapping)
uniform highp mat4 ViewProjection;

#ifdef ENABLE_FOG
uniform mediump vec3 uEyePos; // eye as camera origin in world space
out highp vec3 vWorldPos;     // world space position (for plane fog / sun glow)
out highp float fogDist;      // distance: eye to world-vertex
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

    highp vec3 worldPos = (modelMat * objVert).xyz;
    vInstColor = instColor;

#ifdef ENABLE_FOG
    vWorldPos = worldPos;
    fogDist = length(uEyePos - worldPos);
#endif // ENABLE_FOG

    TextureCoordOut = (uTexMatrix * vec3(inTexCoord, 1.0)).xy;

    gl_Position = ViewProjection * vec4(worldPos, 1.0);
}

""";
