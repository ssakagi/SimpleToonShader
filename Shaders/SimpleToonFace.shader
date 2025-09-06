Shader "Custom/SimpleToonFace"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Albedo (RGB)", 2D) = "white" {}
        
        [Header(SdfFaceLightmap)]
        _SdfTex ("SDF", 2D) = "white" {}
        
        [Header(RampMap)]
        [NoScaleOffset] _RampCool("RampCool", 2d) = "white"{}
        [NoScaleOffset] _RampWarm("RampWarm", 2d) = "white"{}
        
        [Header(IndirectLight)]
        _IndirectIntensity("SH Strength", Range(0, 1)) = 0.4
        
        [Header(Shadow)]
        _ShadowSmooth("ShadowSmooth", Float) = 0.05
        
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
            // #include "RampGrading.hlsl"
            #include "FaceShadow.hlsl"
            // #include "RimLight.hlsl"

            // Use shader model 3.0 target, to get nicer looking lighting
            #pragma target 3.0

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                
            };

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);

            float _IndirectIntensity;

            float _ShadowSmooth;

            /*
            float4 _RimColor;
            float _RimWidth;
            float _RimThreshold;
            */

            v2f vert (appdata i)
            {
                v2f o;
                o.pos = TransformObjectToHClip(i.vertex.xyz);
                o.normal = normalize(TransformObjectToWorldNormal(i.normal));
                o.uv = i.uv;
                return o;
            }

            float4 frag (v2f i) : SV_Target // TODO: Emissionの実装
            {
                float4 baseColor = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv);
                
                Light mainLight = GetMainLight();
                
                float4 result = baseColor;

                // 間接光
                result = IndirectLightFilter(result, i.normal, _IndirectIntensity);

                // SDFシェーディング
                float4 rampColor = baseColor * float4(0.4, 0.2, 0.2, 1); // RampColor(i.uv, mainLight);
                result = SdfFaceShadowFilter(result, rampColor, i.uv, mainLight, _ShadowSmooth);

                return result;
            }
            ENDHLSL
        }

/*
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
*/
        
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

