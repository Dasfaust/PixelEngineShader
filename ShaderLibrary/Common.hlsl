#ifndef TOON_COMMON_INCLUDED
#define TOON_COMMON_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/ParallaxMapping.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Input.hlsl"

TEXTURECUBE(_SpecularCubemap);
SAMPLER(sampler_SpecularCubemap);
TEXTURE2D(_DiffuseMap);
SAMPLER(sampler_DiffuseMap);
TEXTURE2D(_NormalMap);
SAMPLER(sampler_NormalMap);
TEXTURE2D(_EmissionMap);
SAMPLER(sampler_EmissionMap);
TEXTURE2D(_MaskMap);
SAMPLER(sampler_MaskMap);
TEXTURE2D(_RampMap);
SAMPLER(sampler_RampMap);
TEXTURE2D(_SecondaryMap);
SAMPLER(sampler_SecondaryMap);

// The material property block the SRP lays out per material.
//
// Every member here must name a property the shader's Properties block declares. Unity validates the
// layout against the material's property set, and a member with no matching property raises
// "Property offset falls outside of range for type in GetPropertyData" and "Expected instancing
// keynames to match" out of the render loop. When that validation fails, Unity never builds the
// per-instance property buffer, and an instanced draw is submitted with one instance and per-draw
// data nobody wrote. Nothing in the material, the scene, or the draw call says so.
//
// _MainTex_ST and _MainTex_TexelSize sat here for a shader that has no _MainTex: this shader's main
// texture is _DiffuseMap, marked [NoScaleOffset], and the viewport shader declares its own block
// beside its own _MainTex property. _ShadowMapTexture_TexelSize sat here too. It is a built-in
// pipeline uniform. The shadow-caster code that read it sits behind one keyword, and no pragma
// declares that keyword, so the code compiled out of every variant and the read never ran. The
// uniform and the dead code are gone.
CBUFFER_START(UnityPerMaterial)
    float4 _DiffuseMap_TexelSize;
    float4 _NormalMap_TexelSize;
    float4 _EmissionMap_TexelSize;
    float4 _MaskMap_TexelSize;
    float4 _SecondaryMap_TexelSize;
    float _SamplingSharpness;
    float _Cutoff;
    float4 _DiffuseColor;
    float _NormalStrength;
    int _SmoothnessMaskChannel;
    float _SmoothnessStrength;
    int _MetallicMaskChannel;
    float _MetallicStrength;
    int _AOMaskChannel;
    float _AOStrength;
    int _HeightMaskChannel;
    float _HeightStrength;
    float4 _EmissionColor;
    float _EmissionStrength;
    float4 _SizeRange;
    float4 _TilingOffset;
    float _FPS;
    float _MinLinearBrightness;
    float _DiffuseQuantization;
    float _SpecularQuantization;
    float _PointQuantization;
    float _SpotQuantization;
    float _PerspectiveOutlineMaxDistance;
    float _OutlineSize;
    float _OutlineEmissionStrength;
    float4 _OuterOutlineColor;
    float _OuterOutlineThreshold;
    float4 _InnerOutlineColor;
    float _InnerOutlineThreshold;
    float4 _InnerOutlineBias;
    float _PixelsPerUnit;
CBUFFER_END


#ifdef UNITY_DOTS_INSTANCING_ENABLED
    UNITY_DOTS_INSTANCING_START(MaterialPropertyMetadata)
        UNITY_DOTS_INSTANCED_PROP(float4, _DiffuseColor)
        UNITY_DOTS_INSTANCED_PROP(float4, _SizeRange)
        UNITY_DOTS_INSTANCED_PROP(float4, _EmissionColor)
        UNITY_DOTS_INSTANCED_PROP(float, _FPS)
        UNITY_DOTS_INSTANCED_PROP(float, _OutlineEmissionStrength)
        UNITY_DOTS_INSTANCED_PROP(float, _OutlineSize)
        UNITY_DOTS_INSTANCED_PROP(float4, _OuterOutlineColor)
        UNITY_DOTS_INSTANCED_PROP(float4, _InnerOutlineColor)
        UNITY_DOTS_INSTANCED_PROP(float, _PixelsPerUnit)
    UNITY_DOTS_INSTANCING_END(MaterialPropertyMetadata)

    #define _DiffuseColor UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float4, _DiffuseColor)
    #define _SizeRange UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float4, _SizeRange)
    #define _EmissionColor UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float4, _EmissionColor)
    #define _FPS UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float, _FPS)
    #define _OutlineEmissionStrength UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float, _OutlineEmissionStrength)
    #define _OutlineSize UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float, _OutlineSize)
    #define _OuterOutlineColor UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float4, _OuterOutlineColor)
    #define _InnerOutlineColor UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float4, _InnerOutlineColor)
    #define _PixelsPerUnit UNITY_ACCESS_DOTS_INSTANCED_PROP_WITH_DEFAULT(float, _PixelsPerUnit)
