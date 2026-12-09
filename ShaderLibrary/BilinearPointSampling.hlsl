#ifndef PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED
#define PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED

// https://www.youtube.com/watch?v=d6tp43wZqps
//
// Two answers with one gate at one texel per pixel. While a texel covers at
// least one pixel, snap to the texel center with a hard step: the answer never
// depends on where a pixel center falls inside its texel, so an integer
// upscale stays crisp at every phase. Once a texel minifies below one pixel,
// follow a continuous remap: its smoothstep bridges the floor jump, so the
// mapping moves smoothly under a zoom and a minified background scales without
// creeping or aliasing. The two answers are never mixed: a mix drifts at
// sub-texel speed while the zoom moves, and that drift reads as creep.
float2 BilinearPointSamplingUV(float2 uv, float4 texelSize)
{
    // Texels one pixel spans: below one the texel is magnified, above one it is
    // minified. The gate sits at one texel per pixel.
    float2 texelsPerPixel = max(fwidth(uv) * texelSize.zw, 1e-5);
    float2 cell = uv * texelSize.zw;

    // Magnified or 1:1: the texel center, hard.
    float2 snapped = floor(cell) + 0.5;

    // Minified: a continuous remap. The ramp runs the full texel and lands on
    // the next texel's center at the texel edge, so the mapping crosses texel
    // boundaries without a jump.
    float2 ramped = floor(cell) + 0.5 + smoothstep(0.0, 1.0, frac(cell));

    float2 gate = step(1.0, texelsPerPixel);
    return lerp(snapped, ramped, gate) * texelSize.xy;
}

#endif