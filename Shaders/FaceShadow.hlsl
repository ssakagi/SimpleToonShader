#include "SubsurfaceScattering.hlsl"

TEXTURE2D(_SdfTex);
SAMPLER(sampler_SdfTex);
float4 _SdfTex_ST;

float4 SdfFaceShadowFilter(float4 currentCol, float4 blendCol, float2 uv, Light light, float smooth, float sssWidth = 0.2, float sssStrength = 0.3)
// Memo: 使用しているモデルは顔のテクスチャの中に色々なパーツを押し込んで適当にUVマッピングする設計なので用意したSdfテクスチャだと
// 目の部分を上手くライティングできない... -> 今回はあくまでモダンなToonシェーダの技術学習が目的なのでいちいち対応はしない
{
    float3 forward = TransformObjectToWorldNormal(float3(0, 0, 1));
    float3 right = TransformObjectToWorldNormal(float3(1, 0, 0));
    float FdotL = dot(forward, light.direction);
    float RdotL = dot(right, light.direction);

    uv = TRANSFORM_TEX(uv, _SdfTex);

    float leftLightSdf = SAMPLE_TEXTURE2D(_SdfTex, sampler_SdfTex, uv);
    uv.x *= -1;
    float rightLightSdf = SAMPLE_TEXTURE2D(_SdfTex, sampler_SdfTex, uv);
    float currentMask = 1 - lerp(leftLightSdf, rightLightSdf, step(0, RdotL)); // テクスチャの明るい部分で閾値が低くなる(影になりにくい)方がマスクとして直感的だから反転

    float halfLambert = saturate(FdotL * 0.5 + 0.5);
    float shadow = 1 - smoothstep(currentMask, currentMask + smooth, halfLambert); // TODO: ジャギーの解消(アンチエイリアス?)
    // return shadow;
    float4 result = lerp(currentCol, blendCol, shadow);
    return SSSFilter(result, light.color, halfLambert, currentMask + smooth, sssWidth, sssStrength);
}