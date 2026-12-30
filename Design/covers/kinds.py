# أغلفة لأنواع أخرى من الأوراق: فاتورة، راتب، طب، كراء، دراسة، ملفات. البيانات مخترعة
import math, re, random
import numpy as np
from PIL import Image, ImageFilter
from new import W, H, YEAR, AMBER, txt, num, bell, lock, bars
from alt import FX, CSS, MARK, rows, tex, png
from more import DX, bg, cut

def receipt():   # الوصل: ورق حراري بحافة مسننة
    c, x1, x0 = '#24262b', 320, 41
    o = f'<linearGradient id="rt" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2f6b62"/><stop offset="1" stop-color="#143a36"/></linearGradient><rect width="{W}" height="{H}" fill="url(#rt)"/>' + tex('leather', .4)
    z = ' '.join(f'L{22 + i * 317 / 48:.2f} {10 + (5 if i % 2 else 0)}' for i in range(49)); zb = ' '.join(f'L{339 - i * 317 / 48:.2f} {218 - (5 if i % 2 else 0)}' for i in range(49))
    o += f'<g filter="url(#sh)"><path d="M22 10 {z} {zb}Z" fill="#fbfaf6"/></g><linearGradient id="cr" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".10"/><stop offset=".08" stop-color="#000" stop-opacity="0"/><stop offset=".60" stop-color="#000" stop-opacity="0"/><stop offset=".62" stop-color="#000" stop-opacity=".05"/><stop offset=".64" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".07"/></linearGradient><path d="M22 10 {z} {zb}Z" fill="url(#cr)"/>'
    o += txt(x1, 48, 'فاتورة', 27, c, 'Kufi', 400) + num(x0, 43, YEAR, 13, c, 700, 'start')
    dash = lambda y: f'<path d="M{x0} {y}H{x1}" stroke="{c}" stroke-width="1" stroke-dasharray="3.4 2.8" opacity=".75"/>'
    o += dash(60) + dash(158) + dash(161.5)
    for i, (a, b, l) in enumerate((('المحل', 'محل المثال للإلكترونيات', 0), ('المبلغ', '249.00 €', 1), ('الضمان', 'ينتهي بعد سنة', 0))):
        y = 86 + i * 28
        o += txt(x1, y, a, 10, '#7d8086') + (num(x1 - 50, y, b, 16, c, 700, 'end') if l else txt(x1 - 50, y, b, 14.5, c, 'Plex', 600))
    return o + bars(x0, 168, 92, 24, c, 5) + txt(x1, 204, MARK, 9.6, '#7d8086') + lock(x0, 206, '#7d8086', 10)

def payroll():   # الكشف: ورق حاسوب بخطوط خضر وثقوب على جانبيه
    c, x1, x0 = '#1d3327', 316, 45
    o = f'<rect width="{W}" height="{H}" fill="#f6f7ef"/>'
    for i in range(7): o += f'<rect y="{5 + i * 34}" width="{W}" height="17" fill="#cfe6cf" opacity=".85"/>'
    o += tex('paper', .45)
    for x in (13, W - 13):
        for i in range(12): o += f'<circle cx="{x}" cy="{9.5 + i * 19}" r="4.3" fill="#15171a"/><circle cx="{x}" cy="{9.5 + i * 19}" r="4.7" fill="none" stroke="#000" stroke-opacity=".22" stroke-width=".7"/>'
    for x in (27, W - 27): o += f'<path d="M{x} 0V{H}" stroke="#8aa08c" stroke-width=".9" stroke-dasharray="2.4 2.2"/>'
    o += f'<rect x="{x0 - 8}" y="17" width="{x1 - x0 + 16}" height="38" rx="2" fill="#f6f7ef"/>' + txt(x1, 46, 'كشف الراتب', 26, c, 'Kufi', 400) + num(x0, 41, YEAR, 13, c, 700, 'start')
    o += cut(x0, x1, 57, c, .9, 1.4) + cut(x0, x1, 60.4, c, .9, .5)
    for i, (a, b, l) in enumerate((('صاحب العمل', 'شركة المثال', 0), ('الصافي', '1,480.00 €', 1), ('الشهر', 'نوفمبر 2026', 0))):
        y = 90 + i * 34
        o += txt(x1, y, a, 10.4, '#53705c', 'Plex', 600) + (num(x1 - 68, y, b, 17, c, 700, 'end') if l else txt(x1 - 68, y, b, 15.5, c, 'Plex', 700))
    return o + txt(x1, 206, MARK, 9.8, '#53705c', 'Plex', 600) + lock(x0, 206, '#53705c')

