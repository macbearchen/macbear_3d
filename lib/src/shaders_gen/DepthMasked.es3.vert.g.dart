// Generated file – do not edit.
// ignore: constant_identifier_names
const String DepthMasked_vert = r"""
#version 300 es
// Simple vert-shader ES3 //////////
// NOTICE: "Skinning.es3.vert" must be added before this file
#ifndef ENABLE_SKINNING
layout(location = 0) in highp vec3 inVertex;		// vertex-data
#endif // ENABLE_SKINNING

layout(location = 3) in mediump vec2 inTexCoord;

uniform mediump vec4 uColor;
out mediump vec4 DestinationColor;
out mediump vec2 TextureCoordOut;

// eye-space for camera-viewer
uniform highp mat4 ModelviewProjection;
#ifdef ENABLE_INSTANCING
layout(location = 7) in highp mat4 inInstanceModel;
uniform highp mat4 ViewProjection;
#endif
		  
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
    TextureCoordOut = inTexCoord;
#ifdef ENABLE_INSTANCING
    gl_Position = ViewProjection * inInstanceModel * objVert;
#else
    gl_Position = ModelviewProjection * objVert;	// pre-compute Projection * Modelview
#endif
}
""";
