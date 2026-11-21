import os, re, urllib.request, urllib.error

ROOT = r"c:/Users/Jumbo/Desktop/rex app no fit decieve me"
BASE = ""  # Mirroring disabled - project no longer mirrors rexai.base44.app
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

bundle = open(os.path.join(ROOT, "assets", "index-Cx1iWovQ.js"), encoding="utf-8", errors="replace").read()

print("--- candidate file references in bundle ---")
for pat in (r'[\w./-]*\.zip', r'[\w./-]*\.apk', r'[\w./-]*\.json'):
    found = sorted(set(re.findall(pat, bundle)))
    interesting = [f for f in found if "/" in f]
    print(pat, "->", interesting[:20])

print()
print("--- fetching known static files ---")
for path in ("/capacitor.config.json",):
    dest = os.path.join(ROOT, *path.lstrip("/").split("/"))
    url = BASE + path
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=45) as r:
            data = r.read()
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        open(dest, "wb").write(data)
        print("OK   %-32s %d bytes  %r" % (path, len(data), data[:60]))
    except urllib.error.HTTPError as e:
        print("HTTP %-3d %s" % (e.code, path))
    except Exception as e:
        print("FAIL %s %s" % (path, e))
