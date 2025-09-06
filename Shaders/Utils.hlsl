#ifndef SIMPLE_TOON_UTILS_INCLUDED
#define SIMPLE_TOON_UTILS_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

float3 HsvCorrection(float3 color, float hue, float sat, float val)
{
    float3 hsv = RgbToHsv(color);
    hsv.r += hue;
    hsv.g += sat;
    hsv.b += val;
    return HsvToRgb(hsv);
}

float4 HsvCorrection(float4 color, float hue, float sat, float val)
{
    float3 rgb = HsvCorrection(color.rgb, hue, sat, val);
    return float4(rgb, color.a);
}

float Overlay(float base, float blend)
{
    float t = step(0.5, base); // t == 0 ... 乗算, t == 1 ... スクリーン
    return lerp(2.0 * base * blend, 1.0 - 2.0 * (1.0 - base) * (1.0 - blend), t);
}

float3 Overlay(float3 base, float3 blend)
{
    return float3(Overlay(base.r, blend.r), Overlay(base.g, blend.g), Overlay(base.b, blend.b));
}

#endif