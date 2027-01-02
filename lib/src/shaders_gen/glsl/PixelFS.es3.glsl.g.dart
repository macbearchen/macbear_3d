// Generated file – do not edit.
// ignore: constant_identifier_names
const String PixelFS_glsl = r"""
#version 300 es
// Per-pixel lighting shader ES3 //////////
// must append to "TexturedLighting.es3.frag"

#ifdef ENABLE_PBR
uniform mediump vec4 uParamPBR; // x: Metallic, y: Roughness, z: Mipmap-level, w: Occlusion-strength

// Trowbridge-Reitz GGX
mediump float DistributionGGX(mediump vec3 N, mediump vec3 H, mediump float roughness) {
    mediump float a = roughness * roughness;
    mediump float a2 = a * a;
    mediump float NdotH = max(dot(N, H), 0.0);
    mediump float NdotH2 = NdotH * NdotH;

    mediump float num = a2;
    mediump float denom = (NdotH2 * (a2 - 1.0) + 1.0);
    denom = 3.14159265359 * denom * denom;

    return num / denom;
}

// Smith's method (Schlick-GGX)
mediump float GeometrySchlickGGX(mediump float NdotV, mediump float roughness) {
    mediump float r = (roughness + 1.0);
    mediump float k = (r * r) / 8.0;

    mediump float num = NdotV;
    mediump float denom = NdotV * (1.0 - k) + k;

    return num / denom;
}

mediump float GeometrySmith(mediump float NdotV, mediump float NdotL, mediump float roughness) {
    mediump float ggx2 = GeometrySchlickGGX(NdotV, roughness);
    mediump float ggx1 = GeometrySchlickGGX(NdotL, roughness);

    return ggx1 * ggx2;
}

// Schlick's approximation
mediump vec3 fresnelSchlick(mediump float cosTheta, mediump vec3 F0) {
    return F0 + (1.0 - F0) * pow5(clamp(1.0 - cosTheta, 0.0, 1.0));
}

// ---- Shared PBR helpers ----

// F0 reflectance at normal incidence, blended toward albedo by metallic.
mediump vec3 ComputeF0(mediump vec3 baseColor, mediump float metallic) {
    return mix(vec3(0.04), baseColor, metallic);
}

// KHR_materials_sheen: Charlie NDF, Ashikhmin visibility, and directional albedo approximation.
mediump float DistributionCharlie(mediump float sheenRoughness, mediump float NdotH) {
    mediump float r = max(sheenRoughness, 0.07);
    mediump float invR = 1.0 / (r * r);
    mediump float cos2h = NdotH * NdotH;
    mediump float sin2h = max(1.0 - cos2h, 0.0078125);
    return (2.0 + invR) * pow(sin2h, invR * 0.5) / (2.0 * 3.14159265359);
}

mediump float VisibilityAshikhmin(mediump float NdotL, mediump float NdotV) {
    return 1.0 / (4.0 * (NdotL + NdotV - NdotL * NdotV + 0.0001));
}

mediump float SheenDirectionalAlbedo(mediump float NdotX, mediump float sheenRoughness) {
    mediump float c = 1.0 - NdotX;
    mediump float c3 = c * c * c;
    return clamp(mix(0.15 * sheenRoughness, 1.0, c3), 0.0, 1.0);
}

#endif // ENABLE_PBR

#ifdef ENABLE_IBL
uniform samplerCube SamplerEnvironment;

// kS: specular weight for this IBL sample (the Fresnel term computed by the caller).
mediump vec3 ApplyIBL(mediump vec3 ambientDiffuse, mediump vec3 N, mediump vec3 V, mediump vec3 kS, mediump float roughness, mediump float metallic) {
    // IBL: Sample environment map for ambient reflection (N and V are in world space)
    mediump vec3 reflectDir = reflect(-V, N);
    // Swizzle to match skybox-cubemap orientation (rotXNeg90)
    mediump vec3 sampleDir;
    sampleDir.x = -reflectDir.x;
    sampleDir.y = reflectDir.z;
    sampleDir.z = -reflectDir.y;

    // Roughness based Mip-mapping for Specular IBL (ES3 native textureLod)
    mediump float mipLevel = roughness * uParamPBR.z; // Roughness * MaxMipLevel
    mediump vec3 envColor = textureLod(SamplerEnvironment, sampleDir, mipLevel).rgb;
    // envColor = pow(envColor, vec3(2.2));

    // PBR weighting for ambient:
    // kD (diffuse) reduction for energy conservation
    mediump vec3 kD = (vec3(1.0) - kS) * (1.0 - metallic);

    // IBL Specular reflection: attenuated by roughness
    mediump vec3 iblSpecular = envColor * kS;

    return kD * ambientDiffuse + iblSpecular;
}
#endif // ENABLE_IBL

// ShadeLitFactor: single-pass shadow blend — ambient computed once, direct light scaled by litFactor.
mediump vec4 ShadeLitFactor(mediump vec4 diffuse, SurfaceGeometry geo, mediump float litFactor)
{
    mediump vec3 resultColor;
    mediump vec3 N = geo.Normal;
    mediump vec3 L = uLightDir;     // parallel light source
    mediump vec3 V = safe_normalize(uEyePos - geo.Position); // View direction from surface to eye
    mediump vec3 H = safe_normalize(V + L);
    mediump float NdotL = max(dot(N, L), 0.0);

#ifdef ENABLE_PBR
    mediump float NdotV = max(dot(N, V), 0.0);

    // Sample ORM texture: R = Occlusion, G = Roughness, B = Metallic
    mediump vec3 orm = texture(SamplerORM, TextureCoordOut).rgb;
    mediump float occlusion = clamp(1.0 + uParamPBR.w * (orm.r - 1.0), 0.0, 1.0);
    mediump float roughness = clamp(orm.g * uParamPBR.y, 0.04, 1.0);
    mediump float metallic = clamp(orm.b * uParamPBR.x, 0.0, 1.0);

    // PBR calculations should be done in linear space
    // Note: diffuse.rgb is already linear when diffuse/baseColor texture is sampled via GL_SRGB8_ALPHA8.
    mediump vec3 baseColor = diffuse.rgb * uLightColor;
    mediump vec3 F0 = ComputeF0(baseColor, metallic);
#ifdef ENABLE_TRANSMISSION
    mediump float f0Dielectric = pow((uParamTransmission.y - 1.0) / (uParamTransmission.y + 1.0), 2.0);
    F0 = mix(vec3(f0Dielectric), baseColor, metallic);
#endif // ENABLE_TRANSMISSION

    // Reflectance equation
    mediump float NDF = DistributionGGX(N, H, roughness);
    mediump float G = GeometrySmith(NdotV, NdotL, roughness);
    mediump vec3 F = fresnelSchlick(max(dot(H, V), 0.0), F0);
    mediump vec3 kD = (vec3(1.0) - F) * (1.0 - metallic);

    mediump vec3 numerator = NDF * G * F;
    mediump float denominator = 4.0 * NdotV * NdotL + 0.0001;
    mediump vec3 specular = numerator / denominator;

    mediump vec3 ambient = (ColorAmbient * diffuse.rgb) * occlusion;

    #ifdef ENABLE_IBL
    mediump vec3 Fibl = fresnelSchlick(NdotV, F0);
    ambient = ApplyIBL(ambient, N, V, Fibl, roughness, metallic);
    #endif // ENABLE_IBL

    // ambient is unaffected by shadow; only direct light is attenuated by litFactor
#ifdef ENABLE_TRANSMISSION
    mediump float transFactor = clamp(uParamTransmission.x * texture(SamplerTransmission, TextureCoordOut).r, 0.0, 1.0);
    mediump float thickness = max(0.0, uParamTransmission.w * vModelScale * texture(SamplerThickness, TextureCoordOut).g);
    highp vec2 screenUV = (gl_FragCoord.xy - CameraViewport.xy) / CameraViewport.zw;
    highp vec2 refractUV = screenUV;
    if (thickness > 0.0) {
        mediump vec3 R = refract(-V, N, 1.0 / max(uParamTransmission.y, 1.0));
        highp vec4 refractedClip = ViewProjection * vec4(vWorldPos + R * thickness, 1.0);
        refractUV = clamp((refractedClip.xy / refractedClip.w) * 0.5 + 0.5, vec2(0.001), vec2(0.999));
    }
    mediump float transMip = roughness * uParamTransmission.z;
    mediump vec3 transmitted = textureLod(SamplerSceneColor, refractUV, transMip).rgb * diffuse.rgb;
    if (thickness > 0.0 && uParamVolume.w > 0.0) {
        mediump vec3 attenColor = clamp(uParamVolume.rgb, vec3(1e-4), vec3(1.0));
        transmitted *= exp(log(attenColor) * (thickness * uParamVolume.w));
    }
    mediump vec3 directDiffuse = (kD * baseColor) * NdotL * litFactor;
    mediump vec3 directSpecular = specular * NdotL * litFactor;
    #ifdef ENABLE_IBL
    mediump vec3 reflectDir = reflect(-V, N);
    mediump vec3 sampleDir = vec3(-reflectDir.x, reflectDir.z, -reflectDir.y);
    mediump vec3 iblSpecular = textureLod(SamplerEnvironment, sampleDir, roughness * uParamPBR.z).rgb * Fibl;
    mediump vec3 kD_ibl = (vec3(1.0) - Fibl) * (1.0 - metallic);
    mediump vec3 diffuseAll = kD_ibl * (ColorAmbient * diffuse.rgb * occlusion) + directDiffuse;
    resultColor = mix(diffuseAll, transmitted * (1.0 - Fibl), transFactor) + iblSpecular + directSpecular;
    #else
    mediump vec3 diffuseAll = ambient + directDiffuse;
    resultColor = mix(diffuseAll, transmitted * (1.0 - F), transFactor) + directSpecular;
    #endif // ENABLE_IBL
#else
    resultColor = ambient + (kD * baseColor + specular) * NdotL * litFactor;
#endif // ENABLE_TRANSMISSION

    // KHR_materials_sheen: guarded by uniform so non-sheen materials skip texture fetches and BRDF math.
    if (any(greaterThan(uParamSheen.rgb, vec3(0.0)))) {
        mediump vec3 sheenColor = uParamSheen.rgb * texture(SamplerSheenColor, TextureCoordOut).rgb;
        mediump float sheenRoughness = clamp(uParamSheen.w * texture(SamplerSheenRoughness, TextureCoordOut).a, 0.0, 1.0);
        mediump float sheenNdotH = max(dot(N, H), 0.0);
        mediump float sheenD = DistributionCharlie(sheenRoughness, sheenNdotH);
        mediump float sheenV = VisibilityAshikhmin(NdotL, NdotV);
        mediump vec3 sheenDirect = sheenColor * (sheenD * sheenV) * uLightColor * NdotL * litFactor;

        mediump float sheenAlbedoV = SheenDirectionalAlbedo(NdotV, sheenRoughness);
        mediump float sheenAlbedoL = SheenDirectionalAlbedo(NdotL, sheenRoughness);
        mediump float maxSheen = max(sheenColor.r, max(sheenColor.g, sheenColor.b));
        mediump float albedoSheenScaling = 1.0 - maxSheen * max(sheenAlbedoV, sheenAlbedoL);

        mediump vec3 sheenIBL = vec3(0.0);
        #ifdef ENABLE_IBL
        mediump vec3 sheenReflect = reflect(-V, N);
        mediump vec3 sheenSampleDir = vec3(-sheenReflect.x, sheenReflect.z, -sheenReflect.y);
        mediump vec3 sheenEnv = textureLod(SamplerEnvironment, sheenSampleDir, sheenRoughness * uParamPBR.z).rgb;
        sheenIBL = sheenEnv * sheenColor * sheenAlbedoV;
        #endif // ENABLE_IBL

        resultColor = resultColor * albedoSheenScaling + sheenDirect + sheenIBL;
    }
#else // ENABLE_PBR
    mediump float df = NdotL * litFactor;
    mediump float NdotH = max(0.0, dot(N, H));
    mediump float sf = pow(NdotH, ColorSpecular.w) * litFactor;

	#ifdef ENABLE_CARTOON
	// segment: 0___0.1___0.3___0.7___1
	// cartoon:   0    0.3  0.7    1
	df = dot(step(vec3(0.1,0.3,0.7), vec3(df)), vec3(0.3, 0.4, 0.3));
	sf = step(0.5, sf);
	#endif // ENABLE_CARTOON

	// lit = ambient + diffuse + specular * shininess
    resultColor = diffuse.rgb * (ColorAmbient + vec3(df)) + ColorSpecular.rgb * sf;
#endif // ENABLE_PBR

	return vec4(resultColor, diffuse.a);
}

""";
