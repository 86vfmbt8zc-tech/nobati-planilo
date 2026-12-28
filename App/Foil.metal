#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// ضوء ثابت في الغرفة، والوثيقة هي التي تميل مع الهاتف.
// ما بين السهمين يعمل هنا وفي معاينة المتصفح (Design/foil): الدوائر والخطوط مرسومة بالحساب، فتبقى حادة وهي تدور.
// الصورة التي معها (FoilArt): الأحمر خريطة البلد، والأخضر أشكاله الأربعة، والأزرق اسمه

#define fn static
#define ART texture2d<half> art
#define TAP(p) float3(art.sample(foilTap, p).rgb)
constexpr sampler foilTap(filter::linear, address::clamp_to_edge);

// >>>
fn float hash(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
fn float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + float2(1.0, 0.0)), f.x), mix(hash(i + float2(0.0, 1.0)), hash(i + float2(1.0, 1.0)), f.x), f.y);
}
fn float3 spectrum(float t) { return pow(0.5 + 0.5 * cos(6.28318 * (fract(t) + float3(0.0, 0.33, 0.67))), float3(0.8)); }
/// لون اللمعة: طيف كامل يميل إلى لوني البلد
fn float3 foilHue(float t, float3 one, float3 two) {
    float3 c = mix(spectrum(t), mix(one, two, smoothstep(0.25, 0.75, abs(fract(t * 0.5) * 2.0 - 1.0))), 0.52);
    return clamp(mix(float3(dot(c, float3(0.30, 0.59, 0.11))), c, 1.35), 0.0, 1.0) * 0.96;
}

/// خط رفيع من عائلة خطوط: phase موضع النقطة بينها، وslope سرعة تغيّره
fn float rule(float phase, float slope, float wide, float px) {
    float d = abs(fract(phase) - 0.5) / max(slope, 1e-4);
    return (1.0 - smoothstep(wide, wide + px * 1.2, d)) * clamp(1.4 - slope * px, 0.0, 1.0);
}
/// وردة من خطوط متداخلة: كل خط يتأرجح بين دائرتين
fn float rosette(float r, float th, float low, float high, float petals, float lines, float turn, float wide, float px) {
    float mid = (low + high) * 0.5, amp = (high - low) * 0.5, c = (r - mid) / amp;
    if (abs(c) >= 1.0) return 0.0;
    float lean = acos(c), sharp = 1.0 / (amp * sqrt(max(1.0 - c * c, 0.02)));
    float slope = lines / 6.28318 * length(float2(sharp, petals / max(r, 0.01)));
    float a = rule(lines / 6.28318 * (petals * th + lean) + turn, slope, wide, px);
    float b = rule(lines / 6.28318 * (petals * th - lean) - turn, slope, wide, px);
    return max(a, b);
}
/// أحد الأشكال الأربعة، ومكانه بين -1 و1
fn float shape(ART, float2 p, float which) {
    if (max(abs(p.x), abs(p.y)) >= 1.0) return 0.0;
    float2 cell = float2(fmod(which, 2.0), floor(which * 0.5));
    return TAP((cell + p * 0.5 + 0.5) * 0.5).y;
}
/// قطعة تنقلب مثل عملة: وجهها شكل، وظهرها شكل آخر. x: مقدار الشكل، y: مقدار مواجهتها لك
fn float2 coin(ART, float2 p, float phase, float front, float back) {
    float c = cos(6.28318 * phase), w = max(abs(c), 0.10);
    return float2(shape(art, float2(p.x / w, p.y), c > 0.0 ? front : back) * smoothstep(0.04, 0.26, abs(c)), abs(c));
}

struct Film { float3 color; float mask; };
fn Film lay(Film f, float3 color, float k) { f.color = mix(f.color, color, k); f.mask = f.mask + k * (1.0 - f.mask); return f; }

