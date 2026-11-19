// Generated file – do not edit.
// ignore: constant_identifier_names
const String DepthMasked_frag = r"""
#version 300 es
precision mediump float;
// Simple frag-shader ES3 //////////

#ifdef ENABLE_ALPHA_TEST

in mediump vec2 TextureCoordOut;

uniform sampler2D SamplerDiffuse;   // GL_TEXTURE0

uniform lowp float uAlphaCutoff;	// alpha cutoff

#endif // ENABLE_ALPHA_TEST

void main(void)
{
#ifdef ENABLE_ALPHA_TEST
    mediump vec4 texResult = texture(SamplerDiffuse, TextureCoordOut);	// tex-lookup
	if (texResult.a < uAlphaCutoff)
		discard;
#endif // ENABLE_ALPHA_TEST
}


""";
