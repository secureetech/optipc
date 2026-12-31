#!/usr/bin/env python3
"""Fabrique les paquets Chrome et Firefox de SecureeTech Protection dans protection/paquets.
Nouvelle version : monter « version » dans extension/manifest.json, changer le nom de LISTE_DU_JOUR (background.js),
la base et la liste dans .github/workflows/protection-listes.yml, puis lancer ce script."""
import glob, json, os, shutil
from listes import MOTS, base
ici = os.path.dirname(os.path.abspath(__file__)); P = ici + "/paquets"; C = P + "/chrome"; F = P + "/firefox"
shutil.rmtree(P, True); shutil.copytree(ici + "/extension", C, ignore=shutil.ignore_patterns("_metadata"))
m = json.load(open(C + "/manifest.json")); v = m["version"]
base(C + "/rules", f"{ici}/base-{v.rsplit('.', 1)[0]}.txt.gz")
shutil.copytree(C, F)
m.pop("minimum_chrome_version"); m["background"] = {"scripts": ["background.js"]}
m["browser_specific_settings"] = {"gecko": {"id": "secureetech-protection@secureetech.com", "strict_min_version": "128.0", "data_collection_permissions": {"required": ["none"]}}}
json.dump(m, open(F + "/manifest.json", "w"), ensure_ascii=False, indent=2)
# Firefox garde les listes en memoire : seulement les domaines qui imitent une banque, un colis, un compte...
for f in glob.glob(F + "/rules/arnaques*.json"):
    r = json.load(open(f)); c = r[0]["condition"]
    c["requestDomains"] = [d for d in c["requestDomains"] if MOTS.search(d.split(".weebly")[0]) and len(d) < 60]
    json.dump(r, open(f, "w"), separators=(",", ":"))
for n, d in (("chrome", C), ("firefox", F)): shutil.make_archive(f"{P}/secureetech-protection-{n}-{v}", "zip", d)
