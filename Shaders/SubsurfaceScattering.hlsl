#include "Utils.hlsl"

float4 SSSFilter(float4 currentCol, float3 lightCol, float halfLambert, float threshold, float width, float strength)
{
    float3 hsv = RgbToHsv(lightCol);
    hsv.r = 0.01;
    hsv.g += strength;
    float3 blendLightCol = HsvToRgb(hsv);
    
    float3 overlayCol = Overlay(currentCol, blendLightCol); // 影色に彩度を上げた光色をオーバーレイ合成(注:この色をそのまま使うわけではない)
    
    // 影色と計算したオーバーレイ色をグラデーション
    float t = step(threshold, halfLambert);
    t = lerp(smoothstep(threshold - width, threshold, halfLambert), 0, t); // 明暗境界に近づくほどオーバレイ色に漸近(影じゃない部分ではキャンセル)
    float3 result = lerp(currentCol.rgb, overlayCol, t);
    return float4(result, currentCol.a);
}