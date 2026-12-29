#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// ضوء ثابت في الغرفة، والوثيقة هي التي تميل مع الهاتف.
// ما بين السهمين يعمل هنا وفي معاينة المتصفح (Design/foil): الدوائر والخطوط مرسومة بالحساب، فتبقى حادة وهي تدور.
// الصورة التي معها (FoilArt): الأحمر رمز البلد كبيرًا، والأخضر أشكاله الأربعة، والأزرق اسمه

#define fn static
#define ART texture2d<half> art
#define TAP(p) float3(art.sample(foilTap, p).rgb)
constexpr sampler foilTap(filter::linear, address::clamp_to_edge);

// >>>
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
    return f;
}

/// ألوان الصفحة: أخضر فذهبي فلون البلد فأزرق، وكل ميل يأتي بلون
fn float3 inkHue(float t, float3 one, float3 two) {
    t = fract(t) * 4.0;
    float3 a = float3(0.05, 0.46, 0.38), b = mix(float3(0.80, 0.60, 0.16), two * 0.80, 0.25), c = mix(float3(0.80, 0.24, 0.40), one * 0.92, 0.88), d = float3(0.24, 0.36, 0.66);
    float k = fract(t); k = k * k * (3.0 - 2.0 * k);
    return t < 1.0 ? mix(a, b, k) : t < 2.0 ? mix(b, c, k) : t < 3.0 ? mix(c, d, k) : mix(d, a, k);
}
/// شريط من خطوط شعرية يلتفّ حول نفسه ويعبر الصفحة
fn float ribbon(float2 at, float phase, float k, float amp, float wide, float px) {
    float x = at.x + 1.0, a = 3.14159 * x + 6.28318 * phase;
    float w = wide * (0.62 + 0.38 * sin(6.28318 * (x + phase * 1.7 + 0.2))), u = (at.y - 0.03 - amp * sin(a)) / w;
    if (abs(u) > 1.0) return 0.0;
    float slope = k / w * length(float2(1.0, amp * 3.14159 * cos(a)));
    return rule(u * k + 0.5, slope, 0.00042, px);
}
/// صفحة الوثيقة: رمز البلد محفورًا بخطوط رقيقة، حوله «نسخة رقمية» ودوائر، ومن جانبيه شرائط.
/// ساكن في مكانه كالمطبوع، ولونه وحده يتبدّل مع الميل. رسم خزنة، لا نقل عن علامة أمان رسمية
fn Film pageArt(ART, float2 at, float lean, float px, float3 one, float3 two) {
    Film f; f.color = float3(1.0); f.mask = 0.0;
    float r = length(at), k = 0.0;
    float away = at.x * 0.9 + at.y * 0.45 + 0.12 - lean * 1.9, light = 0.40 + 0.60 * exp(-away * away * 7.0);
    float3 hue = inkHue(at.x * 0.42 + at.y * 0.22 + 0.12 + lean * 1.5, one, two);
    if (r > 0.338) {
        k = 0.66 * max(ribbon(at, 0.02, 17.0, 0.17, 0.17, px), ribbon(at, 0.36, 17.0, 0.15, 0.15, px));
    } else if (r > 0.255) {
        float ring = min(min(abs(r - 0.258), abs(r - 0.264)), min(abs(r - 0.329), abs(r - 0.335)));
        k = 0.80 * (1.0 - smoothstep(0.0005, 0.0005 + px * 1.2, ring));
        float v = (0.3205 - r) / 0.048, u = fract(atan2(at.y, at.x) / 6.28318 * 5.0 + 0.1);
        if (v > 0.0 && v < 1.0) k = max(k, 0.85 * TAP(float2(u, v * 0.125)).z);
    } else {
        float2 q = at / 0.480 + 0.5;
        if (min(min(q.x, q.y), min(1.0 - q.x, 1.0 - q.y)) > 0.01) {
            float e = 0.004, m = TAP(q).x;
            float2 g = float2(TAP(q + float2(e, 0.0)).x - TAP(q - float2(e, 0.0)).x, TAP(q + float2(0.0, e)).x - TAP(q - float2(0.0, e)).x);
            float steep = length(g), d = abs(m - 0.5) / max(steep, 1e-3) * e * 2.0 * 0.480;
            float rim = smoothstep(0.10, 0.30, steep) * (1.0 - smoothstep(0.0009, 0.0009 + px * 1.3, d));
            float cut = rule((at.y + 0.035 * sin(at.x * 10.05)) * 78.0, 82.0, 0.00052, px) * smoothstep(0.45, 0.55, m);
            k = max(rim, cut * 0.92);
        }
    }
    f.color = hue;
    f.mask = k * light;
    return f;
}
// <<<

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

/// صفحة البيانات: رمز بلدها بخطوط رقيقة يتبدّل لونها مع الميل. turn: لمحة ضوء تعبرها عند الفتح
[[ stitchable ]] half4 foilPage(float2 pos, half4 color, float4 box, float2 tilt, float turn, float scale, float3 one, float3 two, texture2d<half> art) {
    if (color.a < 0.01h) return color;
    float3 page = float3(color.rgb);
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw;
    float3 spot = artSpace(uv, asp);
    if (spot.z <= 0.0) return color;
    Film f = pageArt(art, fromHeart(spot.xy), tilt.x + tilt.y * 0.7 + turn, pixel(box.zw, asp, scale), one, two);
    // صورتك على اليسار تبقى صافية، والحبر يبقى حبرًا
    float clear = smoothstep(0.30, 0.42, spot.x), ink = 1.0 - smoothstep(0.28, 0.66, dot(page, float3(0.299, 0.587, 0.114)));
    float3 c = mix(page, f.color, f.mask * spot.z * clear * (1.0 - ink * 0.95));
    return half4(half3(clamp(c, 0.0, 1.0)), color.a);
}

/// وردة البلد على الأغلفة: رسم وحده بلا ضوء، فوق لون الوثيقة وتحت الكتابة
[[ stitchable ]] half4 foilSeal(float2 pos, half4 color, float4 box, float2 tilt, float scale, float3 one, float3 two, texture2d<half> art) {
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw;
    float3 spot = artSpace(uv, asp);
    float2 at = fromHeart(spot.xy);
    // في الوسط رمز النوع، فلا خريطة تحته
    if (color.a < 0.01h || spot.z <= 0.0 || length(at) <= 0.140) return half4(0.0h);
    // الاسم فوق والصاحب تحت: الرسم يخفت خلفهما
    float calm = mix(0.22, 1.0, smoothstep(0.12, 0.36, uv.y)) * (1.0 - 0.55 * smoothstep(0.70, 0.84, uv.y));
    Film f = foilArt(art, at, tilt.x + tilt.y * 0.7, pixel(box.zw, asp, scale), one, two);
    float k = clamp(f.mask * spot.z * calm * 0.80, 0.0, 1.0);
    return half4(half3(mix(f.color, float3(1.0, 0.94, 0.78), 0.18) * k), half(k));
}
