#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// ضوء ثابت في الغرفة، والوثيقة هي التي تميل مع الهاتف

static float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
static float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + float2(1, 0)), f.x), mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), f.x), f.y);
}
static float3 spectrum(float t) { return pow(0.5 + 0.5 * cos(6.28318 * (fract(t) + float3(0.0, 0.33, 0.67))), float3(0.8)); }
static float3 metalHue(float t) { return mix(spectrum(t), float3(1.0, 0.90, 0.55), 0.22); }

/// الغلاف: الذهب معدن يعكس، والجلد يلين تحت الضوء
[[ stitchable ]] half4 foilCover(float2 pos, half4 color, float4 box, float2 tilt) {
    if (color.a < 0.01h) return color;
    float3 c = float3(color.rgb);
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw, q = float2(uv.x * asp, uv.y);
    float gold = smoothstep(0.34, 0.62, c.r);
    float d = dot(q - float2(asp * 0.5, 0.5), normalize(float2(1.0, 0.55))) - dot(tilt, normalize(float2(1.0, 0.8))) * 1.5;
    float grain = noise(q * 420.0) * 0.5 + noise(q * 170.0) * 0.5;
    float wide = exp(-d * d * 5.0), core = exp(-d * d * 42.0);
    float second = exp(-(d + 0.95) * (d + 0.95) * 16.0) + exp(-(d - 0.95) * (d - 0.95) * 16.0);
    float3 metal = mix(float3(0.60, 0.42, 0.17), float3(1.0, 0.83, 0.47), clamp(0.42 + wide * 0.62 + second * 0.45, 0.0, 1.0)) * clamp(c.r * 1.06, 0.0, 1.0);
    metal = mix(metal, float3(1.0, 0.97, 0.86), clamp(core * 0.92 + second * 0.22, 0.0, 1.0) * (0.72 + 0.28 * grain));
    metal += (spectrum(d * 1.3 + 0.12) - 0.5) * 0.10 * wide;
    float3 skin = c + float3(0.10, 0.17, 0.12) * wide * (0.55 + 0.45 * grain) + float3(0.10, 0.12, 0.09) * core * (0.4 + 0.6 * grain);
    return half4(half3(clamp(mix(skin, metal, gold), 0.0, 1.0)), color.a);
}

/// صفحة البيانات: غشاء شفاف فيه رسم من خزنة، لا يظهر إلا من زاوية. القنوات: الوردة والدوائر، النجوم، الاسم
[[ stitchable ]] half4 foilPage(float2 pos, half4 color, float4 box, float2 tilt, texture2d<half> art) {
    if (color.a < 0.01h) return color;
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float3 c = float3(color.rgb);
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw, q = float2(uv.x * asp, uv.y);
    float3 foil = float3(art.sample(s, uv).rgb);

    float rough = noise(q * 7.0) * 0.55 + noise(q * 23.0) * 0.30 + noise(q * 90.0) * 0.15;
    float d = dot(q - float2(asp * 0.5, 0.5), normalize(float2(1.0, -0.45))) - dot(tilt, normalize(float2(1.0, -0.7))) * 1.7 + (rough - 0.5) * 0.20;
    float sheen = exp(-d * d * 6.0), hot = exp(-d * d * 70.0);
    float3 film = mix(float3(0.94, 0.95, 0.95), float3(1.0, 0.96, 0.80), sheen) + (spectrum(d * 0.9 + 0.30) - 0.5) * 0.07 * sheen;
    c = mix(c, film, sheen * 0.32 + hot * 0.30 * (0.45 + rough * 0.55));

    // كل طبقة تضيء في زاوية، ولونها يدور مع الميل
    float a = tilt.x + tilt.y * 0.7, bit = hash(floor(q * 46.0));
    float2 r = q - float2(asp * 0.70, 0.45);
    float ring = length(r), way = atan2(r.y, r.x) / 6.28318;
    float w1 = pow(0.5 + 0.5 * cos(6.28318 * (a * 1.15 + way + ring * 0.35)), 3.0);
    float w2 = pow(0.5 + 0.5 * cos(6.28318 * (a * 1.6 - way * 2.0 + 0.30 + bit * 0.16)), 4.0);
    float w3 = pow(0.5 + 0.5 * cos(6.28318 * (a * 1.35 + way * 2.0 + 0.62)), 4.0);
    c = mix(c, mix(metalHue(a * 1.2 + way * 2.0 + ring * 0.8 + 0.10), float3(1.0), 0.22), foil.r * w1 * 0.58);
    c = mix(c, mix(metalHue(a * 2.0 + way + bit * 0.30 + 0.12), float3(1.0), 0.06), foil.g * w2 * 0.86);
    c = mix(c, mix(metalHue(a * 1.6 - way * 2.0 + 0.45), float3(1.0), 0.14), foil.b * w3 * 0.70);
    c -= foil.r * 0.014 + (foil.g + foil.b) * 0.018;
    // الحبر يبقى حبرًا: اللمعة تمر فوق الورق، والحروف والأرقام تُقرأ من كل زاوية
    float3 page = float3(color.rgb);
    float ink = 1.0 - smoothstep(0.28, 0.66, dot(page, float3(0.299, 0.587, 0.114)));
    c = mix(c, page, ink * 0.68);
    return half4(half3(clamp(c, 0.0, 1.0)), color.a);
}
