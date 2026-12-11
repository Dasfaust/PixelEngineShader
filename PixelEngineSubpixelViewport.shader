Shader "PixelEngineSubpixelViewport"
{
    Properties
    {
        _MainTex("Base Map", 2D) = "white" {}

        [Header(Viewport Properties)]
        _ZoomLevel("Zoom Level", float) = 1
        _SubPixelOffset("Subpixel UV Offset", vector) = (0, 0, 0, 0)
        _EdgeMargin("Edge Margin (texels)", float) = 2
        [Toggle(_ATLASED)] _Atlased("Sample an Atlas Cell", float) = 0
        _AtlasSizeRange("Atlas Grid (x columns, y rows, z cell, w total)", vector) = (8, 2, 0, 16)
        _AtlasSlide("Atlas Slide (x fraction of a cell)", vector) = (0, 0, 0, 0)
        _AtlasCellAspect("Atlas Cell Aspect (texels wide over texels tall)", float) = 1.7777778

        [Header(Color Options)]
        [NoScaleOffset] _Palette("Color Palette", 2D) = "white" { }
        [Toggle(_QUANTIZE_COLORS)] _QuantizeColors("Quantize to Palette", float) = 0
        [KeywordEnum(RGB, CIELab)] _Quantize_Space("Quantization Color Space", float) = 0

        [Header(Rendering Options)]
        _Cutoff("Alpha Clip Threshold", Range(0, 1)) = 0.5
        [HideInInspector] _SurfaceType("Surface Type", Integer) = 0
        [HideInInspector] _Cull("Cull Mode", float) = 2
        [HideInInspector] _SrcBlend("Source Blend", float) = 1
        [HideInInspector] _DstBlend("Destination Blend", float) = 0
        [HideInInspector] _ZWrite("ZWrite ", float) = 1
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "ForwardUnlit"
            
            Cull [_Cull]
            ZWrite [_ZWrite]
            Blend [_SrcBlend] [_DstBlend]
            
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "ShaderLibrary/BilinearPointSampling.hlsl"
            #include "ShaderLibrary/ColorOperations.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            #pragma shader_feature_local_fragment _ _ALPHA_CUTOUT
            #pragma shader_feature_local_fragment _ _QUANTIZE_COLORS
            #pragma shader_feature_local_fragment _ _ATLASED
            #pragma shader_feature_local_fragment _QUANTIZE_SPACE_RGB _QUANTIZE_SPACE_CIELAB

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);
            TEXTURE2D(_Palette);
            SAMPLER(sampler_Palette);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _MainTex_TexelSize;
                float4 _Palette_TexelSize;
                float _ZoomLevel;
                float4 _SubPixelOffset;
                float _EdgeMargin;
                float4 _AtlasSizeRange;
                float4 _AtlasSlide;
                float _AtlasCellAspect;
                float _Cutoff;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            Varyings vert(Attributes attributes)
            {
                Varyings varyings;
                varyings.positionCS = TransformObjectToHClip(attributes.positionOS.xyz);
                varyings.uv = TRANSFORM_TEX(attributes.uv, _MainTex);
                varyings.color = attributes.color;
                return varyings;
            }

            half4 frag(Varyings varyings) : SV_Target
            {
                // The render texture carries a margin of _EdgeMargin texels on every
                // edge: the camera renders a wider region and the screen maps the clean
                // inner window. The atlased background reads the atlas, which carries no
                // margin, so its window skips the margin math; the world viewport reads
                // its own render texture and keeps it.
                float2 windowSize = 1.0 - 2.0 * _EdgeMargin * _MainTex_TexelSize.xy;
                float2 adjustedUv = ((varyings.uv - 0.5) / _ZoomLevel * windowSize + 0.5) + _SubPixelOffset.xy;
                // The atlased toggle carries the viewport UV into the selected atlas
                // cell with the refactored AtlasUV, then the original snap-and-ramp
                // answers the atlas UV. The world viewport keeps the toggle off and
                // samples its own render texture directly.
#if defined(_ATLASED)
                // The atlased path reads through the box variant: the cell rect is the box,
                // so the snap scale and phase anchor to the cell corner the way the old
                // uv rect anchored them. Sampling in absolute atlas coordinates instead
                // left a constant fractional phase at the cell origin, and every pixel
                // center landed inside the blend ramp: a slight blur over the whole cell.
                // The slide shifts the box origin, so the read window travels continuously
                // across the strip row while the ramp stays phase-aligned.
                float2 cellSize = float2(1.0, 1.0) / _AtlasSizeRange.xy;
                float2 cellOrigin = AtlasUV(float2(0.0, 0.0), _AtlasSizeRange);
                // The cell's texels stay square on screen: the read window crops to the
                // screen's aspect inside the cell, the way the old uv rect did. A cell
                // stretched into a quad of a different aspect turns its texels into
                // rectangles, and the snap bleeds one extra pixel along the long axes.
                float screenAspect = _ScreenParams.x / _ScreenParams.y;
                float cropW = min(1.0, _AtlasCellAspect / screenAspect);
                float cropH = min(1.0, screenAspect / _AtlasCellAspect);
                float2 cropOrigin = float2(
                    cellOrigin.x + _AtlasSlide.x * cellSize.x + cellSize.x * (1.0 - cropW) * 0.5,
                    cellOrigin.y + cellSize.y * (1.0 - cropH) * 0.5);
                float4 cellBox = float4(cropOrigin.x, cropOrigin.y, cellSize.x * cropW, cellSize.y * cropH);
                float2 windowUv = cellBox.xy + adjustedUv * cellBox.zw;
                float2 sampledUv = BilinearPointSamplingBox(windowUv, cellBox, _MainTex_TexelSize);
#else
                float4 box = float4(_EdgeMargin * _MainTex_TexelSize.xy, windowSize);
                float2 sampledUv = BilinearPointSamplingBox(adjustedUv, box, _MainTex_TexelSize);
#endif
                half4 originalColor = SAMPLE_TEXTURE2D_GRAD(_MainTex, sampler_MainTex,
                    sampledUv, ddx(adjustedUv), ddy(adjustedUv));
                originalColor *= varyings.color;
                
                #if defined(_ALPHA_CUTOUT)
                    clip(originalColor.a - _Cutoff);
                #endif

                #if !defined(_QUANTIZE_COLORS)
                return originalColor;
                #endif

                #if defined(_QUANTIZE_SPACE_CIELAB)
                originalColor = float4(RGBToLab(originalColor.rgb), originalColor.a);
                #endif

                int paletteWidth = (int)_Palette_TexelSize.z;
                half3 posterizedColor = 0;
                float minDistance = 3.402823466e+38;

                for (int i = 0; i < paletteWidth; ++i)
                {
                    float2 paletteUv = float2((i + 0.5) * _Palette_TexelSize.x, 0.5);
                    half3 paletteColor = SAMPLE_TEXTURE2D(_Palette, sampler_Palette, paletteUv).rgb;

                    #if defined(_QUANTIZE_SPACE_CIELAB)
                    float dist = distance(originalColor, RGBToLab(paletteColor));
                    #else
                    float dist = distance(originalColor, paletteColor);
                    #endif

                    if (dist < minDistance)
                    {
                        minDistance = dist;
                        posterizedColor = paletteColor;
                    }
                }

                return half4(posterizedColor, originalColor.a);
            }
            ENDHLSL
        }
    }

    CustomEditor "PixelEngine.Editor.PixelEngineShaderInspector"
}