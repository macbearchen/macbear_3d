// Generated file – do not edit.
// ignore: constant_identifier_names
const String Simple_vert = r"""
#version 300 es
invariant gl_Position;

// Simple vert-shader ES3 //////////
// NOTICE: "Skinning.es3.vert" must be added before this file
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
#endif // ENABLE_SKINNING

uniform mediump vec4 uColor;
out mediump vec4 DestinationColor;

// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 inModelRow0;
layout(location = 8) in highp vec4 inModelRow1;
layout(location = 9) in highp vec4 inModelRow2;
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

    DestinationColor = uColor; // use uniform color

    highp mat4 modelMat = mat4(
        vec4(inModelRow0.x, inModelRow1.x, inModelRow2.x, 0.0),
        vec4(inModelRow0.y, inModelRow1.y, inModelRow2.y, 0.0),
        vec4(inModelRow0.z, inModelRow1.z, inModelRow2.z, 0.0),
        vec4(inModelRow0.w, inModelRow1.w, inModelRow2.w, 1.0)
    );
    // gl_Position = ViewProjection * (modelMat * objVert);
    highp vec3 vWorldPos = (modelMat * objVert).xyz;
    gl_Position = ViewProjection * vec4(vWorldPos, 1.0);

}

""";
