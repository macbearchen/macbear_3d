// Generated file – do not edit.
// ignore: constant_identifier_names
const String DepthMasked_vert = r"""
#version 300 es
// DepthMasked vert-shader ES3 //////////
// NOTICE: "Skinning.es3.vert" must be added before this file
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
#endif // ENABLE_SKINNING

#ifdef ENABLE_ALPHA_TEST
layout(location = 3) in mediump vec2 inTexCoord;
uniform highp mat3 uTexMatrix;
out mediump vec2 TextureCoordOut;
#endif // ENABLE_ALPHA_TEST

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
uniform highp mat4 ViewProjection;
		  
void main(void)
{
	highp vec4 objVert = vec4(inVertex, 1.0);

#ifdef ENABLE_SKINNING
	if (BoneCount > 0)
	{
		ComputeSkinningVertex(objVert);
	}
#endif // ENABLE_SKINNING

#ifdef ENABLE_ALPHA_TEST
    TextureCoordOut = (uTexMatrix * vec3(inTexCoord, 1.0)).xy;
#endif // ENABLE_ALPHA_TEST

    highp mat4 modelMat = mat4(
        vec4(instModelRow0.x, instModelRow1.x, instModelRow2.x, 0.0),
        vec4(instModelRow0.y, instModelRow1.y, instModelRow2.y, 0.0),
        vec4(instModelRow0.z, instModelRow1.z, instModelRow2.z, 0.0),
        vec4(instModelRow0.w, instModelRow1.w, instModelRow2.w, 1.0)
    );
    
    gl_Position = ViewProjection * (modelMat * objVert);
}

""";
