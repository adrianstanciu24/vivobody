#include <metal_stdlib>
using namespace metal;

static float speckle(float2 p) {
    float3 q = fract(p.xyx * float3(.1031, .1030, .0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

static float paper(float2 p) {
    float2 cell = floor(p);
    float2 t = smoothstep(0., 1., fract(p));
    return mix(mix(speckle(cell), speckle(cell + float2(1, 0)), t.x),
               mix(speckle(cell + float2(0, 1)), speckle(cell + 1), t.x), t.y) - .5;
}

static half4 impression(float2 position, float2 size, float4 seed, float4 history, float4 upper, float3 lower) {
    float2 p = (position / size - .5) * 2.;
    float2 edge = p * float2(1.52 + .13 * p.y, 1.05);
    float radius = length(edge);
    if (radius > 1.08) return half4(0);

    float2 tissue = p + seed.xy * 17.;
    float tooth = paper(tissue * 66.);
    float pressure = paper(tissue * 6.);
    float grit = speckle(floor(p * 580.) + history.w * 200.);
    float rim = radius + pressure * .08 + tooth * .055 + (grit - .5) * .055;

    // Bend the ridge field, not the outside of the impression. The two triples
    // are chest/back/shoulders and legs/arms/core shares of lifetime sets.
    float2 center = (seed.xy - .5) * float2(.34, .46);
    float2 q = p - center;
    float hand = seed.z < .5 ? -1. : 1.;
    q.x += (.13 + upper.x * .21) * q.y * sin(4. * q.y + seed.w * 6.28);
    q.x += (.17 * upper.y - .10 * lower.y) * q.y + .12 * upper.z * sin(3. * q.y);
    q.y += (.18 + lower.x * .32) * q.x * q.x + lower.z * .08 * cos(5. * q.x);
    float curl = exp(-5. * dot(q, q));
    float twist = hand * curl * (.5 + 2.4 * seed.w);
    float2 v = float2(cos(twist), sin(twist));
    float2 core = float2(dot(q, v), dot(q, float2(-v.y, v.x)));
    core.y *= 1. - (.18 + .32 * seed.y + .12 * lower.y) * curl;
    float distance = length(core);
    // Smoothly flatten the lower loops into the transverse ridges at the base.
    float arch = q.y + .42 * q.x * q.x + .16 * smoothstep(.10, .68, q.y);
    float field = mix(distance, arch, smoothstep(-.14, .12, arch - distance));
    float phase = field * (25. + 20. * upper.w + 3. * seed.x);
    phase += hand * atan2(core.y, core.x) / 6.2831853;
    phase += .42 * paper(tissue * 10.) + .18 * tooth;
    float ridge = abs(fract(phase) - .5);
    float dryness = paper(tissue * 32.) + .56 * tooth;
    float ink = 1. - smoothstep(.18, .32, ridge + .09 * (grit - .5) + .11 * tooth);
    ink *= smoothstep(-.52, -.19, dryness - .05 + .36 * history.y);
    ink *= 1. - smoothstep(.82, 1.025, rim);
    // The front starts at the core and slides to the middle of the print as it
    // widens, so ink that has appeared never retreats and the last step covers it all.
    float front = length(edge - center * float2(1.52, 1.05) * (1. - history.x));
    front += pressure * .22 + tooth * .10 + (grit - .5) * .10;
    float reach = mix(.24, 1.24, history.x);
    float inked = history.x > 0. ? 1. - smoothstep(reach - .07, reach + .07, front) : 0.;
    ink *= mix(.20, 1., inked);
    float heat = exp(-(6. - 3. * history.z) * dot(p + .24, p + .24)) + .42 * pressure;
    float3 pigment = float3(1., .29 + (.12 + .46 * history.z) * heat, .018 + .10 * history.z * heat);
    float intensity = clamp(.94 + .66 * (grit - .5) + .57 * pressure + .44 * tooth, .12, 1.25);
    return half4(half3(saturate(pigment * intensity) * ink), half(ink));
}

[[ stitchable ]] half4 trainingImpression(float2 position, half4 color, float2 size,
                                         float4 seed, float4 history, float4 upper, float3 lower) {
    return impression(position, size, seed, history, upper, lower) * color.a;
}

// Widgets cannot run shaders, so the app draws the same print once into an image.
struct ImpressionInput {
    float4 seed;
    float4 history;
    float4 upper;
    float4 lower;
};

kernel void trainingImpressionImage(texture2d<half, access::write> image [[ texture(0) ]],
                                    constant ImpressionInput &input [[ buffer(0) ]],
                                    uint2 pixel [[ thread_position_in_grid ]]) {
    float2 size = float2(image.get_width(), image.get_height());
    image.write(impression(float2(pixel) + .5, size, input.seed, input.history, input.upper, input.lower.xyz), pixel);
}
