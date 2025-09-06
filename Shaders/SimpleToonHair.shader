Shader "Custom/SimpleToonHair"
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
        _OuterShadowSmooth("OuterShadowSmooth", Float) = 0.04
        
        [Header(Highlight)]
        _HighlightSmooth("HighlightSmooth", Float) = 0.02
        
        [Header(RimLight)]
        _RimColor ("RimColor", Color) = (1, 1, 1, 1)
        _RimWidth ("RimWidth", Float) = 0.001
        _RimThreshold ("RimThreshold", Range(0, 10)) = 1
        
        [Header(OutLine)]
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
            #include "HairHighlight.hlsl"
            #include "RimLight.hlsl"

            // Use shader model 3.0 target, to get nicer looking lighting
            #pragma target 3.0

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 position : SV_POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
            };

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);

            TEXTURE2D(_Lightmap);
            SAMPLER(sampler_Lightmap);

            float _IndirectIntensity;

            float _ShadowSmooth;

            float _HighlightSmooth;

            float _OuterShadowOffset;
            float _OuterShadowSmooth;

            float4 _RimColor;
            float _RimWidth;
            float _RimThreshold;

            v2f vert (appdata i)
            {
                v2f o;
                o.position = TransformObjectToHClip(i.vertex.xyz);
                o.normal = normalize(TransformObjectToWorldNormal(i.normal));
                o.tangent.xyz = normalize(TransformObjectToWorldDir(i.tangent.xyz));
                o.uv = i.uv;
                o.positionWS = TransformObjectToWorld(i.vertex.xyz);
                return o;
            }

            float4 frag (v2f i) : SV_Target
            {
                float4 baseColor = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv);
                float4 lightmap = SAMPLE_TEXTURE2D(_Lightmap, sampler_Lightmap, i.uv);
                
                Light mainLight = GetMainLight();
                float halfLambert = saturate(dot(mainLight.direction.xyz, i.normal) * 0.5f + 0.5f);

                float4 result = baseColor;

                // 間接光
                result = IndirectLightFilter(result, i.normal, _IndirectIntensity);

                // Rampシェーディング
                float4 shadowColor = baseColor * float4(0.4, 0.2, 0.2, 1); // RampColor(i.uv, mainLight)
                float4 outerShadowColor = HsvCorrection(shadowColor, 0.01, 0.2, 0.1);
                result = RampGradingFilter(result, outerShadowColor, halfLambert, 1 - lightmap.g + _OuterShadowOffset, _OuterShadowSmooth);
                result = RampGradingFilter(result, shadowColor, halfLambert, 1 - lightmap.g, _ShadowSmooth);

                // 異方性ハイライト
                float3 viewDir = GetWorldSpaceViewDir(i.positionWS);
                result = AnisoHairHighlightFilter(result, float4(0.6, 0.2, 0.2, 1), 1 - lightmap.b, _HighlightSmooth, i.tangent.xyz, mainLight.direction, viewDir);
                result = AnisoHairHighlightFilter(result, baseColor, 1 - lightmap.b + 0.1, _HighlightSmooth, i.tangent.xyz, mainLight.direction, viewDir);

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
        
        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormals" }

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
