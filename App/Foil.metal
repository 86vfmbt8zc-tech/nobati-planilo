#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// ضوء ثابت في الغرفة، والوثيقة هي التي تميل مع الهاتف.
// ما بين السهمين يعمل هنا وفي معاينة المتصفح (Design/foil): الدوائر والخطوط مرسومة بالحساب، فتبقى حادة وهي تدور.
// الصورة التي معها (FoilArt): الأحمر خريطة البلد، والأخضر أشكاله الأربعة، والأزرق «نسخة رقمية»

#define fn static
#define ART texture2d<half> art
// نصفها الأيسر الأشكال، ونصفها الأيمن علم البلد بألوانه
#define TAP(p) float3(art.sample(foilTap, float2(clamp((p).x, 0.002, 0.998) * 0.5, (p).y)).rgb)
#define FLAG(p) float3(art.sample(foilTap, float2(clamp((p).x, 0.002, 0.998) * 0.5 + 0.5, (p).y)).rgb)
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
/// شريط من خطوط شعرية يلتفّ حول نفسه ويعبر الصفحة عند ارتفاع y
fn float ribbon(float2 p, float y, float phase, float k, float amp, float wide, float px) {
    float a = 3.14159 * p.x * 1.4 + 6.28318 * phase;
    float w = wide * (0.60 + 0.40 * sin(6.28318 * (p.x * 1.15 + phase * 1.7))), u = (p.y - y - amp * sin(a)) / w;
    if (abs(u) > 1.0) return 0.0;
    return rule(u * k + 0.5, k / w * length(float2(1.0, amp * 4.4 * cos(a))), 0.00085, px);
}
/// رسم محفور: حافة رفيعة، وفي داخلها خطوط. which: صفر إلى ثلاثة أشكال البلد، وأربعة خريطته. half: نصف ضلعه، lean: ميل خطوطه
fn float inked(ART, float2 p, float which) { return which > 3.5 ? TAP(p * 0.5 + 0.5).x : shape(art, p, which); }
fn float engraved(ART, float2 d, float size, float which, float way, float dense, float px) {
    float2 q = d / size;
    if (max(abs(q.x), abs(q.y)) > 0.97) return 0.0;
    float e = which > 3.5 ? 0.008 : 0.016, m = inked(art, q, which);
    float2 g = float2(inked(art, q + float2(e, 0.0), which) - inked(art, q - float2(e, 0.0), which), inked(art, q + float2(0.0, e), which) - inked(art, q - float2(0.0, e), which));
    float steep = length(g), away = abs(m - 0.5) / max(steep, 1e-3) * e * 2.0 * size;
    float rim = smoothstep(0.10, 0.30, steep) * (1.0 - smoothstep(0.0016, 0.0016 + px * 1.3, away));
    float along = d.x * cos(way) + d.y * sin(way), over = d.y * cos(way) - d.x * sin(way);
    float cut = rule((over + 0.018 * sin(along * 20.0)) * dense, dense * 1.05, 0.00095, px), full = smoothstep(0.45, 0.55, m);
    return max(rim, full * max(cut * 0.90, 0.20));
}
/// كل موضع يلمع في زاويته، فإذا مالت الوثيقة انتقل الضوء من واحد إلى آخر
fn float glow(float lean, float turnOf) { float c = 0.5 + 0.5 * cos(6.28318 * (lean * 1.55 - turnOf)); return 0.46 + 0.54 * c * c; }