def clinic():   # الوصفة: لوح بمشبك، وورقة عليها نبض
    c, g, x1, x0 = '#17302e', '#12806a', 322, 40
    o = f'<linearGradient id="cb" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1c7a68"/><stop offset="1" stop-color="#0a4a40"/></linearGradient><rect width="{W}" height="{H}" fill="url(#cb)"/>' + tex('leather', .35)
    o += f'<g filter="url(#sh)"><rect x="19" y="20" width="{W - 38}" height="{H}" rx="3" fill="#fdfefc"/></g><rect x="19" y="20" width="{W - 38}" height="26" fill="{g}" opacity=".10"/>'
    o += f'<path d="M64 92h20v20h20v20h-20v20h-20v-20h-20v-20h20z" fill="{g}" opacity=".16"/><path d="M34 122h22l6-13 8 30 9-44 9 38 6-11h30" fill="none" stroke="{g}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>'
    o += f'<path d="M19 178H{W - 19}" stroke="{g}" stroke-opacity=".30" stroke-width="1"/>'
    for i in range(3): o += f'<rect x="140" y="{103 + i * 27}" width="{x1 - 140}" height=".8" fill="{g}" opacity=".30"/>'
    o += '<linearGradient id="mt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f2f4f6"/><stop offset=".45" stop-color="#b4bac1"/><stop offset=".6" stop-color="#e3e6e9"/><stop offset="1" stop-color="#858c94"/></linearGradient><g filter="url(#sh1)"><path d="M118 0H243V17a7 7 0 0 1-7 7H125a7 7 0 0 1-7-7Z" fill="url(#mt)"/><path d="M160 0a20.5 14 0 0 0 41 0Z" fill="#8d949c"/></g><circle cx="130" cy="12" r="2.6" fill="#6d747c"/><circle cx="231" cy="12" r="2.6" fill="#6d747c"/>'
    o += txt(x1, 71, 'وصفة طبية', 25, c, 'Kufi', 400) + num(x0, 66, YEAR, 13, c, 600, 'start')
    for i, (a, b) in enumerate((('الطبيب', 'د. مثال الأول'), ('الاسم', 'سليم بن عمر'), ('الموعد', 'بعد 12 يومًا'))):
        y = 97 + i * 27
        o += txt(x1, y, a, 10, '#5f7a76') + txt(x1 - 44, y, b, 14, '#a31a26' if i == 2 else c, 'Plex', 600)
    return o + txt(x1, 201, MARK, 9.8, '#5f7a76') + lock(x0, 201, '#5f7a76')

def keytag():   # المفتاح: مفتاح نحاس وعلاّقة مكتوبة، على خشب
    ink, x1, x0 = '#f6ecd6', 326, 164
    o = bg('wood') + f'<radialGradient id="vg" cx=".5" cy=".45" r=".8"><stop offset=".5" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".45"/></radialGradient><rect width="{W}" height="{H}" fill="url(#vg)"/>'
    t = 'M150 24H331a14 14 0 0 1 14 14V190a14 14 0 0 1-14 14H150L122 172a12 12 0 0 1-4-9V65a12 12 0 0 1 4-9Z'
    o += f'<g filter="url(#sh)"><path d="{t}" fill="#7b1720"/></g><clipPath id="tg"><path d="{t}"/></clipPath><g clip-path="url(#tg)" style="isolation:isolate"><rect width="{W}" height="{H}" fill="#8c1c27"/>{tex("leather", .5)}</g>'
    o += '<path d="M153 31H330a8 8 0 0 1 8 8V189a8 8 0 0 1-8 8H153L128 168a7 7 0 0 1-3-6V66a7 7 0 0 1 3-6Z" fill="none" stroke="#f0d9b0" stroke-width="1.2" stroke-dasharray="5 3" opacity=".85"/>'
    o += '<circle cx="137" cy="114" r="8" fill="#2a1207"/><circle cx="137" cy="114" r="9" fill="none" stroke="url(#gold)" stroke-width="2.4"/>'
    k = '<g transform="translate(62 72) rotate(12)"><path fill-rule="evenodd" d="M-8 6A27 27 0 1 1 8 6V92h13v9H8v7h17v11H-8ZM0-36a15.5 15.5 0 1 0 0 31 15.5 15.5 0 0 0 0-31Z" fill="url(#gold)"/><path d="M-4 10V114" stroke="#fff4cf" stroke-opacity=".55" stroke-width="1.5"/><path d="M4 10V90" stroke="#5c3d0e" stroke-opacity=".5" stroke-width="1.2"/></g>'
    o += f'<g filter="url(#sh)">{k}</g><path d="M70 52C96 44 126 72 137 107" fill="none" stroke="#3a2206" stroke-opacity=".5" stroke-width="5.400" transform="translate(1 2.500)"/><path d="M70 52C96 44 126 72 137 107" fill="none" stroke="url(#gold)" stroke-width="3.600" stroke-linecap="round"/>'.replace('.400', '.4').replace('.500', '.5').replace('.600', '.6')
    o += '<g filter="url(#foil)">' + txt(x1, 64, 'عقد إيجار', 24, 'url(#gold)', 'Kufi', 400) + '</g>' + cut(x0, x1, 76, '#f0d9b0', .6, .9)
    for i, (a, b, l) in enumerate((('المالك', 'مالك المثال', 0), ('الإيجار', '620.00 €', 1), ('ينتهي', 'بعد 8 أشهر', 0))):
        y = 101 + i * 26
        o += txt(x1, y, a, 10, '#e4b9a2') + (num(x1 - 44, y, b, 14, ink, 600, 'end') if l else txt(x1 - 44, y, b, 14, ink, 'Plex', 600))
    return o + txt(x1, 184, MARK, 9.4, '#e4b9a2') + num(x0 + 16, 184, YEAR, 11, '#e4b9a2', 600, 'start') + lock(x0, 184, '#e4b9a2', 10)

