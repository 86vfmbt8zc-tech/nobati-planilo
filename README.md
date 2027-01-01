# متجر ألفا

القائمة التي يقرؤها «ختم» ليعرف آخر نسخة جاهزة من كل تطبيق. لا يوجد هنا كود تطبيقات ولا بيانات شخصية.

- `apps.json`: التطبيقات وإصداراتها وروابط ملفاتها وبصماتها.
- `icons/`: أيقونة كل تطبيق.
- `ipa/`: ملف «مرسى» نفسه، لأنه لا يُنشر كإصدار. اسم الملف يحمل رقم النسخة.
- `publish.py`: يضيف نسخة جاهزة بعد فحصها.

## نشر نسخة

بعد أن تُبنى وتُجرَّب:

```
git clone -b store --single-branch https://github.com/86vfmbt8zc-tech/nobati-planilo store && cd store
python3 publish.py khazna khazna-100 "ما الجديد، سطر واحد"
git commit -am "خزنة 1.100" && git push
```

«مرسى» ملفه هنا: يُدفع `ipa/Marsa-1.N.ipa` أولًا، ثم `python3 publish.py marsa ipa/Marsa-1.N.ipa "ما الجديد"` ويُدفع `apps.json`.

«ميقات» يتبع أحدث إصدار في المستودع وحده (`latest`)، فلا يحتاج نشرًا هنا.
لإضافة تطبيق: سطر في `KNOWN`، وعنصر في `apps.json` فيه `id` و`name` و`icon`، ثم `publish.py`.

«ختم» نفسه لا يُنشر هنا: ملفه يحمل مفتاح التثبيت المحلي.
