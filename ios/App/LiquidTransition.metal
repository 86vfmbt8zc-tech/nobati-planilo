#include <metal_stdlib>
using namespace metal;

// انتقال سائل بين صورتين (الصفحة القديمة والجديدة)
// منقول من شيدر LiquidDrag (React Bits): حافة منحنية، عدسة تكسر الصورة،
// فصل ألوان RGB، ولمعة زجاجية. لا يستعمل أي صورة خارجية.

struct LiquidUniforms {
    float progress;
    float velocity;
    float pointerY;
    float flip;
    float distortion;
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

static float liquidBell(float x) {
    return exp(-x * x);
}

// عيّنة من صفحة واحدة مع إزاحة المنظر (parallax) وفصل الألوان
static float3 liquidSlide(texture2d<float> tex, sampler smp, float2 p,
                          float offset, float split, float flip) {
    float2 q = p;
    q.x += offset * 0.26f;
    float2 a = q - float2(split, 0.0f);
    float2 b = q + float2(split, 0.0f);
    if (flip > 0.5f) {
        q.x = 1.0f - q.x;
        a.x = 1.0f - a.x;
        b.x = 1.0f - b.x;
    }
    float r = tex.sample(smp, a).r;
    float g = tex.sample(smp, q).g;
    float bl = tex.sample(smp, b).b;
    return float3(r, g, bl);
}

fragment float4 liquidFragment(LiquidVertexOut in [[stage_in]],
                               texture2d<float> texA [[texture(0)]],
                               texture2d<float> texB [[texture(1)]],
                               sampler smp [[sampler(0)]],
                               constant LiquidUniforms &u [[buffer(0)]]) {
    float2 uv = in.uv;
    if (u.flip > 0.5f) {
        uv.x = 1.0f - uv.x;
    }

    float progress = u.progress;
    float amount = smoothstep(0.0f, 0.10f, min(progress, 1.0f - progress));
    float speed = clamp(u.velocity, -3.0f, 3.0f);
    float y = uv.y - u.pointerY;
    float bow = liquidBell(y * 3.45f);
    float curl = cos(uv.y * 6.28f - 0.45f) * 0.017f;
    float edge = 1.125f - 1.25f * progress
               + amount * (curl + 0.035f * speed - 0.185f * tanh(speed * 0.62f) * bow);
    float d = uv.x - edge;
    float w = 1.0f + 0.08f * sin(uv.y * 5.4f - progress * 4.0f) - 0.16f * bow;
    float x = d / w;
    float lens = liquidBell(x * (14.0f + 2.0f * bow));
    float band = liquidBell(x * 6.2f);

    float2 p = uv;
    p.x += (x * 0.62f * lens - 0.004f * sin(x * 48.0f) * band + 0.012f * speed * band)
           * amount * u.distortion;
    p.y += (y * 0.023f * lens + 0.013f * sin(uv.y * 7.5f + x * 21.0f) * band)
           * amount * u.distortion;

    float split = (0.0028f * lens + 0.0008f * band) * u.dispersion * amount;
    float mixEdge = smoothstep(-0.014f, 0.014f, d);

    float3 colorA = liquidSlide(texA, smp, p, progress, split, u.flip);
    float3 colorB = liquidSlide(texB, smp, p, progress - 1.0f, split, u.flip);
    float3 color = mix(colorA, colorB, float3(mixEdge));

    float ridge = x + 0.023f * cos(uv.y * 6.28f) + 0.008f + 0.008f * sin(uv.y * 14.0f);
    float glint = smoothstep(-1.25f, 1.25f, speed);
    float gleam = 0.19f * liquidBell(ridge * 63.0f) + 0.095f * liquidBell(ridge * 34.0f);
    gleam += mix(0.23f, 0.035f, glint) * liquidBell((ridge + 0.083f) * 90.0f);
    gleam += mix(0.052f, 0.223f, glint) * liquidBell((ridge - 0.134f) * 92.0f);
    gleam += 0.075f * liquidBell((ridge - 0.207f) * 52.0f)
           + 0.061f * liquidBell((ridge + 0.174f) * 44.0f);
    color += amount * u.shine * (gleam * (1.0f - color * 0.62f)
                                 + 0.13f * band * (0.53f - color));

    return float4(saturate(color), 1.0f);
}