def diploma():   # التخرّج: رقّ قديم وشريط أحمر وختم ذهبي
    c, x1, x0 = '#3a2410', 318, 44
    o = f'<radialGradient id="pg" cx=".5" cy=".5" r=".75"><stop offset="0" stop-color="#f8eed4"/><stop offset=".7" stop-color="#eeddb6"/><stop offset="1" stop-color="#cfae76"/></radialGradient><rect width="{W}" height="{H}" fill="url(#pg)"/>' + tex('paper', .55)
    o += f'<g fill="none" stroke="#9a7431"><rect x="13" y="13" width="{W - 26}" height="{H - 26}" stroke-width="2.2"/><rect x="18" y="18" width="{W - 36}" height="{H - 36}" stroke-width=".7"/><rect x="29" y="29" width="{W - 58}" height="{H - 58}" stroke-width=".7"/></g>'
    b = ''.join(f'<path d="M{23.5 + 7.14 * (i + .5) - 3.4:.1f} {y}q3.4-6 6.8 0q-3.4 6-6.8 0z"/>' for i in range(44) for y in (23.5, H - 23.5)) + ''.join(f'<path d="M{x} {23.5 + 7.24 * (j + .5) - 3.4:.1f}q6 3.4 0 6.8q-6-3.4 0-6.8z"/>' for j in range(25) for x in (23.5, W - 23.5))
    o += f'<g fill="#9a7431" opacity=".75">{b}</g>'
    o += '<g filter="url(#sh1)"><path d="M66 128l-13 60 14-8 9 14 9-58z" fill="#9c1420"/><path d="M90 128l13 60-14-8-9 14-9-58z" fill="#b51b29"/></g>'
    s = ' '.join(f'{78 + (29 if i % 2 == 0 else 25.2) * math.sin(math.pi * i / 20):.2f},{122 - (29 if i % 2 == 0 else 25.2) * math.cos(math.pi * i / 20):.2f}' for i in range(40))
    st = ' '.join(f'{78 + (12.5 if i % 2 == 0 else 5.4) * math.sin(math.pi * i / 5):.2f},{122 - (12.5 if i % 2 == 0 else 5.4) * math.cos(math.pi * i / 5):.2f}' for i in range(10))
    o += f'<g filter="url(#sh1)"><polygon points="{s}" fill="url(#gold)"/></g><circle cx="78" cy="122" r="20.5" fill="none" stroke="#7a551c" stroke-width="1"/><circle cx="78" cy="122" r="18" fill="none" stroke="#fff3c9" stroke-opacity=".7" stroke-width=".7"/><polygon points="{st}" fill="#7a551c"/>'
    o += txt(x1, 66, 'شهادة دراسية', 27, c, 'Kufi', 400) + num(x0, 60, YEAR, 13, c, 700, 'start') + cut(x0, x1, 78, '#9a7431', .9, 1.2)
    for i, (a, b2) in enumerate((('الاسم', 'سليم بن عمر'), ('المعهد', 'معهد المثال'), ('الاختصاص', 'برمجيات'))):
        y = 104 + i * 27
        o += txt(x1, y, a, 10.2, '#8a6a3a', 'Plex', 600) + txt(x1 - 54, y, b2, 15, c, 'Plex', 700) + cut(130, x1, y + 8.5, '#9a7431', .35, .7)
    return o + txt(x1, 187, MARK, 9.6, '#8a6a3a', 'Plex', 600) + lock(130, 187, '#8a6a3a', 10)

