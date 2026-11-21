import os, re

ROOT = r"c:/Users/Jumbo/Desktop/rex app no fit decieve me"
bundle = open(os.path.join(ROOT, "assets", "index-Cx1iWovQ.js"), encoding="utf-8", errors="replace").read()

paths = set()
for m in re.finditer(r'path:\s*[`"\']([^`"\']*)[`"\']', bundle):
    paths.add(m.group(1))

for m in re.finditer(r'to:\s*[`"\'](/[^`"\']*)[`"\']', bundle):
    paths.add(m.group(1))

for m in re.finditer(r'href:\s*[`"\'](/[^`"\']*)[`"\']', bundle):
    paths.add(m.group(1))

for p in sorted(paths):
    print(repr(p))
