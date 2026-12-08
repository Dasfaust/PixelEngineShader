#ifndef PIXEL_ENGINE_COLOR_OPERATIONS_INCLUDED
#define PIXEL_ENGINE_COLOR_OPERATIONS_INCLUDED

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

float3 RGBToLab(float3 rgb)
{
    return XYZToLab(RGBToXYZ(rgb));
}

// The inverse of RGBToLab: CIELab back to the same linear RGB the forward pair read.
// The white point and the matrix are the forward pair's own, so a Lab value round-trips
// through LabToRGB(RGBToLab(color)) to within float precision.
float3 LabToRGB(float3 lab)
{
    float fy = (lab.x + 16.0) / 116.0;
    float3 f = float3(fy + lab.y / 500.0, fy, fy - lab.z / 200.0);
    float3 cube = f * f * f;
    float3 mask = step(0.008856, cube);
    float3 xyz = lerp((f - 16.0 / 116.0) / 7.787, cube, mask);
    xyz *= float3(0.90547, 1.0, 1.08883);

    float3x3 mat = float3x3(
        3.2404542, -1.5371385, -0.4985314,
        -0.9692660, 1.8760108, 0.0415560,
        0.0556434, -0.2040259, 1.0572252
    );
    return max(mul(mat, xyz), 0.0);
}

#endif