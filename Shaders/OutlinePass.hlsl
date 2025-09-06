#ifndef SIMPLE_TOON_OUTLINE_PASS_INCLUDED
#define SIMPLE_TOON_OUTLINE_PASS_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

float _OutlineWidth;
half4 _OutlineColor;

// TEXTURE2D(_CameraColorTexture); // TODO: カスタム名に変更
// SAMPLER(sampler_CameraColorTexture);

struct appdata
{
    float4 positionOS : POSITION;
    float3 normalOS : NORMAL;
    float4 tangentOS : TANGENT;
    float4 bakedNormal : COLOR;
};

struct v2f
{
    float4 positionCS : SV_POSITION;
};

v2f vert(appdata i)
{
    v2f o;

    /*
    // 頂点カラーからタンジェント空間の法線を復元
    float3 tangentNormal;
    tangentNormal.x = i.bakedNormal.r * 2.0 - 1.0;
    tangentNormal.y = i.bakedNormal.g * 2.0 - 1.0;
    tangentNormal.z = sqrt(1.0 - saturate(tangentNormal.x * tangentNormal.x + tangentNormal.y * tangentNormal.y));

    // ワールド空間のTBN基底を取得(実質的なTBN行列)
    VertexNormalInputs vertexNormalInputs = GetVertexNormalInputs(i.normalOS, i.tangentOS);

    // タンジェント空間からワールド空間に直接変換(これは明示的にTBN行列を宣言してオブジェクト空間に変換してからTransformObjectToWorldNormalするのと等価)
    float3 normalWS = normalize(
        tangentNormal.x * vertexNormalInputs.tangentWS +
        tangentNormal.y * vertexNormalInputs.bitangentWS +
        tangentNormal.z * vertexNormalInputs.normalWS
        ); // なぜかタンジェント空間のままの方が綺麗に出る...？たまたま...？
    */

    // Memo: なぜか焼き込んだスムーズ法線で綺麗にアウトラインが出ないので一旦通常の背面法で処理
    i.positionOS.xyz += i.normalOS * _OutlineWidth * 0.00001;
    VertexPositionInputs positionInputs = GetVertexPositionInputs(i.positionOS.xyz);
    o.positionCS = positionInputs.positionCS;
    
    // これもしかしてlightmapで太さ調整する？
    return o;
}

float4 frag(v2f _): SV_Target
{
    float4 col = _OutlineColor;
    // SAMPLE_TEXTURE2D(_CameraColorTexture, sampler_CameraColorTexture, i.uv);
    return col;
}

#endif