#!/usr/bin/env python3
"""Listes de SecureeTech Protection (arnaques et publicites), a partir de sources sous licence MIT.
  listes.py base <dossier rules> <base.txt.gz> : regles livrees dans l'extension + reference (point de depart du quotidien)
  listes.py jour <base.txt.gz> <json> : nouveaux domaines d'arnaque depuis cette base, lus chaque jour par l'extension
Sources : Phishing.Database (arnaques), anudeepND/blacklist (publicites), Public Suffix List (tri)."""
import gzip, json, os, re, sys, urllib.request

ARNAQUES = "https://phish.co.za/latest/phishing-domains-ACTIVE.txt"
PUBS = "https://raw.githubusercontent.com/anudeepND/blacklist/master/adservers.txt"
SUFFIXES = "https://raw.githubusercontent.com/publicsuffix/list/main/public_suffix_list.dat"

# Jamais bloques, meme si une source se trompe (domaine exact ou domaine parent d'un vrai service).
SURS = set("""google.com sites.google.com docs.google.com drive.google.com forms.gle g.page goo.gl youtube.com youtu.be facebook.com fb.com instagram.com
whatsapp.com messenger.com microsoft.com live.com office.com office365.com outlook.com sharepoint.com onedrive.com msn.com bing.com amazon.fr amazon.com amazon.de amzn.to
paypal.com paypal.me apple.com icloud.com me.com yahoo.com yahoo.fr linkedin.com twitter.com x.com t.co pinterest.com tiktok.com snapchat.com telegram.org t.me discord.com
bit.ly tinyurl.com wikipedia.org netflix.com spotify.com adobe.com dropbox.com wetransfer.com docusign.net docusign.com canva.com zoom.us stripe.com github.com cloudflare.com
wordpress.com wix.com wixsite.com weebly.com weeblysite.com squarespace.com shopify.com myshopify.com jimdo.com jimdofree.com e-monsite.com over-blog.com godaddysites.com
orange.fr sfr.fr free.fr bouyguestelecom.fr bbox.fr laposte.fr laposte.net labanquepostale.fr sosh.fr red-by-sfr.fr
gouv.fr service-public.fr ameli.fr caf.fr urssaf.fr lassuranceretraite.fr info-retraite.fr agirc-arrco.fr msa.fr francetravail.fr cnil.fr antai.gouv.fr doctolib.fr
credit-agricole.fr bnpparibas bnpparibas.net bnpparibas.com societegenerale.fr sg.fr caisse-epargne.fr banquepopulaire.fr creditmutuel.fr cic.fr lcl.fr boursorama.com boursobank.com fortuneo.fr
hellobank.fr monabanq.com axa.fr maif.fr macif.fr matmut.fr groupama.fr maaf.fr allianz.fr revolut.com n26.com edf.fr engie.fr totalenergies.fr veolia.fr
leboncoin.fr vinted.fr cdiscount.com fnac.com darty.com boulanger.com carrefour.fr leclerc.fr e.leclerc auchan.fr intermarche.com lidl.fr ikea.com leroymerlin.fr castorama.fr decathlon.fr
sncf-connect.com sncf.com ratp.fr airfrance.fr booking.com airbnb.fr airbnb.com blablacar.fr chronopost.fr colissimo.fr mondialrelay.fr mondialrelay.com ups.com dhl.com fedex.com dpd.fr dpd.com gls-group.com
france.tv francetvinfo.fr tf1.fr m6.fr 6play.fr arte.tv canalplus.com bfmtv.com lemonde.fr lefigaro.fr liberation.fr leparisien.fr ouest-france.fr 20minutes.fr sudouest.fr ladepeche.fr radiofrance.fr
secureetech.com railway.app googleapis.com gstatic.com googleusercontent.com cloudfront.net akamaihd.net amazonaws.com azureedge.net fbcdn.net jsdelivr.net zoho.com zoho.eu ringover.com""".split())
# Publicite : jamais bloques, sinon des sites ou des videos ne marchent plus.
PUBS_GARDER = SURS | set("s.youtube.com www.youtube.com imasdk.googleapis.com cdn.cookielaw.org consent.cookiebot.com sdk.privacy-center.org".split())
# Regies francaises et europeennes absentes de la source.
PUBS_FR = """weborama.com weborama.fr ividence.com himediads.com tradelab.fr adyoulike.com seedtag.com missena.io optidigital.com actirise.com themoneytizer.com
viously.com digiteka.net adomik.com sirdata.com smartadserver.com fwmrm.net teads.tv ligatus.com ebz.io""".split()
DOMAINE = re.compile(r"^(?=.{4,253}$)([a-z0-9_]([a-z0-9_-]*[a-z0-9_])?\.)+[a-z][a-z0-9-]*[a-z0-9]$")