/// الرسم كله فوق الوثيقة. at: المكان بوحدة ارتفاع الرسم من مركزه، turn: زاوية النظر بالدورات، px: حجم البكسل
fn Film foilArt(ART, float2 at, float turn, float px, float3 one, float3 two) {
    Film f; f.color = float3(1.0); f.mask = 0.0;
    float r = length(at), th = atan2(at.y, at.x), way = th / 6.28318;
    float glint = 0.5 + 0.5 * cos(6.28318 * (turn * 1.3 + way));          // نور يدور حول المركز
    float back = 0.5 + 0.5 * cos(6.28318 * (turn * 0.9 - way * 2.0 + 0.3));

    // تموّجات تخرج من المركز وتعبر الصفحة
    if (r > 0.455) {
        float w = 0.0075 * sin(th * 24.0 + r * 30.0), p = (r + w) * 52.0 - turn * 2.0;
        float k = rule(p, 52.0, 0.0011, px) * (1.0 - smoothstep(0.46, 1.10, r));
        f = lay(f, foilHue(turn + way * 2.0 + r, one, two), k * (0.10 + 0.42 * pow(back, 2.0)));
        // أشكال صغيرة متفرقة، يمر عليها النور صفًا بعد صف
        float2 g = at / 0.150 + float2(0.0, turn * 0.6);
        g.x += 0.5 * fmod(abs(floor(g.y)), 2.0);
        float2 id = floor(g), q = (fract(g) - 0.5) / 0.17;
        float on = pow(0.5 + 0.5 * cos(6.28318 * (turn * 1.1 + id.x * 0.13 + id.y * 0.21)), 5.0);
        float2 s = coin(art, q, turn * 0.9 + id.x * 0.17 + id.y * 0.31, 2.0, 3.0);
        f = lay(f, foilHue(turn * 1.6 + id.x * 0.2, one, two), s.x * on * 0.80 * smoothstep(0.47, 0.52, r));
    }
    // حلقة الأشكال: كبير وصغير، كل واحد ينقلب في دوره
    if (r > 0.330 && r < 0.450) {
        float n = 16.0, u = way * n + turn * 2.2, a = (fract(u) - 0.5) * 6.28318 / n, id = floor(u) - n * floor(floor(u) / n);
        float big = fmod(abs(id), 2.0) < 0.5 ? 1.0 : 0.0, size = mix(0.023, 0.049, big);
        float2 q = float2(sin(a) * r, 0.391 - cos(a) * r) / size;
        float2 s = coin(art, q, turn * 0.85 + id / n * 1.5, big > 0.5 ? 0.0 : 2.0, big > 0.5 ? 1.0 : 3.0);
        f = lay(f, mix(foilHue(turn * 1.5 + id * 0.11 + q.y * 0.10, one, two), float3(1.0), pow(s.y, 14.0) * 0.45), s.x * (0.46 + 0.50 * s.y * mix(glint, 1.0, 0.5)));
    }
    // الاسم في دائرة تدور عكسها
    if (abs(r - 0.313) < 0.026) {
        float u = fract(way * 4.0 - turn * 0.55), v = (0.339 - r) / 0.052;
        float k = TAP(float2(u, v * 0.125)).z;
        f = lay(f, mix(foilHue(turn * 1.2 + way * 2.0 + 0.4, one, two), float3(1.0), 0.10), k * (0.50 + 0.42 * back));
    }
    // دوائر رفيعة تتسع
    if (r > 0.255 && r < 0.287) {
        float k = rule(r * 150.0 - turn * 3.0, 150.0, 0.0010, px) * smoothstep(0.255, 0.259, r) * (1.0 - smoothstep(0.283, 0.287, r));
        f = lay(f, foilHue(turn + way * 2.0, one, two), k * (0.26 + 0.56 * glint));
    }
    // الوردة، وتتفتّح مع الميل
    if (r > 0.135 && r < 0.252) {
        float open = 0.5 + 0.5 * sin(6.28318 * turn * 0.5);
        float k = rosette(r, th + turn * 0.7, 0.142 + 0.014 * open, 0.250, 12.0, 9.0, turn * 0.8, 0.0010, px);
        k = max(k, 0.8 * rosette(r, th - turn * 0.9, 0.150, 0.215 + 0.020 * (1.0 - open), 9.0, 7.0, -turn * 0.6, 0.0009, px));
        f = lay(f, foilHue(turn * 1.1 + way * 2.0 + r * 3.0, one, two), k * (0.30 + 0.52 * mix(glint, back, 0.4)));
    }
    // الوسط: خريطة البلد، وظهرها شكله الأول
    if (r < 0.140) {
        float c = cos(6.28318 * turn * 0.42), w = max(abs(c), 0.08);
        float2 q = float2(at.x / w, at.y) / 0.128;
        float silk = 0.5 + 0.5 * sin((at.x * 0.8 + at.y) * 330.0 + turn * 30.0);
        float k = 0.0;
        if (max(abs(q.x), abs(q.y)) < 1.0) k = c > 0.0 ? TAP(q * 0.5 + 0.5).x * (0.62 + 0.38 * silk) : shape(art, q * 1.12, 0.0);
        f = lay(f, mix(foilHue(turn * 1.3 + at.y * 2.5 + at.x, one, two), float3(1.0), pow(abs(c), 18.0) * 0.35), k * smoothstep(0.05, 0.30, abs(c)) * (0.36 + 0.42 * abs(c)));
    }
    return f;
}
// <<<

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

/// مكان النقطة في الرسم مهما كان مقاس الوثيقة: يملأ البطاقات، ويجلس أسفل الورقة الطويلة كختمها. z: صفر خارج الرسم
static float3 artSpace(float2 uv, float asp) {
    const float A = 1250.0 / 880.0;
    if (asp >= A) return float3(uv.x, (uv.y - 0.5) * (A / asp) + 0.5, 1.0);
    if (asp >= 1.0) return float3((uv.x - 0.5) * (asp / A) + 0.5, uv.y, 1.0);
    float tall = asp / A, y = (uv.y - (1.0 - tall)) / tall;
    return float3(uv.x, clamp(y, 0.0, 1.0), smoothstep(0.0, 0.10, y));
}

