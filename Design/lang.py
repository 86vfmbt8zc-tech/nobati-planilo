"""يكتب جداول اللغات في Resources/Lang من ملفات مرقّمة: python3 Design/lang.py Design/lang/keys.json Design/lang
KEYS: [[النص العربي, الشاشة], …]، وفي DIR ملف لكل لغة: رقم، ثم فاصلة جدول، ثم الترجمة"""
import json, os, sys
PLIST = {
    'en': ('To open your locked documents with your face.', 'To photograph your documents and the departures screen at the airport.', 'To know when you reach the airport on travel day, tell you your gate, and work out when to leave for it.', 'To know when you reach the airport on travel day even if the app is closed, tell you your gate and when boarding starts, and work out when to leave for it.', 'Open passport', 'Add document'),
    'fr': ('Pour ouvrir vos documents verrouillés avec votre visage.', 'Pour photographier vos documents et l’écran des départs à l’aéroport.', 'Pour savoir quand vous arrivez à l’aéroport le jour du voyage, vous indiquer votre porte et calculer l’heure de départ.', 'Pour savoir quand vous arrivez à l’aéroport le jour du voyage, même si l’app est fermée, vous indiquer votre porte et l’heure d’embarquement, et calculer l’heure de départ.', 'Ouvrir le passeport', 'Ajouter un document'),
    'it': ('Per aprire i tuoi documenti bloccati con il tuo volto.', 'Per fotografare i tuoi documenti e lo schermo delle partenze in aeroporto.', 'Per sapere quando arrivi in aeroporto il giorno del viaggio, dirti il tuo gate e calcolare quando partire.', 'Per sapere quando arrivi in aeroporto il giorno del viaggio, anche se l’app è chiusa, dirti il gate e quando inizia l’imbarco, e calcolare quando partire.', 'Apri il passaporto', 'Aggiungi documento'),
    'de': ('Um deine gesperrten Dokumente mit deinem Gesicht zu öffnen.', 'Um deine Dokumente und die Abflugtafel am Flughafen zu fotografieren.', 'Um am Reisetag zu wissen, wann du am Flughafen bist, dir dein Gate zu nennen und zu berechnen, wann du losmusst.', 'Um am Reisetag auch bei geschlossener App zu wissen, wann du am Flughafen bist, dir Gate und Boardingzeit zu nennen und zu berechnen, wann du losmusst.', 'Reisepass öffnen', 'Dokument hinzufügen'),
    'es': ('Para abrir tus documentos bloqueados con tu cara.', 'Para fotografiar tus documentos y la pantalla de salidas del aeropuerto.', 'Para saber cuándo llegas al aeropuerto el día del viaje, decirte tu puerta y calcular cuándo salir.', 'Para saber cuándo llegas al aeropuerto el día del viaje, aunque la app esté cerrada, decirte tu puerta y cuándo empieza el embarque, y calcular cuándo salir.', 'Abrir pasaporte', 'Añadir documento'),
    'tr': ('Kilitli belgelerini yüzünle açmak için.', 'Belgelerini ve havalimanındaki kalkış ekranını fotoğraflamak için.', 'Yolculuk günü havalimanına vardığını bilmek, kapını söylemek ve ne zaman yola çıkacağını hesaplamak için.', 'Yolculuk günü uygulama kapalıyken bile havalimanına vardığını bilmek, kapını ve biniş saatini söylemek ve ne zaman yola çıkacağını hesaplamak için.', 'Pasaportu aç', 'Belge ekle'),
    'pt': ('Para abrir seus documentos bloqueados com seu rosto.', 'Para fotografar seus documentos e a tela de partidas do aeroporto.', 'Para saber quando você chega ao aeroporto no dia da viagem, informar seu portão e calcular a hora de sair.', 'Para saber quando você chega ao aeroporto no dia da viagem, mesmo com o app fechado, informar o portão e o início do embarque, e calcular a hora de sair.', 'Abrir passaporte', 'Adicionar documento'),
    'ru': ('Чтобы открывать ваши защищённые документы по лицу.', 'Чтобы снимать ваши документы и табло вылета в аэропорту.', 'Чтобы в день поездки знать, когда вы прибыли в аэропорт, сообщить ваш выход и рассчитать время выезда.', 'Чтобы в день поездки знать, когда вы прибыли в аэропорт, даже если приложение закрыто, сообщить выход и время посадки и рассчитать время выезда.', 'Открыть паспорт', 'Добавить документ'),
    'zh-Hans': ('用于通过面容打开你锁定的文件。', '用于拍摄你的文件和机场的出发信息屏。', '用于在出行当天得知你已到达机场，告诉你登机口，并计算出发时间。', '用于在出行当天即使 App 已关闭也能得知你已到达机场，告诉你登机口和登机时间，并计算出发时间。', '打开护照', '添加文件'),
}
# إذن الحركة، وإذن المنبه، وجملة تُضاف إلى إذن الموقع
MORE = {
    'en': ('To tell from the air pressure when the plane takes off and starts to land, and follow your flight offline.', 'So the travel alarm wakes you on time, even when the phone is silent.', ' And to show you where the plane is in the air.'),
    'fr': ('Pour savoir, grâce à la pression de l’air, quand l’avion décolle et commence à descendre, et suivre votre vol hors ligne.', 'Pour que l’alarme de voyage vous réveille à l’heure, même en mode silencieux.', ' Et pour vous montrer où se trouve l’avion en vol.'),
    'it': ('Per capire dalla pressione dell’aria quando l’aereo decolla e inizia a scendere, e seguire il volo senza internet.', 'Perché la sveglia di viaggio suoni in orario, anche con il telefono silenzioso.', ' E per mostrarti dove si trova l’aereo in volo.'),
    'de': ('Um am Luftdruck zu erkennen, wann das Flugzeug startet und zu sinken beginnt, und deinem Flug offline zu folgen.', 'Damit dich der Reisewecker pünktlich weckt, auch wenn das Telefon lautlos ist.', ' Und um dir zu zeigen, wo das Flugzeug in der Luft ist.'),
    'es': ('Para saber por la presión del aire cuándo despega el avión y empieza a descender, y seguir tu vuelo sin internet.', 'Para que la alarma de viaje te despierte a tiempo, aunque el teléfono esté en silencio.', ' Y para mostrarte dónde está el avión en el aire.'),
    'tr': ('Uçağın ne zaman kalktığını ve alçalmaya başladığını hava basıncından anlayıp uçuşunu internetsiz izlemek için.', 'Telefon sessizde olsa bile yolculuk alarmının seni zamanında uyandırması için.', ' Ve uçağın havada nerede olduğunu göstermek için.'),
    'pt': ('Para saber pela pressão do ar quando o avião decola e começa a descer, e acompanhar seu voo sem internet.', 'Para que o alarme de viagem acorde você na hora, mesmo com o telefone no silencioso.', ' E para mostrar onde o avião está no ar.'),
    'ru': ('Чтобы по давлению воздуха понять, когда самолёт взлетел и начал снижаться, и следить за рейсом без интернета.', 'Чтобы дорожный будильник разбудил вас вовремя, даже в беззвучном режиме.', ' И чтобы показывать, где самолёт в воздухе.'),
    'zh-Hans': ('用于通过气压判断飞机何时起飞和开始下降，离线跟踪你的航班。', '让出行闹钟准时叫醒你，即使手机处于静音状态。', '并显示飞机在空中的位置。'),
}
Q = lambda s: '"' + s.replace('\\n', '\n').replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Resources', 'Lang')
def put(c, name, rows):
    d = os.path.join(ROOT, c + '.lproj'); os.makedirs(d, exist_ok=True); open(os.path.join(d, name), 'w').write(''.join(f'{Q(a)} = {Q(b)};\n' for a, b in rows))
