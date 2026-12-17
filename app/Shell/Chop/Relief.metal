#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float reliefHeight(texture2d<half> map, float2 uv, float fromAlpha) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    half4 texel = map.sample(s, uv);
    float alpha = float(texel.a);
    float light = alpha > 0.001 ? dot(float3(texel.rgb) / alpha, float3(0.299, 0.587, 0.114)) : 0.0;
    return mix(light * alpha, alpha, fromAlpha);
}

static float reliefSoft(texture2d<half> map, float2 uv, float2 step, float fromAlpha) {
    float sum = reliefHeight(map, uv, fromAlpha) * 2.0;
    sum += reliefHeight(map, uv + float2(step.x, 0), fromAlpha) + reliefHeight(map, uv - float2(step.x, 0), fromAlpha);
    sum += reliefHeight(map, uv + float2(0, step.y), fromAlpha) + reliefHeight(map, uv - float2(0, step.y), fromAlpha);
    return sum / 6.0;
}

[[ stitchable ]] half4 relief(float2 position, half4 color, float2 size, float2 tilt, float depth, float ink, float fromAlpha,
                              float fromNormal, texture2d<half> map) {
    float2 uv = position / size;
    if (fromNormal > 0.5) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        half4 texel = map.sample(s, uv);
        float cover = float(texel.a);
        float3 turn = cover > 0.001 ? float3(texel.rgb) / cover * 2.0 - 1.0 : float3(0.0, 0.0, 1.0);
        float3 normal = normalize(float3(turn.x * depth * cover, -turn.y * depth * cover, max(turn.z, 0.05)));
        float3 lamp = normalize(float3(-0.45 - tilt.x * 0.9, -0.65 - tilt.y * 0.9, 0.75));
        float lit = dot(normal, lamp) - lamp.z;
        float alpha = float(color.a);
        float3 rgb = float3(color.rgb);
        rgb = lit > 0.0 ? mix(rgb, float3(alpha), clamp(lit * 1.3, 0.0, 0.85)) : rgb * (1.0 + clamp(lit * 1.5, -0.7, 0.0));
        return half4(half3(rgb), color.a);
    }
    float2 step = float2(1.0 / 120.0);
    float2 reach = step * 2.0;
    float left = reliefSoft(map, uv - float2(reach.x, 0), step, fromAlpha);
    float right = reliefSoft(map, uv + float2(reach.x, 0), step, fromAlpha);
    float up = reliefSoft(map, uv - float2(0, reach.y), step, fromAlpha);
    float down = reliefSoft(map, uv + float2(0, reach.y), step, fromAlpha);
    float here = reliefSoft(map, uv, step, fromAlpha);
    float2 slope = float2(right - left, down - up) * depth * 2.4;
    float3 normal = normalize(float3(-slope.x, -slope.y, 1.0));
    float3 lamp = normalize(float3(-0.45 - tilt.x * 0.9, -0.65 - tilt.y * 0.9, 0.75));
    float lit = dot(normal, lamp) - lamp.z;
    float alpha = float(color.a);
    float3 rgb = float3(color.rgb);
    rgb = mix(rgb, rgb * 0.45, here * ink);
    rgb = lit > 0.0 ? mix(rgb, float3(alpha), clamp(lit * 1.3, 0.0, 0.85)) : rgb * (1.0 + clamp(lit * 1.5, -0.7, 0.0));
    return half4(half3(rgb), color.a);
}
