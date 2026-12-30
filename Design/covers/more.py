# عشرة أفكار جديدة كليًا: خامات حقيقية وأشياء من الحياة. البيانات مخترعة
import math, re, sys
from new import W, H, T, N, NO, WHEN, YEAR, KIND, AMBER, txt, num, bell, lock, bars
from alt import FX, CSS, TRIO, MARK, page, rows, tex, png
def bg(n): return f'<image href="ai/c-{n}.jpg" width="{W}" height="{H}" preserveAspectRatio="none"/>'
def cut(x0, x1, y, c, o=.5, h=.8): return f'<rect x="{x0}" y="{y}" width="{x1 - x0}" height="{h}" fill="{c}" opacity="{o}"/>'
DX = '''<filter id="thread" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx=".7" dy="1.3" result="o"/><feGaussianBlur in="o" stdDeviation=".7" result="b"/><feFlood flood-color="#000" flood-opacity=".75"/><feComposite in2="b" operator="in" result="d"/><feTurbulence type="fractalNoise" baseFrequency=".9 .25" numOctaves="2" seed="4" result="n"/><feDiffuseLighting in="n" lighting-color="#fff" surfaceScale="1.6" result="l"><feDistantLight azimuth="235" elevation="55"/></feDiffuseLighting><feComposite in="SourceGraphic" in2="l" operator="arithmetic" k1="1.15" k2=".12" result="s"/><feComposite in="s" in2="SourceAlpha" operator="in" result="t"/><feMerge><feMergeNode in="d"/><feMergeNode in="t"/></feMerge></filter>
<filter id="burn" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx="0" dy=".9" result="o"/><feFlood flood-color="#ffe2c0" flood-opacity=".65"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="pearl" x="-20%" y="-20%" width="140%" height="140%"><feOffset in="SourceAlpha" dx="0" dy=".7" result="o"/><feFlood flood-color="#000" flood-opacity=".7"/><feComposite in2="o" operator="in" result="d"/><feMerge><feMergeNode in="d"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<filter id="bw" x="0" y="0" width="100%" height="100%"><feColorMatrix type="saturate" values="0"/><feComponentTransfer><feFuncR type="linear" slope="1.25" intercept="-.16"/><feFuncG type="linear" slope="1.25" intercept="-.16"/><feFuncB type="linear" slope="1.25" intercept="-.16"/></feComponentTransfer></filter>
<linearGradient id="mop" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f7fbf6"/><stop offset=".25" stop-color="#cfe9e6"/><stop offset=".45" stop-color="#f6e3ea"/><stop offset=".65" stop-color="#d6e4f5"/><stop offset=".85" stop-color="#eef6d9"/><stop offset="1" stop-color="#f3dfe9"/></linearGradient>'''

def kilim():   # الكليم القفصي
    c, x1, x0 = '#f5e7c8', 322, 42
    o = bg('kilim') + '<g filter="url(#thread)">' + txt(x1, 54, T, 27, c, 'Kufi', 400) + '</g>' + bell(x0 + 38, 50) + num(x0, 49, YEAR, 13, c, 600, 'start')
    o += cut(x0, x1, 67, '#f5e7c8', .55, 1)
    return o + rows(x1, x0, 94, TRIO, '#f2c9a0', c, '#ffd27d', 'fill="#f5e7c8" opacity=".3"', 30, 50, 15) + txt(x1, 183, MARK, 10, '#f2c9a0') + lock(x0, 183, '#f2c9a0')

def velvet():   # المخمل المطرّز
    x1, x0 = 318, 46
    o = bg('velvet') + '<g filter="url(#thread)">' + txt(W / 2, 72, T, 31, '#e3bb62', 'Kufi', 400, 'middle') + '</g>'
    o += f'<path d="M{W / 2 - 74} 88h58m32 0h58" stroke="#e3bb62" stroke-width="1.4"/><path d="M{W / 2} 82l6 6-6 6-6-6z" fill="#e3bb62" filter="url(#thread)"/>'
    o += txt(W / 2, 118, N, 18, '#fbeccb', 'Plex', 600, 'middle') + num(W / 2, 139, NO, 14, '#f0d6a2', 600, 'middle', 'letter-spacing="1.8"')
    return o + txt(W / 2, 162, WHEN, 14, AMBER, 'Plex', 600, 'middle') + txt(x1, 185, MARK, 9.5, '#e0b98f') + lock(x0, 185, '#e0b98f') + num(x0 + 18, 185, YEAR, 11, '#e0b98f', 600, 'start')

