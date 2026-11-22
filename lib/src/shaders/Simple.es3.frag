#version 300 es
precision mediump float;
// Simple frag-shader ES3 //////////

flat in mediump vec4 vInstColor;
out vec4 fragColor;

void main(void)
{
    fragColor = vInstColor;
}
