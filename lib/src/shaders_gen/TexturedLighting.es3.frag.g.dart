// Generated file – do not edit.
// ignore: constant_identifier_names
const String TexturedLighting_frag = r"""
#version 300 es
precision mediump float;
#define ENABLE_INSTANCED_LIGHTS
// TexturedLighting frag-shader: ES3 //////////

uniform mediump vec3 ColorAmbient;	// ambient RGB
// material color: specular
uniform mediump vec4 ColorSpecular;	// specular RGB, w: shininess
uniform mediump vec3 ColorEmissive;	// emissive factor RGB

uniform mediump vec3 uLightDir; // parallel light
uniform mediump vec3 uLightColor;  // light color RGB

in mediump vec2 TextureCoordOut;
uniform sampler2D SamplerDiffuse;	// GL_TEXTURE0
uniform sampler2D SamplerEmissive;	// GL_TEXTURE6

#ifdef ENABLE_NORMALMAP
uniform sampler2D SamplerNormal;	// GL_TEXTURE1
uniform mediump float uNormalScale;	// normal scale factor
in mediump vec4 vWorldTangent;      // xyz=world tangent, w=handedness (from VS)
#endif // ENABLE_NORMALMAP

#ifdef ENABLE_PBR
uniform sampler2D SamplerORM;		// GL_TEXTURE5: AmbientOcclusion(R), Roughness(G), Metallic(B)
uniform sampler2D SamplerSheenColor;     // GL_TEXTURE10: sheen color (RGB)
uniform sampler2D SamplerSheenRoughness; // GL_TEXTURE11: sheen roughness (A)
uniform mediump vec4 uParamSheen;        // xyz: sheenColorFactor, w: sheenRoughnessFactor
#endif // ENABLE_PBR

#ifdef ENABLE_TRANSMISSION
uniform highp mat4 ViewProjection;
uniform sampler2D SamplerSceneColor;   // GL_TEXTURE7: post-opaque scene color snapshot
uniform sampler2D SamplerTransmission; // GL_TEXTURE8: transmission mask (R channel)
uniform sampler2D SamplerThickness;    // GL_TEXTURE9: volume thickness (G channel)
uniform mediump vec4 uParamTransmission; // x: transmissionFactor, y: ior, z: maxMipLevel, w: thicknessFactor
uniform mediump vec4 uParamVolume;       // xyz: attenuationColor, w: invAttenuationDistance (0 = infinite)
uniform mediump vec4 CameraViewport;     // xyzw for (x, y, width, height)
flat in mediump float vModelScale;
#endif // ENABLE_TRANSMISSION

uniform mediump vec3 uEyePos;   // eye as camera origin in world space

in highp vec3 vWorldPos;     	// World Space Position
in mediump vec3 vWorldNormal;   // World Space Normal

flat in mediump vec4 vInstColor;

#ifdef ENABLE_PIXEL_LIGHTING

// per pixel lighting: "glsl/Pixel.es3.frag" must append on this shader
mediump vec4 ShadeLitFactor(mediump vec4 diffuse, SurfaceGeometry geo, mediump float litFactor);

#else
// per-vertex lighting
in mediump vec4 vLightingVert; // per-vertex lighting: rgb = specular RGB, a = diffuse factor

// no pre-multiply alpha
// lit result by per-vertex
mediump vec4 ShadeLitFactor(mediump vec4 diffuse, SurfaceGeometry geo, mediump float litFactor)
{
	mediump vec3 ambient = diffuse.rgb * ColorAmbient;
	mediump vec3 diffuseVert = diffuse.rgb * (vLightingVert.a * uLightColor);
	mediump vec3 specular = vLightingVert.rgb;
	mediump vec3 resultLit = ambient + (diffuseVert + specular) * litFactor;
	return vec4(resultLit, diffuse.a);
}
#endif // ENABLE_PIXEL_LIGHTING

#if defined(ENABLE_SHADOW_MAP) || defined(ENABLE_SHADOW_CSM_VS) || defined(ENABLE_SHADOW_CSM_FS)
mediump vec4 ShadeLitShadowMix(mediump vec4 color, SurfaceGeometry geo);
#endif // ENABLE_SHADOW_MAP or ENABLE_SHADOW_CSM_VS or ENABLE_SHADOW_CSM_FS

#ifdef ENABLE_POINT_LIGHTS  // multi-point-lights
mediump vec3 CalculatePointLighting(SurfaceGeometry geo);
#endif // ENABLE_POINT_LIGHTS

#ifdef ENABLE_SPOT_LIGHTS   // spot lights
mediump vec3 CalculateSpotLighting(SurfaceGeometry geo);
#endif // ENABLE_SPOT_LIGHTS

#ifdef ENABLE_FOG
mediump vec4 ApplyFog(mediump vec4 texResult);
#endif // ENABLE_FOG

#ifdef ENABLE_ALPHA_TEST
uniform lowp float uAlphaCutoff;	// alpha cutoff
#endif // ENABLE_ALPHA_TEST

out vec4 fragColor;

void main(void)
{
	mediump vec4 texResult = texture(SamplerDiffuse, TextureCoordOut);	// tex-lookup
#ifdef ENABLE_TEXTURE0_BGRA	// iOS, macOS: CVPixelBuffer is BGRA, not RGBA
	texResult = texResult.bgra;
#endif // ENABLE_TEXTURE0_BGRA

#ifdef ENABLE_ALPHA_TEST
	if (texResult.a < uAlphaCutoff)
		discard;
#endif // ENABLE_ALPHA_TEST

	mediump vec3 N = safe_normalize(vWorldNormal);
	N = gl_FrontFacing ? N : -N;

#ifdef ENABLE_NORMALMAP
	// TBN from vertex tangent (xyz=world tangent, w=handedness)
	mediump vec3 T = safe_normalize(vWorldTangent.xyz);
	mediump float handedness = gl_FrontFacing ? vWorldTangent.w : -vWorldTangent.w;
	mediump vec3 B = safe_normalize(cross(N, T) * handedness);

	T = gl_FrontFacing ? T : -T;
	B = gl_FrontFacing ? B : -B;

	mediump mat3 tbn = mat3(T, B, N);

	mediump vec3 mapN = texture(SamplerNormal, TextureCoordOut).xyz * 2.0 - 1.0;
	mapN.xy *= uNormalScale;
	N = safe_normalize(tbn * mapN);
#endif // ENABLE_NORMALMAP

	SurfaceGeometry geo = SurfaceGeometry(vWorldPos, N);
    mediump vec4 diffuse = texResult * vInstColor;

	////////// shadow map //////////
#if defined(ENABLE_SHADOW_MAP) || defined(ENABLE_SHADOW_CSM_VS) || defined(ENABLE_SHADOW_CSM_FS)
	texResult = ShadeLitShadowMix(diffuse, geo);
#else // no shadow
    texResult = ShadeLitFactor(diffuse, geo, 1.0);
#endif // ENABLE_SHADOW_MAP or ENABLE_SHADOW_CSM_VS or ENABLE_SHADOW_CSM_FS

#ifdef ENABLE_POINT_LIGHTS
    texResult.rgb += CalculatePointLighting(geo) * diffuse.rgb;
#endif

#ifdef ENABLE_SPOT_LIGHTS
    texResult.rgb += CalculateSpotLighting(geo) * diffuse.rgb;
#endif

	mediump vec3 emissive = ColorEmissive * texture(SamplerEmissive, TextureCoordOut).rgb;
	texResult.rgb += emissive;

#ifdef ENABLE_FOG
	texResult = ApplyFog(texResult);
#endif // ENABLE_FOG

	fragColor = texResult;
}

""";