#endif

float3 RGBToXYZ(float3 rgb)
{
    rgb = max(rgb, 0.0f);
    #if defined(UNITY_COLORSPACE_GAMMA)
        rgb = pow(rgb, 2.2);
    #endif

    float3x3 mat = float3x3(
        0.4124564, 0.3575761, 0.1804375,
        0.2126729, 0.7151522, 0.0721750,
        0.0193339, 0.1191920, 0.9503041
    );
    return mul(mat, rgb);
}

float3 XYZToLab(float3 xyz)
{
    xyz /= float3(0.90547, 1.0, 1.08883);
    
    float3 f = xyz > 0.008856 ? pow(xyz, 1.0 / 3.0) : (7.787 * xyz + 16.0 / 116.0);
    
    float l = 116.0 * f.y - 16.0;
    float a = 500.0 * (f.x - f.y);
    float b = 200.0 * (f.y - f.z);
    
    return float3(l, a, b);
}

VertexPositionInputs _GetVertexPositionInputs(float3 positionOS)
{
    VertexPositionInputs input;
    input.positionWS = TransformObjectToWorld(positionOS);
    
    
    input.positionVS = TransformWorldToView(input.positionWS);
    input.positionCS = TransformWorldToHClip(input.positionWS);
    
    float4 ndc = input.positionCS * 0.5f;
    input.positionNDC.xy = float2(ndc.x, ndc.y * _ProjectionParams.x) + ndc.w;
    input.positionNDC.zw = input.positionCS.zw;
    

    return input;
}

float2 AtlasUV(float2 uv)
{
    float time = floor(_Time.y * _FPS);
    float currentIndex = (_SizeRange.z + time) % (_SizeRange.w + 1);
    currentIndex = fmod(currentIndex, _SizeRange.x * _SizeRange.y);
    float2 tileCount = float2(1, 1) / float2(_SizeRange.x, _SizeRange.y);
    float tileX = abs(currentIndex - _SizeRange.x * floor(currentIndex * tileCount.x));
    float tileY = abs(1 * _SizeRange.y - (floor(currentIndex * tileCount.x) + 1));
    return ((uv + float2(tileX, tileY)) * tileCount) * _TilingOffset.xy + _TilingOffset.zw;
}

float2 AdjustUVParallaxMapping(float2 atlasUv, float4 tangentWS, float3 normalWS, float3 viewDirectionWS)
{
    float2 uv = atlasUv;
    #if defined(_HEIGHT_MODE_PARALLAX)
        float3 viewDirectionTS = GetViewDirectionTangentSpace(tangentWS, normalWS, viewDirectionWS);
        uv += ParallaxMappingChannel(TEXTURE2D_ARGS(_MaskMap, sampler_MaskMap), viewDirectionTS, _HeightStrength, uv, _HeightMaskChannel);
    #endif
    return uv;
}

float2 EuclideanTexelRate(float2 du, float2 dv, float4 texelSize)
{
    float2 duTexels = du * texelSize.zw;
    float2 dvTexels = dv * texelSize.zw;
    return float2(length(float2(duTexels.x, dvTexels.x)), length(float2(duTexels.y, dvTexels.y)));
}

float SamplingBoxScale()
{
    return exp2(-4.0f * saturate(_SamplingSharpness));
}

float2 SupersampleUvBlend(float2 texelRate)
{
    float s = saturate(_SamplingSharpness);
    return smoothstep(lerp(1.05f, 1.85f, s), lerp(1.5f, 2.8f, s), texelRate);
}

