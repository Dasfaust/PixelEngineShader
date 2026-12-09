#ifndef PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED
#define PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED

// https://www.youtube.com/watch?v=d6tp43wZqps
//
// Snap to a texel center while a texel covers at least one pixel, and blend
// across texels once a texel minifies below one pixel. The snap is a hard
// step, so a crisp answer never depends on where a pixel center falls inside
// its texel: an integer upscale stays crisp at every phase, and no ramp width
// mixes a neighbour texel into a magnified pixel. The blend carries the
// minified case, where a hard step would alias and crawl under a zoom.
float2 BilinearPointSamplingUV(float2 uv, float4 texelSize)
{
    // Texels one pixel spans: below one the texel is magnified, above one it is
    // minified. This is the gate between snapping and blending, and it crosses
    // one at exactly one texel per pixel.
    float2 texelsPerPixel = max(fwidth(uv) * texelSize.zw, 1e-5);
    float2 snapped = (floor(uv * texelSize.zw) + 0.5) * texelSize.xy;
    float2 blend = saturate(texelsPerPixel - 1.0);
    return lerp(snapped, uv, blend);
}

#endif