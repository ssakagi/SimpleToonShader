#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

float4 IndirectLightFilter(float4 currentCol, float3 normal, float intensity = 0.4) // Memo: 今回はAOについては対応しない
{
    float3 indirectLightCol = SampleSH(normal);
    float3 result = currentCol.rgb + indirectLightCol * intensity; // lerp(currentCol, overlayCol, intensity)でも良いけど...とりあえず加算
    return float4(result, currentCol.a);
}