/// صفحة الوثيقة: رسوم صغيرة مختلفة موزّعة في أماكن، لكل واحد لونه وزاويته. p: المكان من أعلى اليسار بوحدة ارتفاعها.
/// رسم خزنة وترتيبها، لا نقل عن علامات أمان رسمية، وفيه «نسخة رقمية»
fn Film pageArt(ART, float2 p, float lean, float px, float3 one, float3 two, float flagged) {
    Film f; f.color = float3(1.0); f.mask = 0.0;
    float drift = lean * 1.5;
    // شريطان: أعلى الصفحة وأسفلها
    float k = max(ribbon(p, 0.095, 0.10, 9.0, 0.022, 0.050, px), ribbon(p, 0.095, 0.60, 9.0, 0.022, 0.050, px));
    f = lay(f, inkHue(p.x * 0.55 + drift, one, two), k * 0.75 * glow(lean, 0.10 + p.x * 0.30));
    k = max(ribbon(p, 0.885, 0.30, 11.0, 0.030, 0.065, px), ribbon(p, 0.885, 0.80, 11.0, 0.030, 0.065, px));
    f = lay(f, inkHue(p.x * 0.55 + 0.5 - drift, one, two), k * 0.70 * glow(lean, 0.75 - p.x * 0.30));
    // أقواس تخرج من الزاوية
    float2 c = p - float2(1.42, 0.60);
    float r = length(c);
    if (r < 0.34) f = lay(f, inkHue(r * 1.6 + drift + 0.3, one, two), rule(r * 52.0, 52.0, 0.00090, px) * smoothstep(0.34, 0.20, r) * 0.80 * glow(lean, 0.55 + r));
    // خريطة البلد في الوسط
    f = lay(f, inkHue(p.y * 0.5 + drift + 0.55, one, two), engraved(art, p - float2(0.70, 0.47), 0.240, 4.0, 0.0, 52.0, px) * 0.85 * glow(lean, 0.0));
    // علم البلد في دائرة، حولها «نسخة رقمية»
    c = p - float2(1.085, 0.375);
    r = length(c);
    if (r < 0.215) {
        float3 hue = inkHue(c.x * 0.9 + c.y * 0.5 + drift, one, two);
        float ring = min(abs(r - 0.156), abs(r - 0.206)), v = (0.1995 - r) / 0.037, u = fract(atan2(c.y, c.x) / 6.28318 * 4.0 + 0.1);
        k = 0.85 * (1.0 - smoothstep(0.0013, 0.0013 + px * 1.2, ring));
        if (v > 0.0 && v < 1.0) k = max(k, 0.85 * TAP(float2(u, v * 0.125)).z);
        // شفاف كله، خطوط ملوّنة بلا تعبئة: هلال تونس ونجمتها للتونسية، وعلم كل بلد بألوانه لوثائقه
        if (flagged < 0.5) k = max(k, engraved(art, c, 0.145, 0.0, 0.5, 70.0, px));
        f = lay(f, hue, k * glow(lean, 0.30));
        if (flagged > 0.5 && r < 0.150) {
            float2 q = c / 0.300 + 0.5;
            float e = 0.0055;
            float3 flag = FLAG(q);
            float seam = length(FLAG(q + float2(e, 0.0)) - FLAG(q - float2(e, 0.0))) + length(FLAG(q + float2(0.0, e)) - FLAG(q - float2(0.0, e)));
            float pale = smoothstep(0.80, 0.95, min(flag.x, min(flag.y, flag.z)));       // الأبيض يبقى ورقًا
            float cut = rule((c.y * 0.88 - c.x * 0.48 + 0.018 * sin((c.x + c.y) * 18.0)) * 72.0, 75.0, 0.0012, px) * (1.0 - pale);
            f = lay(f, mix(flag, hue, 0.22), max(cut, 0.16 * (1.0 - pale)) * glow(lean, 0.30));
            f = lay(f, hue * 0.9, smoothstep(0.35, 0.80, seam) * 0.85 * glow(lean, 0.30));
        }
    }
    // أشكال البلد الأخرى، كل واحد في ركن وبمقاس
    f = lay(f, inkHue(p.x + drift + 0.70, one, two), engraved(art, p - float2(0.560, 0.190), 0.085, 1.0, -0.6, 88.0, px) * glow(lean, 0.62));
    f = lay(f, inkHue(p.y + drift + 0.15, one, two), engraved(art, p - float2(1.330, 0.140), 0.076, 1.0, 0.9, 92.0, px) * glow(lean, 0.88));
    f = lay(f, inkHue(p.y - drift + 0.40, one, two), engraved(art, p - float2(1.285, 0.720), 0.125, 2.0, 0.3, 72.0, px) * glow(lean, 0.46));
    f = lay(f, inkHue(p.x - drift + 0.85, one, two), engraved(art, p - float2(0.940, 0.735), 0.105, 3.0, -0.3, 82.0, px) * glow(lean, 0.18));
    f = lay(f, inkHue(p.x + drift + 0.45, one, two), engraved(art, p - float2(0.520, 0.780), 0.080, 0.0, 0.2, 90.0, px) * glow(lean, 0.78));
    // سطر دقيق يتموّج بين الرسوم
    float y = p.y - 0.640 - 0.012 * sin(p.x * 9.0);
    if (abs(y) < 0.011 && p.x < 1.17) f = lay(f, inkHue(p.x * 0.8 + drift + 0.25, one, two), TAP(float2(fract(p.x * 5.6), (y / 0.022 + 0.5) * 0.125)).z * 0.95 * glow(lean, 0.40 + p.x * 0.4));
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

/// صفحة البيانات: رسوم بلدها موزّعة عليها، تلمع واحدًا بعد واحد مع الميل. turn: لمحة ضوء تعبرها عند الفتح
[[ stitchable ]] half4 foilPage(float2 pos, half4 color, float4 box, float2 tilt, float turn, float scale, float3 one, float3 two, float flagged, texture2d<half> art) {
    if (color.a < 0.01h) return color;
    float3 page = float3(color.rgb);
    float asp = box.z / max(box.w, 1.0);
    float2 uv = (pos - box.xy) / box.zw;
    float3 spot = artSpace(uv, asp);
    if (spot.z <= 0.0) return color;
    Film f = pageArt(art, spot.xy * float2(1250.0 / 880.0, 1.0), tilt.x + tilt.y * 0.7 + turn, pixel(box.zw, asp, scale), one, two, flagged);
    // صورتك على اليسار تبقى صافية، والحبر يبقى حبرًا
    float clear = smoothstep(0.29, 0.36, spot.x), ink = 1.0 - smoothstep(0.28, 0.66, dot(page, float3(0.299, 0.587, 0.114)));
    float3 c = mix(page, f.color * 0.88, f.mask * spot.z * clear * (1.0 - ink * 0.95));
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

// ختم الوثائق. خريطته (Design/seal): الأحمر والأخضر اتجاه السطح، والأزرق ما برز من الذهب، والشفافية حدّه المسنّن
#define COIN texture2d<half> relief
#define MAP(p) float4(relief.sample(foilTap, p, level(0.0)))
/// ختم الوثائق: قطعة ذهب بارزة لها سماكة، تميل مع الهاتف، ونورها ثابت في الغرفة
/// ذهب يعكس غرفة: سقف مضيء، ونافذة على الجانب، وأرض داكنة
fn float3 roomGold(float3 r) {
    float up = -r.y, side = r.x * 0.8 + r.y * 0.35;
    float v = 0.30 + 0.42 * smoothstep(-0.35, 0.75, up) + 0.52 * smoothstep(0.24, 0.02, abs(side - 0.30)) + 0.26 * smoothstep(0.20, 0.0, abs(side + 0.42)) - 0.26 * smoothstep(0.0, 0.7, -up);
    float3 dark = float3(0.30, 0.15, 0.03), mid = float3(0.86, 0.62, 0.24), lit = float3(1.0, 0.95, 0.78);
    return v < 0.5 ? mix(dark, mid, clamp(v * 2.0, 0.0, 1.0)) : mix(mid, lit, clamp(v * 2.0 - 1.0, 0.0, 1.0));
}
/// at: من ‎-1 إلى 1 على الشاشة. lean: ميل القطعة. px: حجم النقطة. الناتج مضروب في شفافيته
fn float4 sealCoin(COIN, float2 at, float2 lean, float px) {
    // القطعة أصغر من مكانها، فيبقى لسماكتها ودورانها متسع
    float2 a = clamp(lean, -0.62, 0.62);
    float2 c = cos(a), s = sin(a);
    float3 n0 = float3(s.x * c.y, s.y, c.x * c.y);
    float thick = 0.085;
    float4 sum = float4(0.0);
    for (int i = 9; i >= 0; i--) {
        float d = thick * (float(i) / 9.0 - 0.5);
        float2 q = at / 0.90 + n0.xy * d;
        // من الشاشة إلى وجه القطعة، والبعيد أصغر
        float depth = -(q.x * n0.x + q.y * n0.y) / n0.z;
        q *= 1.0 - depth * 0.16;
        float2 f = float2(q.x / c.x, (q.y + q.x * s.x / c.x * s.y) / c.y);
        if (max(abs(f.x), abs(f.y)) > 1.0) continue;
        float4 m = MAP(f * 0.5 + 0.5);
        if (m.w < 0.02) continue;
        float3 col;
        float th = atan2(f.y, f.x), r = length(f);
        if (i > 0) {
            float3 e = normalize(float3(cos(th), sin(th), 0.25));
            col = roomGold(reflect(float3(0.0, 0.0, -1.0), e)) * (0.42 + 0.35 * step(0.5, fract(th * 56.0 / 6.28318)));
        } else {
            float2 g = (m.xy - 0.502) * 2.0;
            float3 n = normalize(float3(g * 0.86, 0.62));
            // اتجاه السطح بعد أن مالت القطعة
            n = normalize(float3(n.x * c.x + n.z * s.x, n.y * c.y + n.z * s.y, n.z * c.x * c.y - n.x * s.x - n.y * s.y));
            float3 ref = reflect(float3(0.0, 0.0, -1.0), n);
            float3 gold = roomGold(ref);
            // الأرضية رقاقة هولوغرام: ألوانها تدور حول المركز وتتبدّل مع الميل
            float way = th / 6.28318, t = lean.x * 1.5 + lean.y * 1.1;
            float3 film = spectrum(way * 2.0 + t + r * 0.55);
            float ray = pow(0.5 + 0.5 * cos(6.28318 * (way * 2.0 - t * 1.6)), 2.2), fine = 0.86 + 0.14 * cos(r * 190.0) * clamp(1.0 - px * 60.0, 0.0, 1.0);
            float3 foil = mix(float3(0.03, 0.24, 0.18), mix(float3(dot(film, float3(0.33))), film, 0.80), 0.06 + 0.60 * ray) * fine + 0.22 * pow(clamp(ref.z * 0.5 + 0.5 - abs(ref.x - 0.2), 0.0, 1.0), 6.0);
            // والذهب نفسه يأخذ لمحة منها
            gold = mix(gold, gold * (0.55 + 0.9 * film), 0.15);
            col = mix(foil, gold, smoothstep(0.12, 0.62, m.z));
        }
        float k = smoothstep(0.02, 0.98, m.w);
        sum = float4(mix(sum.xyz, clamp(col, 0.0, 1.0), k), k + sum.w * (1.0 - k));
    }
    return float4(sum.xyz * sum.w, sum.w);
}

[[ stitchable ]] half4 foilCoin(float2 pos, half4 color, float4 box, float2 lean, float scale, texture2d<half> relief) {
    return half4(sealCoin(relief, ((pos - box.xy) / box.zw - 0.5) * 2.0, lean, 2.0 / max(box.z * scale, 1.0)));
}
