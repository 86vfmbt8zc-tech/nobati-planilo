"""التلفريك والمقاعد المعلّقة: أعمدتها ومحطاتها من خريطة الشارع المفتوحة، ورقم كل واحد في الخدمة السياحية الرسمية (هل يعمل).  python3 lift.py places.json"""
import json, math, sys
LA0, LO0 = 46.6262, 10.6005; KX = 111320 * math.cos(math.radians(LA0)); KY = 111132; E = {}
for f in ('sud', 'nord'):
    for e in json.load(open(f'/home/claude/bahn/z/lift_{f}.json'))['elements']:
        if e['type'] == 'way': E[e['id']] = e
def way(name, kind=None):
    l = [e for e in E.values() if name in (e['tags'].get('name', ''), e['tags'].get('name:de', '')) and e['tags']['aerialway'] not in ('station', 'goods') and (not kind or e['tags']['aerialway'] == kind)]; assert len(l) == 1, (name, len(l)); return l[0]
# الاسم عندنا، الاسم هناك، النوع: 0 تلفريك بعربتين، 1 كبائن، 2 مقاعد، 3 سلّات، 4 جرّار، 5 سير. ثم الأرقام الرسمية، ثم قطعه في الخريطة
T = [('تلفريك سولدا', 'Seilbahn Sulden', 0, ['a3c3f9d664492915219812ced7ed18f6'], ['Seilbahn Sulden - Funivia Solda I', 'Seilbahn Sulden - Funivia Solda II']),
     ('تلفريك كانزل', 'Kabinenbahn Kanzel', 1, ['b1f39be22c69f321e7ab4c796e14cfcf'], ['Kanzel - Pulpito']),
     ('تلفريك روزيم', 'Rosimbahn', 1, ['8d8488748e4c5b8ec76d58249c0640af'], ['Kabinenbahn Rosim - Cabinovia Rosim']),
     ('مقاعد لانغنشتاين', 'Sessellift Langenstein', 2, ['88e4b829a0c38289751a6e4fe84707e0'], ['Langenstein - Orso']),
     ('مقاعد ديز ألب', 'Des Alpes', 2, ['e4a932c745cc3079cd354a2c852a669c'], ['Des Alpes']),
     ('مقاعد مادريتش', 'Madritsch', 2, ['2b5580f5124f17088130772ee6241f9c'], ['Madritsch - Madriccio']),
     ('مقاعد شونتاوف الأولى', 'Schöntauf I', 2, ['f66c6ffdf9b268e639818310838bda52'], ['Schöntauf I - Beltovo I']),
     ('مقاعد شونتاوف الثانية', 'Schöntauf II', 2, ['9f4e3e140ed82227c44c41261f1c603c'], ['Schöntauf II - Beltovo II']),
     ('جرّار الشمس', 'Sonnenlift', 4, ['24590daaa42727b0a95eb38216297cf8'], ['Sole']),
     ('سير تشيفيدالي', 'Cevedale', 5, ['b96b067f8d3b166eb4b27f8366414a7d'], ['Cevedale']),
     ('مقاعد ترافوي', 'Sessellift Trafoi', 2, ['baf08cf297dd04d68c3ef3e4c661da63'], ['Kleinboden']),
     ('مقاعد بلفيدير', 'Schönblick', 2, ['8a2f8dcf19d3aa35c7222ed73424adef'], ['Belvedere']),
     ('جرّار شولمنتال', 'Schölmental', 4, ['f8795b4df97e5e482ce835faf7117f35'], ['Schölmental']),
     ('تلفريك سان مارتينو', 'Seilbahn St. Martin im Kofel', 0, ['5e2cdb1f3438e8861894c7c5619b56ae'], ['St. Martin - San Martino al Monte']),
     ('مقاعد مرعى تارّيس', 'Sessellift Tarscher Alm', 2, ['9c6d7b88aac1b6639a63d7e07e0f0052'], ['Tarscher Alm Sessellift - Seggiovia Malga di Tarres']),
     ('تلفريك أونترشتيل', 'Seilbahn Unterstell', 0, ['4ab15dbb9d152a4f5c4d3cc968f5d410'], ['Seilbahn Unterstell - Funivia Unterstell']),
     ('تلفريك ريو لاغوندو', 'Seilbahn Aschbach', 0, ['d63af7630069a77a8acc1a3d2b3788f1', 'aafe30a2cb306610dcb5bf404b5151a2'], ['Seilbahn Aschbach - Funivia Riolagundo']),
     ('تلفريك تيكسل', 'Texelbahn', 0, ['0dc14cd0f12d0e917f12e1100b2faf7e'], ['Texelbahn']),
     ('تلفريك سان فيجيليو', 'Seilbahn Vigiljoch', 0, ['1c3a863183b94cb28c14cee6ec217d8c'], ['Vigiljoch - San Vigilio']),
     ('مقاعد سان فيجيليو', 'Sessellift Vigiljoch', 2, ['28b8123e0e8d4ee77882ca8f674a1bc8'], [(46.6284085, 11.1173015)]),
     ('مقاعد فيلّوي', 'Sessellift Algund-Vellau', 2, ['944d5b2a0848c7be5bc794ad8e79ad74'], ['Algund-Vellau - Lagundo-Velloi']),
     ('سلّات مرعى لايتر', 'Korblift Vellau-Leiteralm', 3, ['a3702768c25cc230616278a770f58767'], ['Vellau - Leiteralm  -  Velloi - Malga Leiter']),
     ('تلفريك ألتا موتا', 'Seilbahn Hochmuth', 0, ['da2f5de5530a0d9b8f1acf03ab294634'], ['Hochmuth - Alta Muta']),
     ('مقاعد ميرانو تيرولو', 'Sessellift Meran-Dorf Tirol', 2, ['42d36e29a6dce10e0b3c346bce2c291f'], ['Meran–Dorf Tirol / Merano–Tirolo'])]
O = []
for ar, de, k, ids, parts in T:
    S = []; n = None
    for p in parts:
        e = way(p) if isinstance(p, str) else min((e for e in E.values() if e['tags']['aerialway'] == 'chair_lift'), key=lambda e: abs(e['geometry'][0]['lat'] - p[0]) + abs(e['geometry'][0]['lon'] - p[1])); t = e['tags']; n = n or t.get('aerialway:occupancy')
        S.append([round(v, 1) for q in e['geometry'] for v in ((q['lon'] - LO0) * KX, -(q['lat'] - LA0) * KY)])
    O.append([ar, de, k, ['smgpoi' + i for i in ids], int(n or 0), S])
f = sys.argv[1]; J = json.load(open(f)); J['l'] = O; json.dump(J, open(f, 'w'), ensure_ascii=False, separators=(',', ':')); print(len(O), 'lifts', [(o[1], [len(s) // 2 for s in o[5]], o[4]) for o in O])
