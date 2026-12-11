#ifndef PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED
#define PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED

// https://www.youtube.com/watch?v=d6tp43wZqps
float2 BilinearPointSampling(float2 uv, float4 texelSize)
{
    float2 boxSize = clamp(fwidth(uv) * texelSize.zw, 1e-5, 1);
    float2 tx = uv * texelSize.zw - 0.5 * boxSize;
    float2 txOffset = smoothstep(1 - boxSize, 1, frac(tx));
    return (floor(tx) + 0.5 + txOffset) * texelSize.xy;
}

// The engine's AtlasUV (ShaderLibrary/Common.hlsl) carries a sprite sheet tile
// through tiling and offset. Adapted here for the background atlas: the grid
// and the cell the screen reads arrive as material properties the driver
// writes, and the unit viewport UV is scaled and offset into the selected
// cell the way a tile is scaled and offset into a sheet.
float2 AtlasUV(float2 uv, float4 sizeRange)
{
    float2 tileCount = float2(1, 1) / float2(sizeRange.x, sizeRange.y);
    float currentIndex = sizeRange.z % (sizeRange.w + 1);
    currentIndex = fmod(currentIndex, sizeRange.x * sizeRange.y);
    float tileX = abs(currentIndex - sizeRange.x * floor(currentIndex * tileCount.x));
    float tileY = abs(1 * sizeRange.y - (floor(currentIndex * tileCount.x) + 1));
    return (uv + float2(tileX, tileY)) * tileCount;
}

#endif