float MinificationFactor(float2 atlasUv, float4 texelSize)
{
    float2 du = ddx(atlasUv) * texelSize.zw;
    float2 dv = ddy(atlasUv) * texelSize.zw;
    return max(length(du), length(dv));
}

float2 SnapTexelUV(float2 atlasUv, float4 texelSize, float2 boxSize)
{
    float2 tx = atlasUv * texelSize.zw - 0.5f * boxSize;
    float2 txOffset = smoothstep(1.0f - boxSize, 1.0f, frac(tx));
    return (floor(tx) + 0.5f + txOffset) * texelSize.xy;
}

// https://www.youtube.com/watch?v=d6tp43wZqps
float2 UpscaleUVs(float2 atlasUv, float4 texelSize)
{
    float2 texelRate = EuclideanTexelRate(ddx(atlasUv), ddy(atlasUv), texelSize);
    float2 boxSize = clamp(texelRate * SamplingBoxScale(), 1e-5, 1.0f);
    return SnapTexelUV(atlasUv, texelSize, boxSize);
}

#define SUPERSAMPLE_GRID_SIZE 4

float2 ClampSupersampleGradient(float2 grad, float4 texelSize)
{
    // Cap UV derivatives in texel space so a UV seam jump between triangles cannot scatter taps across an atlas.
    float len = length(grad * texelSize.zw);
    return len > 8.0f ? grad * (8.0f / len) : grad;
}

float2 SupersampleBoxSize(float2 texelRate, float2 screenBlend)
{
    // Only subdivide the smoothing box along axes that spread across multiple sub-pixel taps.
    float2 effectiveSamples = lerp(1.0f, float(SUPERSAMPLE_GRID_SIZE), screenBlend);
    return clamp(texelRate * SamplingBoxScale() / effectiveSamples, 1e-5, 1.0f);
}

void GetSupersampleParams(float2 rawDu, float2 rawDv, float4 texelSize,
    out float2 du, out float2 dv, out float2 subBox, out float2 uvBlend, out float2 screenBlend)
{
    du = ClampSupersampleGradient(rawDu, texelSize);
    dv = ClampSupersampleGradient(rawDv, texelSize);
    float2 texelRate = EuclideanTexelRate(du, dv, texelSize);
    // Blend each axis independently using Euclidean rates so rotated 1:1 surfaces stay texel-snapped.
    uvBlend = SupersampleUvBlend(texelRate);
    float2 screenRates = float2(length(du * texelSize.zw), length(dv * texelSize.zw));
    screenBlend = smoothstep(1.05f, 1.5f, screenRates);
    subBox = SupersampleBoxSize(texelRate, screenBlend);
}

void GetSupersampleTap(int x, int y, float2 screenBlend, out float2 offset, out float weight)
{
    float2 baseOffset = (float2(x, y) + 0.5f) / SUPERSAMPLE_GRID_SIZE - 0.5f;
    // Collapse tap spread to zero on un-minified axes so sharp edges do not take a uniform 1x1 box blur.
    float2 filterExtent = screenBlend * lerp(1.0f, 0.55f, saturate(_SamplingSharpness));
    offset = baseOffset * filterExtent;
    weight = exp(-6.0f * dot(baseOffset, baseOffset));
}

float4 SampleTexture2DSupersampled(TEXTURE2D_PARAM(tex, samp), float2 atlasUv, float4 texelSize)
{
    float2 du, dv, subBox, uvBlend, screenBlend;
    GetSupersampleParams(ddx(atlasUv), ddy(atlasUv), texelSize, du, dv, subBox, uvBlend, screenBlend);

    float4 sum = 0.0f;
    float weightSum = 0.0f;
    [unroll] for (int y = 0; y < SUPERSAMPLE_GRID_SIZE; y++)
    {
        [unroll] for (int x = 0; x < SUPERSAMPLE_GRID_SIZE; x++)
        {
            float2 offset;
            float weight;
            GetSupersampleTap(x, y, screenBlend, offset, weight);

            float2 tapCenter = atlasUv + offset.x * du + offset.y * dv;
            float2 tapUv = lerp(SnapTexelUV(tapCenter, texelSize, subBox), tapCenter, uvBlend);
            sum += SAMPLE_TEXTURE2D_LOD(tex, samp, tapUv, 0) * weight;
            weightSum += weight;
        }
    }

    return sum / weightSum;
}

