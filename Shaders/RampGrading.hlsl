#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

TEXTURE2D(_RampCool);
SAMPLER(sampler_RampCool);

TEXTURE2D(_RampWarm);
SAMPLER(sampler_RampWarm);

// Memo: ランプ色自体は他でも使いたい需要がありそうだから別途API化
float3 RampColor(float2 uv, Light light)
{
    // TODO?: ここ単純に入力uvを使うんじゃなくて割とややこしいマッピングロジックがあるっぽい。。。(余裕があれば対応)
    
    float3 rampCool = SAMPLE_TEXTURE2D(_RampCool, sampler_RampCool, uv);
    float3 rampWarm = SAMPLE_TEXTURE2D(_RampWarm, sampler_RampWarm, uv);
    float daylight = light.direction.y * 0.5 + 0.5;
    return lerp(rampCool, rampWarm, daylight);
}

// Toonシェーダで最も基本となるシェーディングロジック
float4 RampGradingFilter(float4 currentCol, float4 rampCol, float halfLambert, float threshold, float smooth) // 融通が利くようRampColor()の直接的な呼び出しを避け外から影色を受け取るようにする
{
    float shadow = 1 - smoothstep(threshold - smooth, threshold , halfLambert);
    return lerp(currentCol, rampCol, shadow);
}