def mosaic():   # الفسيفساء
    c, x1, x0 = '#1f2b3a', 326, 38
    o = bg('mosaic') + '<rect x="28" y="33" width="306" height="162" fill="#f4ead2" opacity=".34"/>'
    o += '<g filter="url(#eng)">' + txt(x1, 63, T, 28, c, 'Kufi', 400) + '</g>' + bell(x0 + 38, 59, '#a5381f') + num(x0, 58, YEAR, 13.5, c, 700, 'start')
    o += ''.join(f'<rect x="{x0 + i * 6}" y="75" width="4.8" height="4.8" fill="{["#a5381f", "#c58a3a", "#1f2b3a", "#5d7890"][i % 4]}" opacity=".9"/>' for i in range(48))
    return o + rows(x1, x0, 104, TRIO, '#6b5c45', c, '#9c2a16', 'fill="#1f2b3a" opacity=".28"', 28, 52, 15.5) + txt(x1, 187, MARK, 9.8, '#6b5c45', 'Plex', 600) + lock(x0, 187, '#6b5c45')

def denim():   # الجينز
    c, x1, x0 = '#4a200c', 322, 40
    o = bg('denim') + '<g filter="url(#burn)">' + txt(x1, 60, T, 28, c, 'Kufi', 400) + num(x0, 55, YEAR, 13.5, c, 700, 'start') + cut(x0, x1, 71, c, .85, 1.5) + cut(x0, x1, 74.5, c, .85, .5)
    o += txt(x1, 103, N, 20, c, 'Plex', 700) + num(x1, 128, NO, 16, c, 700, 'end', 'letter-spacing="1.5"') + txt(x1, 155, WHEN, 15.5, '#8d1710', 'Plex', 700)
    o += bars(x0, 90, 104, 42, c, 9) + '</g>'
    return o + bell(x0 + 40, 56, '#8d1710') + txt(x1, 183, MARK, 10, '#7a4322', 'Plex', 600) + lock(x0, 183, '#7a4322')

def museum():   # المتحف: الوثيقة لوحة في إطارها، وبطاقة تعريف نحاسية تحتها
    x1, x0 = 320, 42
    o = bg('frame')
    o += f'<g filter="url(#sh)"><rect x="{x0}" y="56" width="126" height="84" fill="#f6f1e3"/></g><clipPath id="pc"><rect x="{x0 + 5}" y="61" width="116" height="74"/></clipPath><g clip-path="url(#pc)"><g filter="url(#dim)">{page(x0 + 3, 60, 120, 78)}</g></g>'
    o += f'<g filter="url(#sh1)"><rect x="{x0 + 27}" y="150" width="72" height="22" rx="1.5" fill="url(#gold)"/></g>' + txt(x0 + 63, 165, KIND, 10.5, '#3a2a0c', 'Plex', 700, 'middle')
    o += txt(x1, 68, T, 25, 'url(#gold)', 'Kufi', 400) + cut(184, x1, 79, '#e3c37c', .6, .8)
    o += rows(x1, 184, 101, TRIO, '#a9c2b2', '#f3ecd9', AMBER, 'fill="#e3c37c" opacity=".22"', 25, 43, 13)
    return o + txt(x1, 177, MARK, 9.2, '#a9c2b2') + lock(184, 177, '#a9c2b2', 10)

