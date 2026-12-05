#ifndef TOON_OUTLINES_INCLUDED
#define TOON_OUTLINES_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareNormalsTexture.hlsl"

// https://forum.unity.com/threads/getting-scene-depth-z-buffer-of-the-orthographic-camera.601825/#post-4966334
float CorrectDepth(float rawDepth)
{
    float persp = LinearEyeDepth(rawDepth, _ZBufferParams);
    float ortho = (_ProjectionParams.z - _ProjectionParams.y) * (1 - rawDepth) + _ProjectionParams.y;
    return lerp(persp, ortho, unity_OrthoParams.w);
}

float LoadOutlineDepth(int2 pixelCoord)
{
    float rawDepth = LoadSceneDepth(uint2(pixelCoord));
    return CorrectDepth(rawDepth);
}

bool TryLoadOutlineNormal(int2 pixelCoord, out float3 viewNormal)
{
    float3 rawNormal = LoadSceneNormals(uint2(pixelCoord));
    float lenSq = dot(rawNormal, rawNormal);
    if (lenSq <= 1e-4f)
    {
        viewNormal = float3(0.0f, 0.0f, 1.0f);
        return false;
    }

    viewNormal = normalize(mul((float3x3)UNITY_MATRIX_V, rawNormal * rsqrt(lenSq)));
    return true;
}

// Strictly antisymmetric edge-side selector so one side of each crease receives a 1-pixel
// outline without blind spots perpendicular to normalEdgeBias.
bool IsOutlineSide(float3 diff, float3 bias)
{
    float d0 = dot(diff, bias);
    if (abs(d0) > 1e-3f)
    {
        return d0 > 0.0f;
    }

    if (abs(diff.y) > 1e-3f)
    {
        return diff.y > 0.0f;
    }

    if (abs(diff.z) > 1e-3f)
    {
        return diff.z > 0.0f;
    }

    return diff.x > 0.0f;
}

// Threshold entry ramp: a measure past its threshold ramps in across [T, T * OUTLINE_RAMP_SPAN].
// Every blend mode below weights by the mask, so a pixel whose measure sits near the threshold
// travels an intensity band under sampling jitter, and does not flip.
#define OUTLINE_RAMP_SPAN 1.25f

// https://github.com/KodyJKing/hello-threejs
float4 BlendOutlines(float4 diffuseColor, float4 outerColor, float4 innerColor, float2 positionSS, float thickness, float depthThreshold, float normalThreshold, float3 normalEdgeBias)
{
    int2 maxCoord = max(int2(_ScreenSize.xy) - 1, int2(0, 0));
    int2 pixelCoord = clamp(int2(positionSS), int2(0, 0), maxCoord);

    // Whole texels: neighbor reads load integer texel coordinates directly from the depth and
    // normals textures so camera pans stay locked to exact pixels with no filtering drift.
    float outlineSize = floor(thickness + 0.5f);

    #if defined(_OUTLINES_PERSPECTIVE)
        // Adjust outline size to be smaller as the camera gets further away.
        // UNITY_MATRIX_M is the pipeline's name for the object-to-world matrix. It is unity_ObjectToWorld on a
        // plain draw, and core/UnityInstancing.hlsl redefines it to the DOTS instanced one when the variant carries
        // DOTS_INSTANCING_ON, where universal/UnityInput.hlsl declares no unity_ObjectToWorld at all. The origin a
        // RenderParams submission carries is Unity's own value for the whole submission, not one instance's origin.
        float4 objectOriginWS = mul(UNITY_MATRIX_M, float4(0.0f, 0.0f, 0.0f, 1.0f));
        float distanceWS = distance(_WorldSpaceCameraPos, objectOriginWS.xyz);
        float distancePercentage = saturate(Remap(distanceWS, float2(0, _PerspectiveOutlineMaxDistance), float2(1.0f, 0)));
        outlineSize = floor(outlineSize * distancePercentage + 0.5f);
    #endif

    int outlineStep = max((int)outlineSize, 0);
    if (outlineStep == 0)
    {
        #if defined(_DEBUG_OUTLINES) || defined(_OUTLINES_LIGHTING_EMISSIVE) || defined(_OUTLINES_LIGHTING_UNLIT)
            return float4(0.0f, 0.0f, 0.0f, 0.0f);
        #else
            return diffuseColor;
        #endif
    }

    float fragDepth = LoadOutlineDepth(pixelCoord);
    float3 fragNormal;
    bool hasCenterNormal = TryLoadOutlineNormal(pixelCoord, fragNormal);

    int2 offsets[4] =
    {
        int2( outlineStep, 0),
        int2(-outlineStep, 0),
        int2(0,  outlineStep),
        int2(0, -outlineStep)
    };

    float depthDifference = 0.0f;
    float maxNormalDiff = 0.0f;
    [unroll] for (int i = 0; i < 4; i++)
    {
        int2 sampleCoord = clamp(pixelCoord + offsets[i], int2(0, 0), maxCoord);
        depthDifference += LoadOutlineDepth(sampleCoord) - fragDepth;

        float3 neighborNormal;
        if (hasCenterNormal && TryLoadOutlineNormal(sampleCoord, neighborNormal))
        {
            float3 normalDelta = neighborNormal - fragNormal;
            if (IsOutlineSide(normalDelta, normalEdgeBias))
            {
                maxNormalDiff = max(maxNormalDiff, length(normalDelta * normalEdgeBias));
            }
        }
    }

    // The symmetric pairs cancel on a planar slope, so the surviving depth sum marks a depth
    // discontinuity, positive on the low side of the step.
    depthDifference = smoothstep(depthThreshold, depthThreshold * OUTLINE_RAMP_SPAN, depthDifference);
    float normalDifference = smoothstep(normalThreshold, normalThreshold * OUTLINE_RAMP_SPAN, maxNormalDiff);
    // The outer mask gates the inner mask: at a depth discontinuity the inner outline yields
    // to the outer, and the gate blends across the ramp band.
    normalDifference = (1.0f - depthDifference) * normalDifference;
    
    float outlineMask = saturate(depthDifference + normalDifference);

    #if defined(_DEBUG_OUTLINES)
        float maskSum = max(depthDifference + normalDifference, 1e-5f);
        float4 debugColor = (outerColor * depthDifference + innerColor * normalDifference) / maskSum;
        return debugColor * outlineMask;
    #endif

    float diffuseModifier = 1.0f;
    #if defined(_OUTLINES_LIGHTING_EMISSIVE) || defined(_OUTLINES_LIGHTING_UNLIT)
        diffuseModifier = outlineMask;
    #endif

    float4 result = diffuseColor * diffuseModifier;

    // Inner geometry creases use the selected blend mode (SoftLight by default) for a soft crease.
    float innerOpacity = normalDifference * innerColor.a;
    #if defined(_OUTLINES_BLENDING_OVERLAY)
        result = BlendOverlay(result, innerColor, innerOpacity);
    #elif defined(_OUTLINES_BLENDING_OVERWRITE)
        result = BlendOverwrite(result, innerColor, innerOpacity);
    #else
        result = BlendSoftLight(result, innerColor, innerOpacity);
    #endif

    // Outer depth silhouettes blend directly so edge outlines stay crisp across bright and dark faces.
    float outerOpacity = depthDifference * outerColor.a;
    result = BlendOverwrite(result, outerColor, outerOpacity);

    return result;
}

#endif