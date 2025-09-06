Shader "Custom/SimpleToon"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Albedo (RGB)", 2D) = "white" {}
        
        [Header(Lightmap)]
        [NoScaleOffset] _Lightmap( "Lightmap" , 2d) = "white"{}
        
        [Header(RampMap)]
        [NoScaleOffset] _RampCool("RampCool", 2d) = "white"{}
        [NoScaleOffset] _RampWarm("RampWarm", 2d) = "white"{}
        
        [Header(IndirectLight)]
        _IndirectIntensity("SH Strength", Range(0, 1)) = 0.4
        
        [Header(Shadow)]
        _ShadowSmooth("ShadowSmooth", Float) = 0.1
        
        [Header(OuterShadow)]
        _OuterShadowOffset("OuterShadowOffset", Float) = 0.1
        _OuterShadowSmooth("OuterShadowSmooth", Float) = 0.04 // 内側の陰影よりハードに
        
        [Header(RimLight)]
        _RimColor ("RimColor", Color) = (1, 1, 1, 1)
        _RimWidth ("RimWidth", Float) = 0.001
        _RimThreshold ("RimThreshold", Range(0, 10)) = 1
        
        [Header(Outine)]
        _OutlineColor ("OutlineColor", Color) = (0, 0, 0, 1)
        _OutlineWidth ("OutlineWidth", Float) = 0.7
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" }
        LOD 100

        Pass
        {
            Tags { "LightMode" = "UniversalForward" }
            
            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            
            #include "IndirectLight.hlsl"
            #include "RampGrading.hlsl"
            #include "RimLight.hlsl"

            // Use shader model 3.0 target, to get nicer looking lighting
            #pragma target 3.0

            struct appdata // attributesでも良さげ
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct v2f // varyingsでも良さげ
            {
                float4 position : SV_POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
            };

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex); // 自動生成されるらしいけどriderの警告抑制と念のため

            TEXTURE2D(_Lightmap);
            SAMPLER(sampler_Lightmap);

            float _IndirectIntensity;

            float _ShadowSmooth;

            float _OuterShadowOffset;
            float _OuterShadowSmooth;

            float4 _RimColor;
            float _RimWidth;
            float _RimThreshold;

            v2f vert (appdata i)
            {
                v2f o;
                o.position = TransformObjectToHClip(i.vertex.xyz); // GetVertexPositionInputs()で一連の座標変換の結果を一括取得することも可能
                o.normal = normalize(TransformObjectToWorldNormal(i.normal)); // パフォーマンスを優先し頂点シェーダで正規化
                o.uv = i.uv;
                o.positionWS = TransformObjectToWorld(i.vertex);
                return o;
            }

            float4 frag (v2f i) : SV_Target
            {
                float4 baseColor = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv);
                float4 lightmap = SAMPLE_TEXTURE2D(_Lightmap, sampler_Lightmap, i.uv);
                
                Light mainLight = GetMainLight();
                float halfLambert = saturate(dot(mainLight.direction.xyz, i.normal) * 0.5f + 0.5f); // mainLight.directionはライトに向かう方向

                float4 result = baseColor;

                // 間接光
                result = IndirectLightFilter(result, i.normal, _IndirectIntensity);

                // Rampシェーディング
                float4 shadowColor = baseColor * float4(0.4, 0.2, 0.2, 1); // RampColor(i.uv, mainLight)
                // float4 outerShadowColor = HsvCorrection(shadowColor, 0.01, 0.2, 0.1);
                // result = RampGradingFilter(result, outerShadowColor, halfLambert, 1 - lightmap.g + _OuterShadowOffset, _OuterShadowSmooth);
                result = RampGradingFilter(result, shadowColor, halfLambert, 1 - lightmap.g, _ShadowSmooth);

                // リムライト
                float rimWidth = _RimWidth * halfLambert;
                result = RimLightFilter(result, _RimColor, i.positionWS, rimWidth, _RimThreshold);
                
                return result;
            }
            ENDHLSL
        }

        Pass
        {
            Name "Outline"
            Tags { "LightMode" = "Outline" }
            
            Cull Front
            ZWrite On
            
            HLSLPROGRAM
            
            #pragma vertex vert
            #pragma fragment frag

            #include "OutlinePass.hlsl"
            ENDHLSL
        }
        
        // ZPrepass(Forward RenderingではDrawDepthNormalsPrepass)用のパスが未定義の場合それだけURP/Litのパスで代替してくれるというわけでもないので深度値を使うなら明示的な定義が必要
        // 深度値だけを必要とする状況でも"DepthOnly"ではZPrepassで処理されない(恐らくこのLightModeは限定的な用途に当てられている)ので"DepthNormalsOnly"を指定する(これが仕様変更の結果なのか元々そうだったかは不明)
        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormals" } // ドキュメント的には"DepthNormalsOnly"っぽい？けどこれで認識されるしこのプロジェクトのURP/Litは"DepthNormals"になってる
            // そもそもURP 17(Unity 6)ではLightModeタグも一新されてるみたいだからどのみち後々対応が必要そうではある(今は互換性で成立してる？)

            ZWrite On
            Cull Back

            HLSLPROGRAM
            #pragma target 2.0
            #pragma vertex DepthNormalsVertex
            #pragma fragment DepthNormalsFragment
            
            #include "Packages/com.unity.render-pipelines.universal/Shaders/LitDepthNormalsPass.hlsl"
            ENDHLSL
        }
    }
}