def news():   # الجريدة: وثيقتك خبر الصفحة الأولى
    c = '#1c1b19'
    o = f'<rect width="{W}" height="{H}" fill="#e6e0d1"/>' + tex('paper', .7) + '<linearGradient id="fold" x1="0" y1="0" x2="0" y2="1"><stop offset=".47" stop-color="#000" stop-opacity="0"/><stop offset=".5" stop-color="#000" stop-opacity=".10"/><stop offset=".505" stop-color="#fff" stop-opacity=".25"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></linearGradient>'
    o += txt(W - 16, 45, T, 33, c, 'Kufi', 400) + txt(16, 26, 'الأربعاء 30 ديسمبر 2026', 8.6, c, 'Plex', 600, 'end') + txt(16, 38, 'العدد 204417', 8.6, c, 'Plex', 500, 'end') + txt(16, 50, MARK, 8.6, c, 'Plex', 500, 'end')
    o += cut(16, W - 16, 57, c, 1, 2) + cut(16, W - 16, 60.6, c, 1, .6)
    o += txt(W - 16, 87, WHEN, 23, c, 'Plex', 700)
    o += txt(W - 16, 104, 'سليم بن عمر يبدأ ملف التجديد', 11.5, c, 'Plex', 600)
    x, y, w, h = 16, 68, 132, 88
    o += f'<clipPath id="nc"><rect x="{x}" y="{y}" width="{w}" height="{h}"/></clipPath><pattern id="ht" width="2.4" height="2.4" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="1.2" cy="1.2" r=".62" fill="#000" fill-opacity=".34"/></pattern><g clip-path="url(#nc)" style="isolation:isolate"><g filter="url(#bw)">{page(x - 1, y, w + 2, h + 2)}</g><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#e6d9bd" style="mix-blend-mode:multiply"/><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="url(#ht)"/></g><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="none" stroke="{c}" stroke-width=".7"/>'
    o += txt(x + w, y + h + 10, 'صورة الوثيقة، من أرشيف خزنة', 7.4, '#4b4840', 'Plex', 500)
    body = 'قالت خزنة إن الوثيقة محفوظة في هذا الهاتف وحده، ولا تُفتح إلا ببصمة وجه صاحبها. رقمها <span style="direction:ltr;unicode-bidi:isolate;font-weight:700">KZ 204 417</span>، وهي من صفحتين. ويُنتظر أن يُقدَّم طلب التجديد قبل ستين يومًا من انتهائها. أربع أوراق جاهزة من سبع، وتبقى ثلاث.'
    o += f'<foreignObject x="{x + w + 12}" y="112" width="{W - 16 - (x + w + 12)}" height="84"><div xmlns="http://www.w3.org/1999/xhtml" style="direction:rtl;columns:2;column-gap:10px;column-rule:.6px solid #1c1b1966;font:500 8.1px/1.5 Plex;color:{c};text-align:justify">{body}</div></foreignObject>'
    o += cut(16, W - 16, 200, c, 1, .6) + txt(W - 16, 215, 'الطقس: وثائقك في أمان', 8.6, c, 'Plex', 600) + txt(W / 2, 215, 'التجديد ص 2', 8.6, c, 'Plex', 500, 'middle') + num(34, 215, YEAR, 9, c, 600, 'start') + lock(16, 215.5, c, 10)
    return o + f'<rect width="{W}" height="{H}" fill="url(#fold)"/>'

