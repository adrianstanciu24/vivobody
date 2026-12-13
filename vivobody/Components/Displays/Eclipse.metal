#include <metal_stdlib>
using namespace metal;

[[ stitchable ]] half4 eclipse(float2 position, half4 color, float2 size, float angle, float phase, float light, float zoom) {
    float scale = min(size.x / 402.f, size.y / 485.f);
    float2 point = (position - size * .5f) / scale + float2(0, 20.5f);
    // Invert the slight inward displacement before looking up the nearest cell.
    float compression = .13f * pow(saturate(1.f - length(point) / 176.f), 2.f);
    float2 cell = round(point / ((1.f - compression) * 5.45f)) * 5.45f;
    float distance = length(cell) / 176.f;
    if (distance > 1.005f) return half4(0);
    float v = length(cell + float2(sin(angle)*24.f + 22.f*sin(phase), 44.f+21.f*sin(phase*.8f)));
    float wave = .5f + .5f*cos(.052f*v - phase*1.5f + .98f*sin(.022f*cell.x+.015f*cell.y+phase));
    float energy = saturate(.43f-.25f*cell.y/156.f+.34f*wave+.21f*cos(v*.018f+phase)+.17f*sin(.023f*cell.x-.01f*cell.y+phase));
    float radius = clamp((1.f-distance)*15.f,.22f,1.f)*(.32f+2.15f*energy)*(1.f-.18f*zoom);
    float2 center = cell*(1.f-.13f*(1.f-distance)*(1.f-distance));
    float coverage = saturate(.5f+(radius-length(point-center))*scale*2.5f);
    float alpha = coverage * (light ? .33f+.52f*energy : .24f+.72f*energy);
    float3 ink = light ? float3(217, 58+energy*28, 8) : float3(255, 44+energy*65, 16);
    return half4(float4(ink / 255.f, 1.f) * alpha);
}