float4 SampleTextureFiltered(TEXTURE2D_PARAM(tex, samp), float2 atlasUv, float4 texelSize)
{
    #if defined(_TEXTURE_SAMPLING_TYPE_SUPERSAMPLED)
        return SampleTexture2DSupersampled(TEXTURE2D_ARGS(tex, samp), atlasUv, texelSize);
    #elif defined(_TEXTURE_SAMPLING_TYPE_UPSCALED)
        // Sample mip 0 with zero gradients so hardware anisotropic filtering does not smear snapped texels on angled faces.
        return SAMPLE_TEXTURE2D_LOD(tex, samp, UpscaleUVs(atlasUv, texelSize), 0);
    #elif defined(_TEXTURE_SAMPLING_TYPE_MIPPED)
        // Blend snapped UVs and screen gradients toward native UVs once minification exceeds angled 1:1 rates (~1.5 texels/px).
        float minifyBlend = smoothstep(1.6f, 2.2f, MinificationFactor(atlasUv, texelSize));
        float2 sampledUv = lerp(UpscaleUVs(atlasUv, texelSize), atlasUv, minifyBlend);
        return SAMPLE_TEXTURE2D_GRAD(tex, samp, sampledUv, ddx(atlasUv) * minifyBlend, ddy(atlasUv) * minifyBlend);
    #else
        return SAMPLE_TEXTURE2D_LOD(tex, samp, atlasUv, 0);
    #endif
}

float4 SampleDiffuseAndSecondarySupersampled(float2 atlasUv)
{
    float2 du, dv, diffuseBox, diffuseUvBlend, screenBlend;
    GetSupersampleParams(ddx(atlasUv), ddy(atlasUv), _DiffuseMap_TexelSize, du, dv, diffuseBox, diffuseUvBlend, screenBlend);
    float2 secondaryRate = EuclideanTexelRate(du, dv, _SecondaryMap_TexelSize);
    float2 secondaryBox = SupersampleBoxSize(secondaryRate, screenBlend);
    float2 secondaryUvBlend = SupersampleUvBlend(secondaryRate);

    float4 sum = 0.0f;
    float weightSum = 0.0f;
    [unroll] for (int y = 0; y < SUPERSAMPLE_GRID_SIZE; y++)
    {
        [unroll] for (int x = 0; x < SUPERSAMPLE_GRID_SIZE; x++)
        {
            float2 offset;
            float weight;
            GetSupersampleTap(x, y, screenBlend, offset, weight);

            float2 tapCenter = atlasUv + offset.x * du + offset.y * dv;
            float2 diffuseUv = lerp(SnapTexelUV(tapCenter, _DiffuseMap_TexelSize, diffuseBox), tapCenter, diffuseUvBlend);
            float2 secondaryUv = lerp(SnapTexelUV(tapCenter, _SecondaryMap_TexelSize, secondaryBox), tapCenter, secondaryUvBlend);
            float4 baseTap = SAMPLE_TEXTURE2D_LOD(_DiffuseMap, sampler_DiffuseMap, diffuseUv, 0) * _DiffuseColor;
            float4 secondaryTap = SAMPLE_TEXTURE2D_LOD(_SecondaryMap, sampler_SecondaryMap, secondaryUv, 0);
            sum += float4(lerp(baseTap.rgb, secondaryTap.rgb, saturate(secondaryTap.a)), baseTap.a) * weight;
            weightSum += weight;
        }
    }

    return sum / weightSum;
}

// Secondary color. The albedo sheet is authored grayscale, so its luminance carries the shading
// shape and the hue comes from the material's Diffuse Base Color. _SecondaryMap paints a per-texel
// hue on top of that mix, and the map's own alpha is the weight: alpha 0 keeps the base color,
// alpha 1 wears the map's color, and a value between blends the two. The keyword is the contract —
// a material that enables it must assign the map, because with no map assigned Unity binds black
// and the surface draws black.
float4 SampleSecondaryColor(float2 atlasUv)
{
    return SampleTextureFiltered(TEXTURE2D_ARGS(_SecondaryMap, sampler_SecondaryMap), atlasUv, _SecondaryMap_TexelSize);
}

