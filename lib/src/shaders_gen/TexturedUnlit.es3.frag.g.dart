// Generated file – do not edit.
// ignore: constant_identifier_names
const String TexturedUnlit_frag = r"""
#version 300 es
precision mediump float;
// TexturedUnlit frag-shader: ES3 //////////

in mediump vec2 TextureCoordOut;
uniform sampler2D SamplerDiffuse; // GL_TEXTURE0
flat in mediump vec4 vInstColor;

#ifdef ENABLE_ALPHA_TEST
uniform lowp float uAlphaCutoff; // alpha cutoff
#endif // ENABLE_ALPHA_TEST

#ifdef ENABLE_FOG
uniform mediump vec3 uEyePos;
uniform mediump vec3 uLightDir;
uniform mediump vec3 uLightColor;
in highp vec3 vWorldPos;
mediump vec4 ApplyFog(mediump vec4 texResult);
#endif // ENABLE_FOG

out vec4 fragColor;

void main(void)
{
    mediump vec4 texResult = texture(SamplerDiffuse, TextureCoordOut);
#ifdef ENABLE_TEXTURE0_BGRA // iOS, macOS: CVPixelBuffer is BGRA, not RGBA
    texResult = texResult.bgra;
#endif // ENABLE_TEXTURE0_BGRA

#ifdef ENABLE_ALPHA_TEST
    if (texResult.a < uAlphaCutoff)
        discard;
#endif // ENABLE_ALPHA_TEST

    texResult *= vInstColor;

#ifdef ENABLE_FOG
    texResult = ApplyFog(texResult);
#endif // ENABLE_FOG

    fragColor = texResult;
}

""";
