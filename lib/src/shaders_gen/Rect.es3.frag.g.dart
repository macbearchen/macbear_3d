// Generated file – do not edit.
// ignore: constant_identifier_names
const String Rect_frag = r"""
#version 300 es
precision mediump float;
// Rect frag-shader ES3 //////////

in mediump vec2 TextureCoordOut;

uniform sampler2D SamplerDiffuse;	// GL_TEXTURE0
uniform mediump vec4 uColor;
out vec4 fragColor;

void main(void)
{
    fragColor = texture(SamplerDiffuse, TextureCoordOut) * uColor;
}

""";
