#include "Utils.hlsl"

// Sobelカーネル
static const float3x3 sobelX = {
    -1, 0, 1,
    -2, 0, 2,
    -1, 0, 1
};
static const float3x3 sobelY = {
    -1, -2, -1,
     0,  0,  0,
     1,  2,  1
};

TEXTURE2D(_CameraDepthTexture);
SAMPLER(sampler_CameraDepthTexture);

float4 TransformHClipToNormalizedScreenPos(float4 positionCS)
{
    float4 o = positionCS * 0.5f;
    o.xy = float2(o.x, o.y * _ProjectionParams.x) + o.w;
    o.zw = positionCS.zw;
    return o / o.w;
}

half SampleOffsetDepth(float3 positionVS, float2 offset)
{
    // カメラとの距離やカメラのFOVで見た目上の輪郭の太さが変わらないようにオフセットをViewSpaceで計算する
    float3 samplePositionVS = float3(positionVS.xy + offset, positionVS.z);
    float4 samplePositionCS = TransformWViewToHClip(samplePositionVS);
    float4 samplePositionVP = TransformHClipToNormalizedScreenPos(samplePositionCS);
    
    float offsetDepth = SAMPLE_TEXTURE2D_X(_CameraDepthTexture, sampler_CameraDepthTexture, samplePositionVP).r;
    return offsetDepth;
}

float SobelEdge(float3 positionWS, float width)
{
    float edgeX = 0;
    float edgeY = 0;

    float3 positionVS = TransformWorldToView(positionWS);

    UNITY_UNROLL
    for (int x = -1; x <= 1; x++)
    {
        UNITY_UNROLL
        for (int y = -1; y <= 1; y++)
        {
            float2 offset = float2(x,y) * width;
            float depth = SampleOffsetDepth(positionVS, offset);
            depth = LinearEyeDepth(depth, _ZBufferParams);
            
            float intensity = depth;
            edgeX += intensity * sobelX[x + 1][y + 1];
            edgeY += intensity * sobelY[x + 1][y + 1];
        }
    }
    
    float edgeStrength = length(float2(edgeX, edgeY));
    return edgeStrength;
}

float4 RimLightFilter(float4 currentCol, float4 rimCol, float3 positionWS, float width, float threshold)
{
    float edge = SobelEdge(positionWS, width);
    // return currentCol + edge * rimCol;
    float rim = step(threshold, edge);
    // return currentCol + rim * rimCol;
    float3 overlayCol = Overlay(currentCol.rgb, rimCol.rgb);
    float3 result = lerp(currentCol.rgb, overlayCol, rim);
    return float4(result, currentCol.a);
}
