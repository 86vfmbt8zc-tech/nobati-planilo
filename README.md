# خزنة

محفظة وثائق للآيفون: بطاقات فوق بعضها، والجواز يُفتح ببصمة الوجه. كل شيء داخل الهاتف.

XcodeGen ثم GitHub Actions. الناتج IPA غير موقّع.

## صور الأرض

`Resources/earth.bin` صور جاهزة تعمل بلا إنترنت. تُصنع بما في `Design/earth`: `plan.py` أي المربعات، `get.py` يجلبها، `bake.py` يمزج اليابسة بالبحر، `pack.py` يجمعها في ملف، و`make.mjs` يبني الصفحة.

- Land: Sentinel-2 cloudless – https://s2maps.eu by EOX IT Services GmbH (Contains modified Copernicus Sentinel data 2016 & 2017), CC BY 4.0. Colours changed.
- Sea: NASA Blue Marble, NASA EOSDIS GIBS.
- Train ticket, tracks from above: fields from Sentinel-2 cloudless (EOX, as above), blurred and recoloured; the rest is drawn in `Design/rail/`.
- Coastlines for blending: Natural Earth. Airport building: © OpenStreetMap contributors.
- خريطة المواصلات: الجدول ومواقع الحافلات من STA عبر Open Data Hub (CC0)، والصور الجوية وارتفاعات الأرض والبنايات والأشجار المقيسة بالليزر من مقاطعة بولزانو (Orthofoto 2023 وLiDAR، geoservices.buergernetz.bz.it)، وحدود كل بناية وشارع ورصيف وساحة وجدار وعمود من الخريطة الفنية لبلديات مقاطعة بولزانو (GeoBrowser، geoservices3.civis.bz.it)، وميل كل سقف محسوب من قياس الليزر بدقة نصف متر، والجسور والأنفاق والدهان وألوان الأرض من OpenStreetMap (ODbL)، والارتفاعات من Terrain Tiles (Mapzen/AWS)، والرسم بمكتبة three.js (MIT).
- الأماكن ومواعيدها وممرات المشاة: © مساهمو خريطة الشارع المفتوحة (ODbL). المروحيات: بث adsb.lol وadsb.fi المفتوح (ODbL)، ويظهر منه الإسعاف والشرطة والإطفاء وحدهم. حركة السيارات في الشارع للعرض.
- التلفريك والمقاعد المعلّقة: خطوطها وأعمدتها وعدد مقاعدها من OpenStreetMap (ODbL)، وحالتها (تعمل أو متوقفة) من بيانات السياحة الرسمية في Open Data Hub. حركة العربات للعرض. أرقام الأرصفة من خدمة الرحلات في STA.
- الثلج والطقس: Contains modified Copernicus Sentinel data (Sentinel-2 L2A عبر Element 84 Earth Search)، وصور VIIRS اليومية من NASA EOSDIS GIBS، ومحطات القياس في مقاطعة بولزانو وترينتو عبر Open Data Hub، والتوقعات من MET Norway (CC BY 4.0). يحسبها الهاتف في `Design/net/weather.js`. الأنهار والبرك: `Design/net/boden.py` من خريطة البلديات.
