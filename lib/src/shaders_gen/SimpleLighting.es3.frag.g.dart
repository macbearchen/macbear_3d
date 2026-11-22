// Generated file – do not edit.
// ignore: constant_identifier_names
const String SimpleLighting_frag = r"""
#version 300 es
precision mediump float;
// SimpleLighting frag-shader ES3 //////////

in mediump vec4 vGouraudColor;	// per-vertex lit color (Gouraud: smooth interpolation)
out vec4 fragColor;

void main(void)
{
    fragColor = vGouraudColor;
}

""";
