#ifndef PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED
#define PIXEL_ENGINE_BILINEAR_POINT_SAMPLING_INCLUDED

// https://www.youtube.com/watch?v=d6tp43wZqps
//
// The original snap-and-ramp, run inside a box: the uv region the screen reads.
// The box carries the two numbers the snap needs and the full texture cannot
// give. Its scale is the region's texels over the screen's pixels, uniform
// across the screen, so the snap window does not wobble per quad. Its phase is
// anchored to the region corner, so the texel grid rides the picture the screen
// reads instead of the texture grid a fractional region offset slides across.
//
// Inside the box the ramp behaves as it always did: at an integer magnification
// every pixel center lands at frac zero or at the window edge, so the
// smoothstep answers zero or one and each pixel snaps whole to a texel center.
// Under motion and under minification the mapping stays continuous, so nothing
// pops, creeps, or shimmers.
float2 BilinearPointSamplingUV(float2 uv, float4 box, float4 texelSize)
{
    // The box in texels: its uv size over the texture's texel size.
    float2 boxTexels = box.zw * texelSize.zw;

    // The sample position inside the box, in texels, shifted by half the
    // texel footprint so an integer magnification lands the pixel centers on
    // texel centers or on the window edge.
    float2 boxUV = (uv - box.xy) / box.zw;
    float2 boxSize = clamp(fwidth(uv) * texelSize.zw, 1e-5, 1);
    float2 tx = boxUV * boxTexels - 0.5 * boxSize;

    // The ramp bridges the floor jump, so the mapping is continuous across a
    // texel edge and under motion.
    float2 txOffset = smoothstep(1 - boxSize, 1, frac(tx));
    float2 sampled = (floor(tx) + 0.5 + txOffset) / boxTexels;

    return box.xy + sampled * box.zw;
}

#endif