def lire(url):
    r = urllib.request.Request(url, headers={"User-Agent": "SecureeTech-Protection"})
    return urllib.request.urlopen(r, timeout=120).read().decode("utf-8", "replace").splitlines()

def parents(d):
    p = d.split(".")
    return [".".join(p[i:]) for i in range(1, len(p) - 1)]

def nettoyer(brut, garder):
    """Domaines valides, sans les vrais services, ni les suffixes partages (s3.amazonaws.com, vercel.app...), ni les doublons."""
    suffixes = {l.strip().lstrip("*.!") for l in lire(SUFFIXES) if l.strip() and not l.startswith("//")}
    if len(suffixes) < 5000: raise SystemExit("Liste des suffixes incomplete")
    # un domaine www.X signale signifie en general X, mais on ne remonte jamais d'un niveau : trop de risques
    parents_surs = {p for g in garder for p in parents(g)}
    s = {d for d in (x.strip().lower().rstrip(".") for x in brut) if DOMAINE.match(d)
         and d not in garder and (d[4:] if d.startswith("www.") else d) not in garder and d not in parents_surs and d not in suffixes}
    return sorted(d for d in s if not any(p in s for p in parents(d)))

# Un .fr signale sans aucun mot d'arnaque est presque toujours le vrai site, pirate un jour, d'un artisan ou d'une association.
MOTS = re.compile(r"ameli|vitale|sante|impot|dgfip|gouv|antai|amende|amande|ants|cpf|caf|poste|colis|livraison|chronopost|relay|relais|dhl|ups|dpd|fedex|suivi|"
    r"paypal|pay-|paiement|payment|banque|bank|agricole|epargne|postale|mutuel|bnp|societegen|sg-|lcl|boursor|secur|verif|identi|login|connexion|connect|compte|account|client|"
    r"netflix|disney|amazon|apple|icloud|microsoft|outlook|office|orange|sfr|free|bouygues|facebook|instagram|whatsapp|leboncoin|lbc|vinted|edf|engie|sncf|navigo|"
    r"remboursement|facture|facturation|renouvel|abonnement|support|assistance|crypto|binance|coinbase|ledger|metamask|blogspot")

def arnaques():
    a = nettoyer(lire(ARNAQUES), SURS)
    a = [d for d in a if not d.endswith((".fr", ".re", ".bzh", ".paris", ".alsace", ".corsica")) or MOTS.search(d)]
    if len(a) < 100000: raise SystemExit(f"Liste d'arnaques anormalement courte : {len(a)}")
    return a

def ecrire(chemin, regles):
    with open(chemin, "w") as f: json.dump(regles, f, separators=(",", ":"))

def base(dossier, reference):
    os.makedirs(dossier, exist_ok=True)
    a = arnaques(); n = 4; t = -(-len(a) // n)
    for i in range(n):
        ecrire(f"{dossier}/arnaques{i+1}.json", [{"id": 1, "priority": 5, "action": {"type": "redirect", "redirect": {"extensionPath": "/block/block.html?reason=arnaque"}},
                "condition": {"requestDomains": a[i*t:(i+1)*t], "resourceTypes": ["main_frame"]}}])
    with gzip.open(reference, "wt") as f: f.write("\n".join(a))
    p = nettoyer([l.split()[1] for l in lire(PUBS) if l.startswith("0.0.0.0 ")] + PUBS_FR, PUBS_GARDER)
    ecrire(f"{dossier}/pubs.json", [{"id": 1, "priority": 1, "action": {"type": "block"}, "condition": {"requestDomains": p, "domainType": "thirdParty"}}])
    print(len(a), "arnaques,", len(p), "pubs")

def jour(fichier_base, sortie):
    connus = set(gzip.open(fichier_base, "rt").read().split("\n"))
    neufs = [d for d in arnaques() if d not in connus and not any(p in connus for p in parents(d))]
    ici = os.path.dirname(os.path.abspath(__file__))
    main = json.load(open(f"{ici}/a-la-main.json"))
    ecrire(sortie, {"bloquer": (main["bloquer"] + neufs)[:60000], "autoriser": main["autoriser"]})
    print(len(neufs), "nouveaux")

if __name__ == "__main__":
    {"base": base, "jour": jour}[sys.argv[1]](*sys.argv[2:])
