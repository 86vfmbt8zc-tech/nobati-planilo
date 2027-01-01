#!/usr/bin/env python3
"""متجر ألفا: يضيف نسخة جاهزة إلى apps.json فتظهر في «ختم» كتحديث.

  python3 publish.py khazna khazna-100 "ما الجديد، سطر واحد"
  python3 publish.py marsa ipa/Marsa-1.10.ipa "ما الجديد"      (ملف في هذا الفرع بدل إصدار، بعد دفعه)

ينزّل الملف من الإصدار نفسه، ويتأكد من هويته وإصداره وبصمته قبل أن يكتب شيئًا.
لا يُنشر رقم أقدم من المنشور إلا مع --back.
"""
import datetime, hashlib, io, json, os, plistlib, subprocess, sys, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
KNOWN = {
    "khazna": ("86vfmbt8zc-tech/nobati-planilo", "com.dh4hr1.khazna", "Khazna.ipa"),
    "miqat": ("86vfmbt8zc-tech/nobati-planilo", "com.dh4hr1.miqat", "Miqat.ipa"),
    "marsa": ("86vfmbt8zc-tech/nobati-planilo", "com.dh4hr1.marsa", "Marsa.ipa"),
}

def gh(*a, raw=False):
    out = subprocess.run(["gh", "api", *a], check=True, capture_output=True).stdout
    return out if raw else json.loads(out)

def number(v): return [int("".join(c for c in p if c.isdigit()) or 0) for p in v.split(".")]

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 3 or args[0] not in KNOWN: sys.exit(__doc__)
    key, tag, notes = args
    repo, bundle, asset = KNOWN[key]
    if tag.startswith("ipa/"):
        data = open(os.path.join(HERE, tag), "rb").read()
        rel = {"published_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}
        a = {"size": len(data), "browser_download_url": f"https://github.com/{repo}/raw/store/{tag}"}
    else:
        rel = gh(f"repos/{repo}/releases/tags/{tag}")
        a = next(x for x in rel["assets"] if x["name"] == asset)
        data = gh("-H", "Accept: application/octet-stream", f"repos/{repo}/releases/assets/{a['id']}", raw=True)
    sha = hashlib.sha256(data).hexdigest()
    assert len(data) == a["size"] and a.get("digest", "sha256:" + sha) == "sha256:" + sha, "الملف ناقص أو تغيّر"
    z = zipfile.ZipFile(io.BytesIO(data))
    assert z.testzip() is None
    plist = next(n for n in z.namelist() if n.count("/") == 2 and n.endswith(".app/Info.plist"))
    info = plistlib.loads(z.read(plist))
    assert info["CFBundleIdentifier"] == bundle, info["CFBundleIdentifier"]
    path = os.path.join(HERE, "apps.json")
    book = json.load(open(path, encoding="utf-8"))
    app = next(x for x in book["apps"] if x["id"] == bundle)
    version = info["CFBundleShortVersionString"]
    if app.get("version") and number(version) < number(app["version"]) and "--back" not in sys.argv:
        sys.exit(f"{version} أقدم من المنشور {app['version']}")
    app.update(version=version, date=rel["published_at"] or rel["created_at"], size=len(data), sha256=sha,
               url=a["browser_download_url"], notes={"ar": notes} if notes else {})
    json.dump(book, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(bundle, version, len(data), sha[:12])

main()
