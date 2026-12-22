#include <metal_stdlib>
using namespace metal;

// انتقال «القطرة»: الصفحة القديمة تتفتح منها قطرة زجاج من الزر اللي ضغطته.
// داخل القطرة الطبقة شفافة: الصفحة الجديدة هي الصفحة الحقيقية الحيّة تحتها،
// فما نصوروهاش أصلا وما فماش توقف قبل الحركة.

struct LiquidUniforms {
    float progress;
    float originX;     // مكان الضغطة داخل الصفحة (0...1)
    float originY;
    float aspect;      // الطول / العرض
    float blur;        // قداش تحركت القطرة في هذا الإطار (ضبابية الحركة)
    float lens;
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

// الناتج مضروب في الشفافية (premultiplied): داخل القطرة شفاف، والصفحة الحقيقية تبان من تحت
fragment float4 liquidFragment(LiquidVertexOut in [[stage_in]],
                               texture2d<float> texA [[texture(0)]],
                               sampler smp [[sampler(0)]],
                               constant LiquidUniforms &u [[buffer(0)]]) {
    float2 uv = in.uv;
    float p = u.progress;
    if (p <= 0.0f) { return float4(texA.sample(smp, uv).rgb, 1.0f); }

    float2 o = float2(u.originX, u.originY);
    float2 k = float2(1.0f, u.aspect);          // نخلي القطرة مدوّرة مش بيضاوية
    float2 v = (uv - o) * k;
    float dist = length(v);
    float2 dir = v / max(dist, 0.0001f);

    // أبعد ركن: القطرة لازم تغطيه في الآخر
    float2 far = max(o, 1.0f - o) * k;
    float reach = length(far) + 0.16f;
    float live = smoothstep(0.0f, 0.05f, p) * (1.0f - smoothstep(0.86f, 1.0f, p));

    float ang = atan2(dir.y, dir.x);
    float wave = (0.012f * sin(ang * 4.0f + p * 6.0f) + 0.006f * sin(ang * 7.0f - p * 8.0f))
               * live * smoothstep(0.0f, 0.35f, p);
    float d = dist - (p * reach + wave);        // سالب = داخل القطرة

    // نعومة الحافة تتبع سرعتها (ضبابية حركة): العين تشوف حركة متصلة مش قفزات
    float soft = clamp(u.blur * reach * 0.35f, 0.0022f, 0.030f);
    float inside = smoothstep(-soft, soft, -d);
    float outside = 1.0f - inside;

    // الصفحة القديمة: دفعة خفيفة قدّام الحافة، وتخفت، وظل ناعم تحت القطرة
    float dp = max(d, 0.0f);
    float push = exp(-dp * dp / 0.0030f);
    float2 n = dir / k;
    float3 a = texA.sample(smp, o + (uv - o) * (1.0f + 0.02f * p) + n * push * 0.014f * u.lens * live).rgb;
    a *= 1.0f - 0.28f * p - 0.22f * exp(-dp / 0.055f) * live;

    // داخل القطرة: سماكة الزجاج عند الحافة (ظل خفيف) ولمعة وحدة رفيعة، أقوى من جهة الضوء
    float rim = saturate(1.0f + d / 0.10f) * step(d, 0.0f);
    float shade = rim * rim * rim * 0.16f * live;
    float2 light = normalize(float2(-0.45f, -0.90f));
    float facing = dot(dir, light);
    float lit = 0.30f + 0.70f * pow(max(facing, 0.0f), 2.0f) + 0.35f * pow(max(-facing, 0.0f), 3.0f);
    float w = 0.0040f + soft * 0.3f;
    float line = exp(-pow((d + w) / w, 2.0f)) * (0.40f + 0.60f * 0.0040f / w);
    float shine = (line * 0.70f + rim * rim * 0.06f) * lit * u.shine * live;

    float alpha = saturate(outside + inside * shade + shine * 0.30f);
    float3 rgb = a * outside + shine;
    return float4(min(rgb, float3(1.0f)), alpha);
}
