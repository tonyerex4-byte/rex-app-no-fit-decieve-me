import os

ROOT = r"c:/Users/Jumbo/Desktop/rex app no fit decieve me"
shell = open(os.path.join(ROOT, "index.html"), encoding="utf-8").read()

ROUTES = [
    "admin",
    "chat",
    "forgot-password",
    "login",
    "register",
    "reset-password",
    "settings",
    "studio",
    "upgrade",
]

for route in ROUTES:
    d = os.path.join(ROOT, *route.split("/"))
    os.makedirs(d, exist_ok=True)
    path = os.path.join(d, "index.html")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(shell)
    print("created", os.path.relpath(path, ROOT).replace("\\", "/"))