def cloud():
    rng = np.random.default_rng(8); w, h = W * 2, H * 2
    n = lambda gx, gy: np.asarray(Image.fromarray(rng.normal(0, 1, (gy, gx)).astype(np.float32)).resize((w, h), Image.BICUBIC))
    a = n(16, 10) * .6 + n(38, 24) * .8 + n(90, 57) * .55 + n(220, 140) * .28
    g = 24 + 178 / (1 + np.exp(-(a - .25) * 2.7))
    return png(np.clip(np.stack([g, g * 1.005, g * 1.02], -1), 0, 255).astype(np.uint8))
CLOUD = cloud()
def binder():   # الحافظة: ملف مكتب كبير بحلقة معدن ولصاقة
    c, x1, x0 = '#1c1e22', 322, 98
    o = f'<image href="{CLOUD}" width="{W}" height="{H}" preserveAspectRatio="none"/><rect width="{W}" height="{H}" fill="#000" opacity=".22"/>' + tex('paper', .3)
    o += f'<path d="M0 0H9V{H}H0ZM{W - 9} 0H{W}V{H}H{W - 9}Z" fill="#121316"/><path d="M9.5 0V{H}M{W - 9.5} 0V{H}" stroke="#fff" stroke-opacity=".20"/>'
    o += f'<g filter="url(#sh1)"><rect x="80" y="18" width="260" height="{H - 36}" rx="3" fill="#fbfaf5"/></g><rect x="80" y="18" width="260" height="30" rx="3" fill="#b3202c"/><rect x="80" y="40" width="260" height="8" fill="#b3202c"/><rect x="85" y="53" width="250" height="{H - 76}" fill="none" stroke="{c}" stroke-width=".9" opacity=".6"/>'
    o += '<linearGradient id="rg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fafbfc"/><stop offset=".5" stop-color="#9aa0a8"/><stop offset="1" stop-color="#e9ecef"/></linearGradient><g filter="url(#sh1)"><circle cx="45" cy="114" r="21" fill="url(#rg)"/></g><circle cx="45" cy="114" r="14.5" fill="#08090a"/><circle cx="45" cy="114" r="14.5" fill="none" stroke="#5b6068" stroke-width="1.2"/>'
    o += txt(x1, 40, 'ملف السيارة', 20, '#fff', 'Kufi', 400) + num(x0 - 6, 38, YEAR, 13, '#fff', 700, 'start')
    for i, (a, b) in enumerate((('فيه', 'التأمين، الرخصة، الفحص'), ('العدد', '6 وثائق'), ('الأقرب', 'الفحص بعد 40 يومًا'))):
        y = 82 + i * 33
        o += txt(x1, y, a, 10.2, '#757a83', 'Plex', 600) + txt(x1 - 44, y, b, 15, '#a31a26' if i == 2 else c, 'Plex', 700) + cut(x0, x1, y + 10.5, c, .25, .8)
    return o + txt(x1, 193, MARK, 9.6, '#757a83') + lock(x0, 193, '#757a83', 10)

CARDS = [('الوصل', 'الفواتير والوصولات والضمان', receipt), ('الكشف', 'الراتب وكشف الحساب والضرائب', payroll), ('الوصفة', 'الوصفات والبطاقة الصحية', clinic),
         ('المفتاح', 'عقد الإيجار', keytag), ('التخرّج', 'الشهادات الدراسية والدورات', diploma), ('الحافظة', 'ملف يجمع أوراقًا كثيرة', binder)]
def card(i, f, w):
    s = f'<defs>{FX}{DX}</defs>{f()}'
    s = re.sub(r'\bid="(\w+)"', rf'id="\1_k{i}"', s); s = re.sub(r'url\(#(\w+)\)', rf'url(#\1_k{i})', s)
    return f'<svg class="card" width="{w}" height="{w * H / W}" viewBox="0 0 {W} {H}">{s}</svg>'
if __name__ == '__main__':
    cells = ''.join(f'<div><div>{card(i, f, 361)}</div><p><b>{n}</b><span>{d}</span></p></div>' for i, (n, d, f) in enumerate(CARDS))
    open('kinds.html', 'w').write(f'<meta charset=utf8><style>{open("plex.css").read()}{CSS}body{{width:790px;padding:26px 24px 20px}}main{{display:grid;grid-template-columns:361px 361px;gap:26px 20px}}p{{display:flex;gap:10px;align-items:baseline;padding:10px 4px 0;font-size:15px;color:#a9a9ae}}b{{font-weight:600;font-size:19px;color:#fff;white-space:nowrap}}</style><main>{cells}</main>')