if __name__ == '__main__':
    keys = [k for k, _ in json.load(open(sys.argv[1]))]
    put('ar', 'Localizable.strings', [('خزنة', 'خزنة')]); put('ar', 'InfoPlist.strings', [('CFBundleDisplayName', 'خزنة')])
    for c, p in PLIST.items():
        f = os.path.join(sys.argv[2], c + '.tsv')
        if not os.path.exists(f): f = os.path.join(sys.argv[2], 'en.tsv'); print(c, 'missing, English for now')
        t = dict(x.rstrip('\n').split('\t') for x in open(f) if x.strip()); assert len(t) == len(keys), (c, len(t))
        put(c, 'Localizable.strings', [(k, t[str(i)].replace('␣', ' ')) for i, k in enumerate(keys)])
        put(c, 'InfoPlist.strings', list(zip(('CFBundleDisplayName', 'NSFaceIDUsageDescription', 'NSCameraUsageDescription', 'NSLocationWhenInUseUsageDescription', 'NSLocationAlwaysAndWhenInUseUsageDescription', 'افتح الجواز', 'أضف وثيقة', 'NSMotionUsageDescription', 'NSAlarmKitUsageDescription'), ('Khazna',) + p[:2] + (p[2] + MORE[c][2], p[3] + MORE[c][2]) + (t['623'], t['13']) + MORE[c][:2])))
