# يخرج خامات الأغلفة بلا كتابة ولا وثيقة: python3 art.py wallet airmail ...
import sys, re, alt, more, kinds
quiet = lambda *a, **k: ''
for m in (alt, more, kinds):
    for n in ('txt', 'num', 'bell', 'lock', 'bars', 'page'): setattr(m, n, quiet)
F = {'wallet': alt.wallet, 'airmail': alt.airmail, 'ledger': alt.ledger, 'brass': alt.brass, 'visa': alt.visa, 'black': alt.black, 'kilim': more.kilim, 'velvet': more.velvet, 'mosaic': more.mosaic, 'denim': more.denim, 'museum': more.museum, 'news': more.news, 'tape': more.tape, 'marble': more.marble, 'wood': more.wood, 'receipt': kinds.receipt, 'payroll': kinds.payroll, 'clinic': kinds.clinic, 'keytag': kinds.keytag, 'diploma': kinds.diploma, 'binder': kinds.binder}
for n in sys.argv[1:]:
    body = re.sub(r'<foreignObject.*?</foreignObject>', '', F[n]())
    open(f'art-{n}.html', 'w').write(f'<meta charset=utf8><style>*{{margin:0}}body{{background:#000}}</style><svg width="361" height="228" viewBox="0 0 361 228" style="display:block"><defs>{alt.FX}{more.DX}</defs>{body}</svg>')