def tape():   # الكاسيت
    ink = '#23262d'
    o = f'<linearGradient id="tp" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3b3f49"/><stop offset="1" stop-color="#1f2229"/></linearGradient><rect width="{W}" height="{H}" fill="url(#tp)"/>' + tex('paper', .35)
    o += f'<rect x="4.5" y="4.5" width="{W - 9}" height="{H - 9}" rx="9.5" fill="none" stroke="#fff" stroke-opacity=".14"/>'
    for x, y in ((14, 14), (W - 14, 14), (14, H - 14), (W - 14, H - 14)): o += f'<circle cx="{x}" cy="{y}" r="4" fill="#15171c"/><path d="M{x - 2.4} {y}h4.8M{x} {y - 2.4}v4.8" stroke="#6b707c" stroke-width="1"/>'
    lx, ly, lw, lh = 26, 13, W - 52, 158
    o += f'<g filter="url(#sh1)"><rect x="{lx}" y="{ly}" width="{lw}" height="{lh}" rx="6" fill="#f3ead6"/></g><clipPath id="lb"><rect x="{lx}" y="{ly}" width="{lw}" height="{lh}" rx="6"/></clipPath><g clip-path="url(#lb)" style="isolation:isolate">'
    for i, c in enumerate(('#d9472b', '#e98a2e', '#f0bf4c', '#2f8f83')): o += f'<rect x="{lx}" y="{ly + 59 + i * 14}" width="{lw}" height="14" fill="{c}"/>'
    o += f'<rect width="{W}" height="{H}" filter="url(#paper)" opacity=".5" style="mix-blend-mode:multiply"/></g>'
    x1, x0 = lx + lw - 14, lx + 14
    o += txt(x1, 43, T, 26, ink, 'Kufi', 400) + bell(x0 + 38, 39, '#c22f1c') + num(x0, 38, YEAR, 13, ink, 700, 'start') + cut(x0, x1, 51, ink, .55, .7)
    o += txt(x1, 65.5, N, 13, ink, 'Plex', 600) + num(x0, 65, NO, 12, ink, 600, 'start')
    wx, wy, ww, wh = 98, 77, 165, 46
    o += f'<rect x="{wx}" y="{wy}" width="{ww}" height="{wh}" rx="{wh / 2}" fill="#191b20" stroke="#0b0c0e" stroke-width="1.5"/><rect x="{wx + 48}" y="{wy + 9}" width="{ww - 96}" height="{wh - 18}" rx="3" fill="#0c0d10"/><clipPath id="wd"><rect x="{wx + 48}" y="{wy + 9}" width="{ww - 96}" height="{wh - 18}" rx="3"/></clipPath><g clip-path="url(#wd)"><circle cx="{wx + 24}" cy="{wy + 23}" r="47" fill="#4b2a1a"/><circle cx="{wx + 24}" cy="{wy + 23}" r="42" fill="none" stroke="#6e432c" stroke-width=".8"/><circle cx="{wx + ww - 24}" cy="{wy + 23}" r="33" fill="#4b2a1a"/><path d="M{wx + 48} {wy + 32}L{wx + 100} {wy + 9}h12L{wx + 60} {wy + 37}z" fill="#fff" opacity=".12"/></g>'
    for cx, a in ((wx + 24, 12), (wx + ww - 24, 40)):
        o += f'<circle cx="{cx}" cy="{wy + 23}" r="15.5" fill="#f3efe6"/><circle cx="{cx}" cy="{wy + 23}" r="10" fill="#191b20"/>' + ''.join(f'<rect x="{cx - 1.6}" y="{wy + 13}" width="3.2" height="5" rx=".6" fill="#f3efe6" transform="rotate({a + k * 60} {cx} {wy + 23})"/>' for k in range(6))
    o += txt(x1, 153, WHEN, 14, '#b3251a', 'Plex', 700) + txt(x0, 153, 'الوجه أ', 12, ink, 'Plex', 700, 'end')
    o += f'<path d="M84 {H}L94 184H{W - 94}L{W - 84} {H}Z" fill="#2a2d35" stroke="#0f1013" stroke-width="1"/><path d="M94 184.8H{W - 94}" stroke="#fff" stroke-opacity=".16"/>'
    for x, r in ((112, 5), (W - 112, 5)): o += f'<circle cx="{x}" cy="207" r="{r}" fill="#0d0e11" stroke="#555a66" stroke-width=".7"/>'
    return o + txt(W / 2 + 8, 210, MARK, 9.6, '#a8adb8', 'Plex', 500, 'middle') + lock(W / 2 - 52, 210.5, '#a8adb8', 10)

