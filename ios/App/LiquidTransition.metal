#include <metal_stdlib>
using namespace metal;

// انتقال «القطرة»: الصفحة الجديدة تتفتح كقطرة زجاج من الزر اللي ضغطته.
// حافة وحدة نظيفة تكسر الصورة شوية، ظل ناعم حولها، وبدون أشباح ولا تلطيخ للنص.

struct LiquidUniforms {
    float progress;
    float originX;     // مكان الضغطة داخل الصفحة (0...1)
    float originY;
    float aspect;      // الطول / العرض
    float lens;
    float dispersion;
    float shine;
    float pad;
};

struct LiquidVertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex LiquidVertexOut liquidVertex(uint vid [[vertex_id]]) {
    float2 p = float2(float((vid << 1) & 2u), float(vid & 2u));
    LiquidVertexOut o;
    o.position = float4(p.x * 2.0f - 1.0f, 1.0f - p.y * 2.0f, 0.0f, 1.0f);
    o.uv = p;
    return o;
}

static float3 liquidSample(texture2d<float> tex, sampler smp, float2 p, float2 split) {
    return float3(tex.sample(smp, p - split).r,
                  tex.sample(smp, p).g,
                  tex.sample(smp, p + split).b);
}

fragment float4 liquidFragment(LiquidVertexOut in [[stage_in]],
                               texture2d<float> texA [[texture(0)]],
                               texture2d<float> texB [[texture(1)]],
                               sampler smp [[sampler(0)]],
                               constant LiquidUniforms &u [[buffer(0)]]) {
    float2 uv = in.uv;
    float2 o = float2(u.originX, u.originY);
    float2 k = float2(1.0f, u.aspect);          // نخلي القطرة مدوّرة مش بيضاوية
    float2 v = (uv - o) * k;
    float dist = length(v);
    float2 dir = v / max(dist, 0.0001f);
    float ang = atan2(dir.y, dir.x);

    // أبعد ركن: القطرة لازم تغطيه في الآخر
    float2 far = max(o, 1.0f - o) * k;
    float reach = length(far) + 0.16f;
    float p = u.progress;
    float live = smoothstep(0.0f, 0.06f, p) * (1.0f - smoothstep(0.90f, 1.0f, p));

    float wave = (0.013f * sin(ang * 4.0f + p * 7.0f) + 0.007f * sin(ang * 7.0f - p * 10.0f))
               * live * smoothstep(0.0f, 0.35f, p);
    float d = dist - (p * reach + wave);        // سالب = داخل القطرة

    // داخل الحافة: زجاج محدّب يكبّر الصفحة الجديدة. خارجها: دفعة خفيفة للقديمة
    float rim = saturate(1.0f + d / 0.10f) * step(d, 0.0f);
    rim = rim * rim;
    float push = exp(-max(d, 0.0f) * max(d, 0.0f) / 0.0030f) * step(0.0f, d);
    float2 n = dir / k;

    float settle = 1.0f - 0.05f * (1.0f - p);   // الصفحة الجديدة تستقر من تكبير بسيط
    float2 pb = o + (uv - o) * settle - n * rim * 0.055f * u.lens * live;
    float2 pa = o + (uv - o) * (1.0f + 0.02f * p) + n * push * 0.012f * u.lens * live;
    float2 split = n * rim * 0.0011f * u.dispersion * live;

    float3 a = liquidSample(texA, smp, pa, float2(0.0f));
    float3 b = liquidSample(texB, smp, pb, split);

    // عمق: القديمة تخفت، وظل ناعم تحت حافة القطرة
    a *= 1.0f - 0.30f * p - 0.24f * exp(-max(d, 0.0f) / 0.055f) * live;

    // لمعة وحدة رفيعة، أقوى من جهة الضوء (فوق)
    float2 light = normalize(float2(-0.45f, -0.90f));
    float facing = dot(dir, light);
    float lit = 0.30f + 0.70f * pow(max(facing, 0.0f), 2.0f) + 0.35f * pow(max(-facing, 0.0f), 3.0f);
    float line = exp(-pow((d + 0.005f) / 0.0038f, 2.0f));
    float glow = exp(-pow(min(d, 0.0f) / 0.040f, 2.0f)) * step(d, 0.0f);
    b += (line * 0.62f + glow * 0.075f) * lit * u.shine * live;

    float inside = 1.0f - smoothstep(-0.0022f, 0.0022f, d);
    return float4(saturate(mix(a, b, inside)), 1.0f);
}