float4 SampleDiffuseColor(float2 atlasUv)
{
    #if defined(_SECONDARY_COLOR_MAP)
        #if defined(_TEXTURE_SAMPLING_TYPE_SUPERSAMPLED)
            return SampleDiffuseAndSecondarySupersampled(atlasUv);
        #else
            float4 baseColor = SampleTextureFiltered(TEXTURE2D_ARGS(_DiffuseMap, sampler_DiffuseMap), atlasUv, _DiffuseMap_TexelSize) * _DiffuseColor;
            float4 secondary = SampleSecondaryColor(atlasUv);
            return float4(lerp(baseColor.rgb, secondary.rgb, saturate(secondary.a)), baseColor.a);
        #endif
    #endif

    return SampleTextureFiltered(TEXTURE2D_ARGS(_DiffuseMap, sampler_DiffuseMap), atlasUv, _DiffuseMap_TexelSize) * _DiffuseColor;
}

float4 SampleEmissionColor(float2 atlasUv)
{
    return SampleTextureFiltered(TEXTURE2D_ARGS(_EmissionMap, sampler_EmissionMap), atlasUv, _EmissionMap_TexelSize);
}

float4 SampleMaskMap(float2 atlasUv)
{
    return SampleTextureFiltered(TEXTURE2D_ARGS(_MaskMap, sampler_MaskMap), atlasUv, _MaskMap_TexelSize);
}

float4 SampleMaskMapNoLOD(float2 atlasUv)
{
    return SAMPLE_TEXTURE2D(_MaskMap, sampler_MaskMap, atlasUv);
}

float SampleRampMap(float2 uv)
{
    return SAMPLE_TEXTURE2D(_RampMap, sampler_RampMap, uv).r;
}

float3 GenerateNormalFromHeightMap(float2 atlasUv)
{
    float left = SampleMaskMapNoLOD(atlasUv - float2(_MaskMap_TexelSize.x, 0))[_HeightMaskChannel].r;
    float right = SampleMaskMapNoLOD(atlasUv + float2(_MaskMap_TexelSize.x, 0))[_HeightMaskChannel].r;
    float down = SampleMaskMapNoLOD(atlasUv - float2(0, _MaskMap_TexelSize.y))[_HeightMaskChannel].r;
    float up = SampleMaskMapNoLOD(atlasUv + float2(0, _MaskMap_TexelSize.y))[_HeightMaskChannel].r;

    float3 normalTS = float3((left - right) / (_MaskMap_TexelSize.x * 2), (down - up) / (_MaskMap_TexelSize.y * 2), 1);
    normalTS.xy *= _NormalStrength;

    return normalize(normalTS);
}

float MinificationNormalStrength(float2 atlasUv, float4 texelSize)
{
    // Keep full normal detail on 1:1 and upright angled faces (up to ~1.25 texels/px), then damp
    // minified micro-normals so 1-texel grooves and seams stay calm under quantized lighting.
    float minify = MinificationFactor(atlasUv, texelSize);
    return _NormalStrength * lerp(1.0f, 0.2f, smoothstep(1.25f, 2.75f, minify));
}