def board():   # لوحة المغادرة: صفائح تنقلب
    o = f'<linearGradient id="pb" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1a1b1e"/><stop offset="1" stop-color="#0c0d0f"/></linearGradient><rect width="{W}" height="{H}" fill="url(#pb)"/>' + tex('grain', .12, 'soft-light')
    def flap(x, y, w, h, body):
        m = y + h / 2
        return f'<g filter="url(#sh1)"><rect x="{x}" y="{y}" width="{w}" height="{h}" rx="3" fill="#232529"/></g><rect x="{x}" y="{y}" width="{w}" height="{h / 2}" rx="3" fill="#33363b"/><rect x="{x}" y="{m - 3}" width="{w}" height="3" fill="#33363b"/>{body}<rect x="{x}" y="{m - .4}" width="{w}" height=".8" fill="#08090a"/><rect x="{x}" y="{m + .4}" width="{w}" height=".5" fill="#fff" opacity=".10"/><rect x="{x - .4}" y="{m - 3.4}" width="1.8" height="6.8" fill="#0a0b0c"/><rect x="{x + w - 1.4}" y="{m - 3.4}" width="1.8" height="6.8" fill="#0a0b0c"/>'
    x1, x0, wh = W - 18, 18, '#f4f1e8'
    o += flap(118, 13, x1 - 118, 42, txt(x1 - 12, 42.5, T, 26, '#ffc93c', 'Kufi', 400))
    for i, ch in enumerate(YEAR): o += flap(x0 + i * 23, 13, 21, 42, num(x0 + i * 23 + 10.5, 41.5, ch, 20, wh, 600, 'middle'))
    lab = lambda y, s: txt(x1, y, s, 10, '#9a9ea6', 'Plex', 600)
    o += lab(82, 'الاسم') + flap(x0, 63, 268, 30, txt(x0 + 268 - 11, 83.8, N, 16.5, wh, 'Plex', 600))
    o += lab(121, 'الرقم')
    s = NO; n = len(s); cw = (268 - (n - 1) * 2.4) / n
    for i, ch in enumerate(s): o += flap(x0 + i * (cw + 2.4), 101, cw, 32, num(x0 + i * (cw + 2.4) + cw / 2, 123, ch, 17, wh, 600, 'middle') if ch != ' ' else '')
    o += lab(160, 'الصلاحية') + flap(x0 + 62, 141, 206, 30, txt(x0 + 268 - 11, 161.8, WHEN, 16, '#ffc93c', 'Plex', 700)) + flap(x0, 141, 58, 30, txt(x0 + 29, 161, 'تجديد', 13, '#ff8a5c', 'Plex', 700, 'middle'))
    o += cut(x0, x1, 185, '#fff', .12, .8) + f'<circle cx="{x1 - 4}" cy="203" r="3.4" fill="#5fd38a"/>' + txt(x1 - 14, 207, 'محفوظة في خزنة', 11, '#c9ccd2', 'Plex', 600) + num(x0 + 18, 207, '30.12.2026', 11, '#9a9ea6', 600, 'start') + lock(x0, 207, '#9a9ea6')
    return o

def marble():   # الرخام: حروف منقوشة مملوءة بالذهب
    x1, x0 = W - 24, 24
    o = bg('marble') + f'<linearGradient id="ms" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".16"/><stop offset=".35" stop-color="#fff" stop-opacity="0"/></linearGradient><rect width="{W}" height="{H}" fill="url(#ms)"/><rect x=".7" y=".7" width="{W - 1.4}" height="{H - 1.4}" rx="12.3" fill="none" stroke="#fff" stroke-opacity=".30" stroke-width="1.4"/>'
    o += '<g filter="url(#foil)">' + txt(x1, 54, T, 32, 'url(#gold)', 'Kufi', 400) + num(x0, 47, YEAR, 14, 'url(#gold)', 600, 'start') + f'<rect x="{x0}" y="70" width="{x1 - x0}" height="1.3" fill="url(#gold)"/>'
    o += txt(x1, 113, N, 24, 'url(#gold)', 'Plex', 600) + num(x1, 144, NO, 18, 'url(#gold)', 600, 'end', 'letter-spacing="2.4"') + '</g>'
    return o + bell(x0 + 42, 48) + txt(x1, 178, WHEN, 15, AMBER, 'Plex', 600) + txt(x1, 206, MARK, 10.5, '#a39a84') + lock(x0, 206, '#a39a84')