static float2 fromHeart(float2 spot) { return (spot - float2(0.70, 0.45)) * float2(1250.0 / 880.0, 1.0); }
/// حجم نقطة الشاشة بوحدة الرسم
static float pixel(float2 size, float asp, float scale) { return 1.0 / (scale * (asp >= 1.0 && asp < 1250.0 / 880.0 ? size.y : size.x * 880.0 / 1250.0)); }

/// صفحة البيانات: غشاء شفاف فيه أشكال بلدها، تدور وتنقلب مع الميل. turn: دورة تضيفها الحركة وحدها
[[ stitchable ]] half4 foilPage(float2 pos, half4 color, float4 box, float2 tilt, float turn, float scale, float3 one, float3 two, texture2d<half> art) {
    if (color.a < 0.01h) return color;
    float3 page = float3(color.rgb), c = page;
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw, q = float2(uv.x * asp, uv.y);
    float rough = noise(q * 7.0) * 0.55 + noise(q * 23.0) * 0.30 + noise(q * 90.0) * 0.15;
    float d = dot(q - float2(asp * 0.5, 0.5), normalize(float2(1.0, -0.45))) - dot(tilt, normalize(float2(1.0, -0.7))) * 1.7 + (rough - 0.5) * 0.20;
    float sheen = exp(-d * d * 6.0), hot = exp(-d * d * 70.0);
    float3 film = mix(float3(0.94, 0.95, 0.95), float3(1.0, 0.96, 0.80), sheen) + (spectrum(d * 0.9 + 0.30) - 0.5) * 0.07 * sheen;
    c = mix(c, film, sheen * 0.32 + hot * 0.30 * (0.45 + rough * 0.55));

    float3 spot = artSpace(uv, asp);
    if (spot.z > 0.0) {
        Film f = foilArt(art, fromHeart(spot.xy), tilt.x + tilt.y * 0.7 + turn, pixel(box.zw, asp, scale), one, two);
        float calm = 0.24 + 0.34 * exp(-d * d * 9.0);       // خفيفة كعلامة مائية، وتقوى حيث يمر الضوء وحده
        c = mix(c, f.color, f.mask * spot.z * calm);
    }
    // الحبر يبقى حبرًا: اللمعة تمر فوق الورق، والحروف والأرقام تُقرأ من كل زاوية
    float ink = 1.0 - smoothstep(0.28, 0.66, dot(page, float3(0.299, 0.587, 0.114)));
    c = mix(c, page, ink * 0.92);
    return half4(half3(clamp(c, 0.0, 1.0)), color.a);
}

/// بقية الأغلفة: طبقة ضوء وحدها فوق لون الوثيقة وتحت الكتابة. lines: صفر للأغلفة المصوّرة والتذاكر، فلا رسم فوق رسمها
[[ stitchable ]] half4 foilGlow(float2 pos, half4 color, float4 box, float2 tilt, float lines, float scale, float3 one, float3 two, texture2d<half> art) {
    if (color.a < 0.01h) return color;
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw, q = float2(uv.x * asp, uv.y);
    float d = dot(q - float2(asp * 0.5, 0.5), normalize(float2(1.0, 0.55))) - dot(tilt, normalize(float2(1.0, 0.8))) * 1.5;
    float grain = noise(q * 420.0) * 0.5 + noise(q * 170.0) * 0.5;
    float wide = exp(-d * d * 5.0), core = exp(-d * d * 42.0);
    float a0 = wide * 0.13 * (0.6 + 0.4 * grain) + core * 0.17 * (0.45 + 0.55 * grain);
    float3 lit = mix(float3(1.0, 0.97, 0.88), spectrum(d * 1.3 + 0.12), 0.24);
    float4 o = float4(lit * a0, a0);
    if (lines > 0.0) {
        float3 spot = artSpace(uv, asp);
        float2 at = fromHeart(spot.xy);
        // الاسم فوق والصاحب تحت: الرسم يخفت خلفهما. وفي الوسط رمز النوع، فلا خريطة تحته
        float calm = mix(0.22, 1.0, smoothstep(0.12, 0.36, uv.y)) * (1.0 - 0.55 * smoothstep(0.70, 0.84, uv.y));
        if (spot.z > 0.0 && length(at) > 0.140) {
            Film f = foilArt(art, at, tilt.x + tilt.y * 0.7, pixel(box.zw, asp, scale), one, two);
            float k = clamp(f.mask * spot.z * lines * calm * 0.80, 0.0, 1.0);
            o = o * (1.0 - k) + float4(mix(f.color, float3(1.0, 0.94, 0.78), 0.18) * k, k);
        }
    }
    return half4(clamp(o, 0.0, 1.0));
}
