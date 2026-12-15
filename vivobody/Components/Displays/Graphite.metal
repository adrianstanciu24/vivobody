#include <metal_stdlib>
using namespace metal;

[[ stitchable ]] half4 graphite(float2 position, half4 color, float2 size, float pixelScale) {
    float2 uv = position / max(size, float2(1));
    float2 offset = (uv - float2(.39, .40)) * float2(1.4, 2.25);
    float light = exp(-1.85 * dot(offset, offset));
    float grain = fract(52.982 * fract(dot(floor(position * pixelScale), float2(.06711056, .00583715)))) - .5;
    float3 smoke = float3(.117, .117, .127) + float3(.348, .337, .33) * light + grain * .036;
    float fade = 1.0 - smoothstep(.60, .96, uv.y);
    return half4(half3(smoke * fade), half(fade));
}
