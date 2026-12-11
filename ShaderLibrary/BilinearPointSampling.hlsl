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

// The box variant: the same snap-and-ramp run inside the uv region the screen
// reads. The region's corner anchors the ramp's phase, so the texel grid rides
// the picture the screen reads instead of the absolute texture grid, whose
// fractional origin would land every pixel center inside the blend ramp.
float2 BilinearPointSamplingBox(float2 uv, float4 box, float4 texelSize)
{
    float2 boxTexels = box.zw * texelSize.zw;
    float2 boxUV = (uv - box.xy) / box.zw;
    // The snap-and-ramp contract: at a whole-texel ratio (a whole number of
    // screen pixels per texel) the snap goes hard and every texel lands whole;
    // at a fractional ratio the ramp's approximation answers, so the zoom
    // stays smooth. The switch at the whole ratios is seamless because the
    // ramp's approximation is exact there. Aligning the read window's origin
    // instead does not work: the box mapping's half-texel shift still wakes
    // the ramp at whole ratios, measured as graded blocks beside every star.
    float2 texelsPerPixel = fwidth(uv) * texelSize.zw;
    float2 pixelsPerTexel = float2(1.0, 1.0) / texelsPerPixel;
    float2 crisp = step(abs(pixelsPerTexel - floor(pixelsPerTexel + 0.5)), 0.02);
    float2 boxSize = clamp(texelsPerPixel, 1e-5, 1);
    float2 tx = boxUV * boxTexels - 0.5 * boxSize;
    float2 ramp = smoothstep(1 - boxSize, 1, frac(tx));
    float2 txOffset = ramp * (1.0 - crisp);
    return box.xy + (floor(tx) + 0.5 + txOffset) / boxTexels * box.zw;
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