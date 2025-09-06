float KajiyaKay(float3 T, float3 L, float3 V, float shininess) {
    float3 H = normalize(L + V); // 射線と視線のハーフベクトル
    float TdotH = dot(T, H);
    float sinTH = sqrt(1.0 - TdotH * TdotH);
    return pow(sinTH, shininess);
}

float4 AnisoHairHighlightFilter(float4 currentCol, float4 specCol, float threshold, float smooth, float3 T, float3 L, float3 V, float shininess = 3)
{
    float t = smoothstep(threshold, threshold + smooth, KajiyaKay(T, L, V, shininess));
    return lerp(currentCol, specCol, t);
}