def wood():   # الصدف: خشب جوز مطعّم بالصدف
    o = bg('wood'); b = 17; n = 20; p = ''
    d = lambda cx, cy, rx, ry: f'<path d="M{cx:.2f} {cy - ry:.2f}L{cx + rx:.2f} {cy:.2f}L{cx:.2f} {cy + ry:.2f}L{cx - rx:.2f} {cy:.2f}Z"/>'
    sx = (W - 2 * b) / n; m = 12; sy = (H - 2 * b) / m
    for i in range(n + 1):
        for y in (b, H - b): p += d(b + i * sx, y, sx * .36, 5.6)
        if i < n:
            for y in (b, H - b): p += f'<circle cx="{b + (i + .5) * sx:.2f}" cy="{y}" r="1.5"/>'
    for j in range(1, m):
        for x in (b, W - b): p += d(x, b + j * sy, 5.6, sy * .36)
    for j in range(m):
        for x in (b, W - b): p += f'<circle cx="{x}" cy="{b + (j + .5) * sy:.2f}" r="1.5"/>'
    o += f'<g fill="none" stroke="#1c0d05" stroke-width="1"><rect x="7" y="7" width="{W - 14}" height="{H - 14}" rx="7"/><rect x="27" y="27" width="{W - 54}" height="{H - 54}"/></g><g fill="none" stroke="#e7c98d" stroke-width=".9"><rect x="8.5" y="8.5" width="{W - 17}" height="{H - 17}" rx="6"/><rect x="28.5" y="28.5" width="{W - 57}" height="{H - 57}"/></g>'
    o += f'<g fill="url(#mop)" filter="url(#pearl)">{p}</g>'
    x1, x0 = W - 42, 42
    o += '<g filter="url(#pearl)">' + txt(x1, 64, T, 28, 'url(#mop)', 'Kufi', 400) + '</g>' + bell(x0 + 38, 60) + num(x0, 59, YEAR, 13, '#f1e4cb', 600, 'start') + cut(x0, x1, 76, '#e7c98d', .8, .9)
    return o + rows(x1, x0, 101, TRIO, '#d8b98c', '#fbf1dc', AMBER, 'fill="#e7c98d" opacity=".3"', 27, 50, 15) + txt(x1, 183, MARK, 9.8, '#d8b98c') + lock(x0, 183, '#d8b98c')

CARDS = [('الكليم القفصي', 'منسوج باليد، بألوان قفصة', kilim), ('المخمل', 'مخمل أحمر مطرّز بخيط الذهب', velvet), ('الفسيفساء', 'أرضية رومانية من قرطاج', mosaic), ('الجينز', 'رقعة جلد مخيطة، وكتابة محروقة', denim),
         ('المتحف', 'وثيقتك لوحة في إطار مذهّب', museum), ('الجريدة', 'وثيقتك خبر الصفحة الأولى', news), ('الكاسيت', 'بكرتان تدوران حين تُفتح', tape), ('لوحة المغادرة', 'صفائح تنقلب كلوحة المطار', board),
         ('الرخام', 'رخام أسود بعروق ذهب', marble), ('الصدف', 'خشب جوز مطعّم بالصدف', wood)]
def card(i, f, w):
    s = f'<defs>{FX}{DX}</defs>{f()}'
    s = re.sub(r'\bid="(\w+)"', rf'id="\1_m{i}"', s); s = re.sub(r'url\(#(\w+)\)', rf'url(#\1_m{i})', s)
    return f'<svg class="card" width="{w}" height="{w * H / W}" viewBox="0 0 {W} {H}">{s}</svg>'
if __name__ == '__main__':
    cells = ''.join(f'<div><div>{card(i, f, 361)}</div><p><b>{i + 1}. {n}</b><span>{d}</span></p></div>' for i, (n, d, f) in enumerate(CARDS))
    open('more.html', 'w').write(f'<meta charset=utf8><style>{open("plex.css").read()}{CSS}body{{width:790px;padding:26px 24px 20px}}main{{display:grid;grid-template-columns:361px 361px;gap:26px 20px}}p{{display:flex;gap:10px;align-items:baseline;padding:10px 4px 0;font-size:15px;color:#a9a9ae}}b{{font-weight:600;font-size:19px;color:#fff;white-space:nowrap}}</style><main>{cells}</main>')
