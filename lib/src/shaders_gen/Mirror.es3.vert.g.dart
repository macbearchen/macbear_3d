// Generated file – do not edit.
// ignore: constant_identifier_names
const String Mirror_vert = r"""
#version 300 es
// Mirror vert-shader ES3 //////////
layout(location = 0) in highp vec3 inVertex;		// vertex-data
//in lowp vec4 inColor;		// for mirror-color

uniform mediump vec4 uColor;
out mediump vec4 DestinationColor;

// eye-space for camera-viewer
//uniform mat4 Projection;
// uniform highp mat4 ModelviewProjection;
// 7, 8, 9 instance model matrix (3x4 affine, rows 0..2)
layout(location = 7) in highp vec4 instModelRow0;
layout(location = 8) in highp vec4 instModelRow1;
layout(location = 9) in highp vec4 instModelRow2;
// 10: instance color
layout(location = 10) in mediump vec4 instColor;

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

    DestinationColor = instColor;

    highp mat4 modelMat = mat4(
        vec4(instModelRow0.x, instModelRow1.x, instModelRow2.x, 0.0),
        vec4(instModelRow0.y, instModelRow1.y, instModelRow2.y, 0.0),
        vec4(instModelRow0.z, instModelRow1.z, instModelRow2.z, 0.0),
        vec4(instModelRow0.w, instModelRow1.w, instModelRow2.w, 1.0)
    );

    gl_Position = ViewProjection * (modelMat * objVert);
}

""";
