"use strict";

const params = new URLSearchParams(location.search);
const motif = params.get("reason") || "";
const $ = (id) => document.getElementById(id);

const TEXTES = {
  remote: {
    lead: "Ce site propose un logiciel de prise de contrôle à distance.",
    warn: ["Si quelqu'un vous a demandé par téléphone d'aller sur ce site, c'est très probablement une arnaque.", "Raccrochez et ne téléchargez rien.", "En cas de doute, contactez SecureeTech au numéro qui figure sur vos documents."]
  },
  fichier: {
    titre: "Attention : téléchargement bloqué",
    lead: "Ce fichier permet à quelqu'un de prendre le contrôle de votre ordinateur.",
    warn: ["Si quelqu'un vous a demandé par téléphone de le télécharger, c'est très probablement une arnaque.", "Raccrochez.", "En cas de doute, contactez SecureeTech au numéro qui figure sur vos documents."]
  },
  arnaque: {
    titre: "Attention : site d'arnaque",
    lead: "Ce site est signalé comme frauduleux. Il peut imiter une banque, un colis ou un service public pour voler vos données.",
    warn: ["N'entrez aucun mot de passe ni numéro de carte.", "Si vous l'avez déjà fait, appelez votre banque au numéro inscrit au dos de votre carte."],
    connu: true
  },
  "faux-ecran": {
    titre: "C'était un faux message de virus",
    lead: "La page qui vient de s'afficher imitait une alerte de sécurité. Nous l'avons fermée.",
    warn: ["Votre ordinateur n'est pas bloqué.", "N'appelez pas le numéro affiché : ce sont des escrocs.", "Si vous avez déjà appelé, raccrochez et contactez SecureeTech au numéro qui figure sur vos documents."]
  },
  blacklist: {
    lead: "Ce site figure dans votre liste de sites bloqués.",
    warn: ["Si vous pensez qu'il s'agit d'une erreur, contactez votre technicien SecureeTech."]
  }
};
const t = TEXTES[motif] || TEXTES.blacklist;

if (t.titre) $("titre").textContent = t.titre;
$("lead").textContent = t.lead;
const liste = document.createElement("ul");
liste.className = "conseils";
for (const c of t.warn) { const li = document.createElement("li"); li.textContent = c; liste.append(li); }
$("warn").append(liste);

function montrerSite(site) { if (site) { $("site").textContent = site; $("site").hidden = false; } }

if (motif === "faux-ecran") $("safe").hidden = true;
if (params.get("site")) montrerSite(params.get("site"));
else if (motif !== "faux-ecran") {
  chrome.runtime.sendMessage({ type: "adresseBloquee" }, (r) => {
    try { montrerSite(new URL(r.url).hostname); } catch (e) { return; }
    $("connu").hidden = !t.connu;
  });
}
$("connuBtn").addEventListener("click", () => { $("connuBtn").hidden = true; $("connuSuite").hidden = false; });
$("ouvrirBtn").addEventListener("click", () => chrome.runtime.sendMessage({ type: "ouvrirQuandMeme" }));

$("backBtn").addEventListener("click", () => {
  if (motif !== "faux-ecran" && history.length > 1) history.back();
  else location.replace("https://www.google.fr");
});

/* compteur « menaces bloquees aujourd'hui » du popup */
(async () => {
  const jour = new Date().toISOString().slice(0, 10);
  const s = await chrome.storage.local.get({ threatsToday: 0, threatsDate: "" });
  await chrome.storage.local.set({ threatsToday: (s.threatsDate === jour ? s.threatsToday : 0) + 1, threatsDate: jour });
})();
