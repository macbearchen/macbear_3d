// Generated file – do not edit.
// ignore: constant_identifier_names
const String SkinningVS_glsl = r"""
#version 300 es
// Skinning vert-shader ES3 //////////
// must insert before vertex shader

#define ENABLE_SKINNING

#ifndef MAX_BONES
#define MAX_BONES 32            // 陣列大小
#endif

#ifndef MAX_BONES_LIMIT
#define MAX_BONES_LIMIT 64      // 預算上限(由 Dart 端依裝置注入)
#endif

#if MAX_BONES > MAX_BONES_LIMIT
#error MAX_BONES exceeds uniform budget
#endif

layout(location = 0) in highp vec3 inVertex;
layout(location = 4) in mediump uvec4 inBoneIndex;
layout(location = 5) in mediump vec4 inBoneWeight;

// skinning mesh part: bone
uniform mediump int BoneCount;
uniform highp mat4 BoneMatrixArray[MAX_BONES];

#ifdef ENABLE_NORMAL
layout(location = 2) in mediump vec3 inNormal;
void ComputeSkinningVertex(out highp vec4 objVert, out mediump vec3 objNormal)
#else
void ComputeSkinningVertex(out highp vec4 objVert)
#endif // ENABLE_NORMAL
{
    highp vec4 srcVert = vec4(inVertex, 1.0);
    
    // Cast uvec4 to ivec4 for lookup. BoneCount is the total bone
    // count; clamp indices into range so a stray index can't read
    // a stale matrix. All 4 influences always blend (unused ones
    // carry zero weight) -- gating on BoneCount dropped influences
    // 3-4 for skeletons with fewer than 4 bones.
    ivec4 boneIndex = clamp(ivec4(inBoneIndex), 0, BoneCount - 1);

    objVert = BoneMatrixArray[boneIndex.x] * srcVert * inBoneWeight.x;
#ifdef ENABLE_NORMAL
    objNormal = mat3(BoneMatrixArray[boneIndex.x]) * inNormal * inBoneWeight.x;
#endif // ENABLE_NORMAL

    objVert += BoneMatrixArray[boneIndex.y] * srcVert * inBoneWeight.y;
    objVert += BoneMatrixArray[boneIndex.z] * srcVert * inBoneWeight.z;
    objVert += BoneMatrixArray[boneIndex.w] * srcVert * inBoneWeight.w;
#ifdef ENABLE_NORMAL
    objNormal += mat3(BoneMatrixArray[boneIndex.y]) * inNormal * inBoneWeight.y;
    objNormal += mat3(BoneMatrixArray[boneIndex.z]) * inNormal * inBoneWeight.z;
    objNormal += mat3(BoneMatrixArray[boneIndex.w]) * inNormal * inBoneWeight.w;
#endif // ENABLE_NORMAL
#ifdef ENABLE_NORMAL
    objNormal = normalize(objNormal);
#endif // ENABLE_NORMAL
}

""";