float3 SampleNormalMapSupersampled(float2 atlasUv, float normalStrength)
{
    float2 du, dv, subBox, uvBlend, screenBlend;
    GetSupersampleParams(ddx(atlasUv), ddy(atlasUv), _NormalMap_TexelSize, du, dv, subBox, uvBlend, screenBlend);

    float3 normalSum = 0.0f;
    float weightSum = 0.0f;
    [unroll] for (int y = 0; y < SUPERSAMPLE_GRID_SIZE; y++)
    {
        [unroll] for (int x = 0; x < SUPERSAMPLE_GRID_SIZE; x++)
        {
            float2 offset;
            float weight;
            GetSupersampleTap(x, y, screenBlend, offset, weight);

            float2 tapCenter = atlasUv + offset.x * du + offset.y * dv;
            float2 tapUv = lerp(SnapTexelUV(tapCenter, _NormalMap_TexelSize, subBox), tapCenter, uvBlend);
            float3 tapNormal = UnpackNormalScale(SAMPLE_TEXTURE2D_LOD(_NormalMap, sampler_NormalMap, tapUv, 0), normalStrength);
            normalSum += tapNormal * weight;
            weightSum += weight;
        }
    }

    float3 meanNormal = normalSum / weightSum;
    float len = length(meanNormal);
    if (len < 1e-4f)
    {
        return float3(0.0f, 0.0f, 1.0f);
    }

    // Damp opposing sub-pixel normal cliffs toward the flat surface normal based on normal dispersion.
    float3 dir = meanNormal / len;
    return normalize(lerp(float3(0.0f, 0.0f, 1.0f), dir, saturate(len * len)));
}

float3 SampleNormalMap(float2 atlasUv)
{
    #if defined(_HEIGHT_TO_NORMALS)
        return GenerateNormalFromHeightMap(atlasUv);
    #else
        float normalStrength = MinificationNormalStrength(atlasUv, _NormalMap_TexelSize);
        #if defined(_TEXTURE_SAMPLING_TYPE_SUPERSAMPLED)
            return SampleNormalMapSupersampled(atlasUv, normalStrength);
        #elif defined(_TEXTURE_SAMPLING_TYPE_UPSCALED) || defined(_TEXTURE_SAMPLING_TYPE_MIPPED)
            return UnpackNormalScale(SampleTextureFiltered(TEXTURE2D_ARGS(_NormalMap, sampler_NormalMap), atlasUv, _NormalMap_TexelSize), normalStrength);
        #endif

        return UnpackNormalScale(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, atlasUv), normalStrength);
    #endif
}

void TestAlphaClip(float4 color)
{
    #if defined(_ALPHA_CUTOUT)
        clip(color.a - _Cutoff);
    #endif
}

float4 Saturation(float4 color, float saturation)
{
    float luma = dot(color.rgb, float3(0.2126729, 0.7151522, 0.0721750));
    return float4(luma.xxx + saturation * (color.rgb - luma.xxx), color.a);
}

float AverageFloat3(float3 value)
{
    return max(value.r + value.b + value.g, HALF_MIN) / 3.0f;
}

float Posterize(float value, float steps)
{
    float safeSteps = max(steps, 1.0f);
    return floor(value * safeSteps) / safeSteps;
}

float3 Posterize(float3 value, float steps)
{
    float safeSteps = max(steps, 1.0f);
    return floor(value * safeSteps) / safeSteps;
}

float Remap(float value, float2 inputRange, float2 outputRange)
{
    return outputRange.x + (value - inputRange.x) * (outputRange.y - outputRange.x) / (inputRange.y - inputRange.x);
}

float3 Remap(float3 value, float2 inputRange, float2 outputRange)
{
    return outputRange.x + (value - inputRange.x) * (outputRange.y - outputRange.x) / (inputRange.y - inputRange.x);
}

float Quantize(float value, float track, float amount)
{
    #if defined(_QUANTIZATION_TYPE_RAMP)
        return SampleRampMap(float2(saturate(value), track)) * value;
    #endif

    return Posterize(value, amount);
}

float3 Quantize(float3 value, float track, float amount)
{
    #if defined(_QUANTIZATION_TYPE_RAMP)
        return SampleRampMap(float2(saturate(AverageFloat3(value)), track)) * value;
    #endif

    return Posterize(value, amount);
}

float QuantizeAndRemap(float value, float track, float amount, float minValue)
{
    #if defined(_QUANTIZATION_TYPE_RAMP)
        float quantized = SampleRampMap(float2(saturate(value), track)) * value;
    #else
        float quantized = Posterize(value, amount);
    #endif

    return Remap(quantized, float2(0, 1.0f), float2(minValue, 1.0f));
}

float3 QuantizeAndRemap(float3 value, float track, float amount, float minValue)
{
    #if defined(_QUANTIZATION_TYPE_RAMP)
        float3 quantized = SampleRampMap(float2(saturate(AverageFloat3(value)), track)) * value;
    #else
        float3 quantized = Posterize(value, amount);
    #endif

    return Remap(quantized, float2(0, 1.0f), float2(minValue, 1.0f));
}

VertexPositionInputs CylindricalBillboard(float3 positionOS, float3 positionWS)
{
    float3 direction = _WorldSpaceCameraPos - positionWS;
    float rad = atan2(direction.x, direction.z);
    float _sin = sin(rad);
    float _cos = cos(rad);
    float3x3 _mat = float3x3(_cos, 0, _sin, 0, 1, 0, -_sin, 0, _cos);
    float3 newPositionOS = mul(_mat, positionOS);
    return GetVertexPositionInputs(newPositionOS);
}

float3x3 CylindricalBillboardMatrix(float3 positionWS)
{
    float3 direction = _WorldSpaceCameraPos - positionWS;
    float rad = atan2(direction.x, direction.z);
    float _sin = sin(rad);
    float _cos = cos(rad);
    return float3x3(_cos, 0, _sin, 0, 1, 0, -_sin, 0, _cos);
}

float3 RGBToHSV(float3 color)
{
    float4 k = float4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    float4 p = lerp(float4(color.bg, k.wz), float4(color.gb, k.xy), step(color.b, color.g));
    float4 q = lerp(float4(p.xyw, color.r), float4(color.r, p.yzx), step(p.x, color.r));
    float d = q.x - min(q.w, q.y);
    float e = 1e-10;
    return float3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

float3 HSVToRGB(float3 color)
{
    float4 k = float4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    float3 p = abs(frac(color.xxx + k.xyz) * 6.0 - k.www);
    return color.z * lerp(k.xxx, saturate(p - k.xxx), color.y);
}

float4 BlendSoftLight(float4 baseColor, float4 blendColor, float opacity)
{
    float3 baseRgb = saturate(baseColor.rgb);
    float3 blendRgb = saturate(blendColor.rgb);
    #if !defined(UNITY_COLORSPACE_GAMMA)
        baseRgb = LinearToSRGB(baseRgb);
        blendRgb = LinearToSRGB(blendRgb);
    #endif

    float3 result1 = 2.0 * baseRgb * blendRgb + baseRgb * baseRgb * (1.0 - 2.0 * blendRgb);
    float3 result2 = sqrt(baseRgb) * (2.0 * blendRgb - 1.0) + 2.0 * baseRgb * (1.0 - blendRgb);
    float3 zeroOrOne = step(0.5, blendRgb);
    float3 blended = result2 * zeroOrOne + (1.0 - zeroOrOne) * result1;

    #if !defined(UNITY_COLORSPACE_GAMMA)
        blended = SRGBToLinear(blended);
    #endif

    return float4(lerp(baseColor.rgb, blended, opacity), lerp(baseColor.a, blendColor.a, opacity));
}

float4 BlendOverlay(float4 baseColor, float4 blendColor, float opacity)
{
    float3 baseRgb = saturate(baseColor.rgb);
    float3 blendRgb = saturate(blendColor.rgb);
    #if !defined(UNITY_COLORSPACE_GAMMA)
        baseRgb = LinearToSRGB(baseRgb);
        blendRgb = LinearToSRGB(blendRgb);
    #endif

    float3 result1 = 1.0 - 2.0 * (1.0 - baseRgb) * (1.0 - blendRgb);
    float3 result2 = 2.0 * baseRgb * blendRgb;
    float3 zeroOrOne = step(baseRgb, 0.5);
    float3 blended = result2 * zeroOrOne + (1.0 - zeroOrOne) * result1;

    #if !defined(UNITY_COLORSPACE_GAMMA)
        blended = SRGBToLinear(blended);
    #endif

    return float4(lerp(baseColor.rgb, blended, opacity), lerp(baseColor.a, blendColor.a, opacity));
}

float4 BlendOverwrite(float4 baseColor, float4 blendColor, float opacity)
{
    return lerp(baseColor, blendColor, opacity);
}

float GetLuminance(float4 color)
{
    return (0.2126f * color.r + 0.7152f * color.g + 0.0722 * color.b);
}

float Square(float value)
{
	return value * value;
}

#endif