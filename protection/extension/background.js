/* SecureeTech Protection - service worker (MV3)
 * Blocage des sites de prise en main a distance + blacklist personnalisee.
 * ------------------------------------------------------------------ */

/* ====== Liste blanche SecureeTech =================================
 * Domaines a NE JAMAIS bloquer, meme quand le blocage a distance est actif.
 * secureetech.com couvre aussi remote.secureetech.com, mesh.secureetech.com
 * et la page client secureetech.com/aide (installation de l'agent MeshCentral).
 * Les sous-domaines sont couverts automatiquement.                   */
const WHITELIST = [
  "secureetech.com"
];
/* ================================================================== */

/* Listes d'arnaques : livrees avec l'extension, completees chaque jour par ce fichier (des noms de sites, aucun code). */
const LISTE_DU_JOUR = "https://raw.githubusercontent.com/secureetech/optipc/protection-listes/arnaques-1.4.json";
const LISTES_ARNAQUES = ["arnaques1", "arnaques2", "arnaques3", "arnaques4"];

/* Fichiers de prise en main a distance, quel que soit le site qui les propose. */
const FICHIERS_DISTANCE = [
  "anydesk", "teamviewer", "rustdesk", "ultraviewer", "supremo", "hoptodesk", "todesk", "aeroadmin", "alpemix", "aa_v[0-9]",
  "getscreen", "screenconnect", "connectwise", "splashtop", "logmein", "gotoassist", "remoteutilities", "iperiusremote", "dwagent", "zohoassist", "deskin"
];

/* Liste integree des outils de prise de controle a distance.
 * Non modifiable par le client (contrairement a sa blacklist perso). */
const REMOTE_ACCESS_DOMAINS = [
  "anydesk.com",
  "teamviewer.com",
  "ultraviewer.net",
  "supremocontrol.com",
  "nanosystems.it",
  "logmein.com",
  "goto.com",
  "gotomypc.com",
  "rustdesk.com",
  "remotepc.com",
  "ammyy.com",
  "aeroadmin.com",
  "getscreen.me",
  "iperius-remote.com",
  "showmypc.com",
  "assist.zoho.com",
  "quicksupport.net",
  "splashtop.com",
  "connectwise.com",
  "screenconnect.com",
  "dwservice.net",
  "litemanager.com",
  "remotedesktop.google.com",
  "helpwire.app",
  "hoptodesk.com",
  "todesk.com",
  "remoteutilities.com",
  "realvnc.com",
  "alpemix.com",
  "deskin.io",
  "distantdesktop.com",
  "anyviewer.com",
  "nomachine.com",
  "islonline.com"
];

const DEFAULTS = {
  enabled: true,            // protection globale
  blockAds: true,           // bloqueur de publicites
  blockCookies: true,       // bannieres cookies
  blockRemote: true,        // blocage prise en main a distance
  blockScam: true,          // sites d'arnaque et faux ecrans de virus
  blacklist: [],            // sites ajoutes par le client
  threatsToday: 0,
  threatsDate: ""           // AAAA-MM-JJ, pour remettre le compteur a zero chaque jour
};

/* --- utilitaires -------------------------------------------------- */

function todayStr() {
  return new Date().toISOString().slice(0, 10);
}

/* nom de domaine propre (accents convertis, sans www ni chemin), ou "" si invalide */
function domainePropre(texte) {
  try {
    const h = new URL("http://" + String(texte).trim().replace(/^https?:\/\//i, "")).hostname.replace(/^www\./, "");
    return h.includes(".") ? h : "";
  } catch (e) { return ""; }
}

async function getState() {
  const s = await chrome.storage.local.get(DEFAULTS);
  // reset quotidien du compteur
  if (s.threatsDate !== todayStr()) {
    s.threatsToday = 0;
    s.threatsDate = todayStr();
    await chrome.storage.local.set({ threatsToday: 0, threatsDate: s.threatsDate });
  }
  return s;
}

/* --- sites bloques (prise en main a distance + liste du client) ---- */
/* Regles appliquees par le navigateur AVANT le chargement : ni la page ni un telechargement
 * direct (AnyDesk.exe...) ne partent. Le compteur est tenu par la page de blocage. */
function regleBlocage(id, condition, site, motif) {
  return {
    id, priority: motif === "arnaque" ? 5 : 10,
    action: { type: "redirect", redirect: { extensionPath: "/block/block.html?site=" + encodeURIComponent(site) + "&reason=" + motif } },
    condition: { ...condition, resourceTypes: ["main_frame"] }
  };
}

// l'une apres l'autre : deux reglages changes coup sur coup ne doivent pas se marcher dessus
let file = Promise.resolve();
function appliquerBlocages() {
  file = file.then(calculerBlocages).catch((e) => console.error("Blocages :", e));
  return file;
}

async function calculerBlocages() {
  const s = await chrome.storage.local.get(DEFAULTS);
  const regles = [];
  const domaines = [];
  const ajouter = (condition, site, motif) => regles.push(regleBlocage(regles.length + 1, condition, site, motif));

  if (s.enabled) {
    for (const d of new Set((s.blacklist || []).map(domainePropre).filter(Boolean))) {
      ajouter({ requestDomains: [d] }, d, "blacklist");
      domaines.push(d);
    }
    if (s.blockRemote) {
      for (const d of REMOTE_ACCESS_DOMAINS) { ajouter({ requestDomains: [d] }, d, "remote"); domaines.push(d); }
      // Zoho Assist est aussi sur zoho.com/assist : bloquer cette page, pas tout Zoho (messagerie...)
      ajouter({ regexFilter: "^https?://(www\\.)?zoho\\.com/([a-z-]+/)?assist([/?]|$)" }, "zoho.com/assist", "remote");
    }
    if (s.blockRemote) {
      for (let i = 0; i < FICHIERS_DISTANCE.length; i += 4) {
        const noms = FICHIERS_DISTANCE.slice(i, i + 4).join("|");
        ajouter({ regexFilter: "^https?://[^?#]*/[^/?#]*(" + noms + ")[^/?#]*\\.(exe|msi|dmg|pkg|zip)([?#]|$)", isUrlFilterCaseSensitive: false }, "", "fichier");
      }
    }
    if (s.blockScam) {
      const { bloquer = [], autoriser = [] } = (await chrome.storage.local.get({ listeJour: {} })).listeJour;
      if (bloquer.length) ajouter({ requestDomains: bloquer }, "", "arnaque");
      // site signale a tort : retire a distance, sans attendre une nouvelle version
      if (autoriser.length) regles.push({ id: regles.length + 1, priority: 6, action: { type: "allow" }, condition: { requestDomains: autoriser, resourceTypes: ["main_frame"] } });
    }
    if (domaines.length) {
      // memes sites appeles depuis une autre page (cadre, script, fichier)
      regles.push({ id: regles.length + 1, priority: 10, action: { type: "block" },
        condition: { requestDomains: domaines, excludedResourceTypes: ["main_frame"] } });
    }
    regles.push({ id: regles.length + 1, priority: 20, action: { type: "allow" },
      condition: { requestDomains: WHITELIST, resourceTypes: ["main_frame", "sub_frame", "script", "xmlhttprequest", "image", "stylesheet", "font", "media", "websocket", "other"] } });
  }
  const anciennes = await chrome.declarativeNetRequest.getDynamicRules();
  await chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds: anciennes.map((r) => r.id), addRules: regles });
}

/* --- listes livrees avec l'extension ------------------------------ */
async function syncListes() {
  const s = await chrome.storage.local.get(DEFAULTS);
  const listes = { ads: s.enabled && s.blockAds, pubs: s.enabled && s.blockAds };
  for (const l of LISTES_ARNAQUES) listes[l] = s.enabled && s.blockScam;
  const noms = Object.keys(listes);
  await chrome.declarativeNetRequest.updateEnabledRulesets({
    enableRulesetIds: noms.filter((n) => listes[n]), disableRulesetIds: noms.filter((n) => !listes[n])
  });
}

/* --- arnaques du jour --------------------------------------------- */
const estDomaine = (d) => typeof d === "string" && /^[a-z0-9._-]{4,253}$/.test(d) && d.includes(".");

async function mettreAJourListe() {
  const { listeDate = 0 } = await chrome.storage.local.get("listeDate");
  if (Date.now() - listeDate < 20 * 3600 * 1000) return;
  try {
    const r = await fetch(LISTE_DU_JOUR, { cache: "no-cache", credentials: "omit" });
    if (!r.ok) return;
    const l = await r.json();
    if (!Array.isArray(l.bloquer) || !Array.isArray(l.autoriser)) return;
    const listeJour = {
      bloquer: l.bloquer.filter((d) => estDomaine(d) && !hoteAutorise(d)).slice(0, 60000),
      autoriser: l.autoriser.filter(estDomaine).slice(0, 5000)
    };
    await chrome.storage.local.set({ listeJour, listeDate: Date.now() });   // relance appliquerBlocages
  } catch (e) { /* pas de connexion : la liste livree continue de proteger */ }
}

function hoteAutorise(h) { return WHITELIST.some((d) => h === d || h.endsWith("." + d)); }

/* --- adresse demandee par chaque onglet, pour la page de blocage --- */
chrome.webNavigation.onBeforeNavigate.addListener((d) => {
  if (d.frameId === 0 && /^https?:/.test(d.url)) chrome.storage.session.set({ ["onglet" + d.tabId]: d.url });
});
chrome.tabs.onRemoved.addListener((id) => { chrome.storage.session.remove("onglet" + id); });

/* « Je connais ce site » : ouvert jusqu'a la fermeture du navigateur seulement */
async function ouvrirQuandMeme(tabId) {
  const cle = "onglet" + tabId;
  const url = (await chrome.storage.session.get(cle))[cle];
  if (!url) return { ok: false };
  const regles = await chrome.declarativeNetRequest.getSessionRules();
  await chrome.declarativeNetRequest.updateSessionRules({ addRules: [{
    id: Math.max(0, ...regles.map((x) => x.id)) + 1, priority: 6, action: { type: "allow" },
    condition: { requestDomains: [new URL(url).hostname], resourceTypes: ["main_frame"] }
  }] });
  await chrome.tabs.update(tabId, { url });
  return { ok: true };
}

/* --- initialisation ---------------------------------------------- */

chrome.runtime.onInstalled.addListener(async () => {
  const cur = await chrome.storage.local.get(DEFAULTS);
  await chrome.storage.local.set({ ...DEFAULTS, ...cur, threatsDate: todayStr() });
  await chrome.storage.local.remove("checkLinks");
  demarrer();
});

chrome.runtime.onStartup.addListener(demarrer);

function demarrer() {
  syncListes();
  appliquerBlocages();
  mettreAJourListe();
  chrome.alarms.create("liste", { periodInMinutes: 360, delayInMinutes: 60 });
}
chrome.alarms.onAlarm.addListener(mettreAJourListe);

chrome.storage.onChanged.addListener((c) => {
  if (c.enabled || c.blockRemote || c.blockScam || c.blacklist || c.listeJour) appliquerBlocages();
  if (c.enabled || c.blockAds || c.blockScam) syncListes();
});

/* --- API pour le popup ------------------------------------------- */

chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  (async () => {
    if (msg.type === "getState") {
      sendResponse(await getState());

    } else if (msg.type === "setToggle") {
      await chrome.storage.local.set({ [msg.key]: msg.value });
      sendResponse({ ok: true });

    } else if (msg.type === "adresseBloquee") {
      const cle = "onglet" + sender.tab.id;
      sendResponse({ url: (await chrome.storage.session.get(cle))[cle] || "" });

    } else if (msg.type === "ouvrirQuandMeme" && sender.frameId === 0 && sender.url?.startsWith(chrome.runtime.getURL("block/"))) {
      sendResponse(await ouvrirQuandMeme(sender.tab.id));

    } else if (msg.type === "fauxEcran" && sender.tab) {
      const s = await getState();
      if (s.enabled && s.blockScam && !hoteAutorise(new URL(sender.url).hostname)) {
        await chrome.tabs.update(sender.tab.id, { url: chrome.runtime.getURL("block/block.html?reason=faux-ecran") });
      }
      sendResponse({ ok: true });

    } else if (msg.type === "addBlacklist") {
      const s = await getState();
      const d = domainePropre(msg.domain || "");
      if (!d) { sendResponse({ ok: false, error: "invalide" }); return; }
      const list = s.blacklist || [];
      if (!list.includes(d)) list.push(d);
      await chrome.storage.local.set({ blacklist: list });
      sendResponse({ ok: true, blacklist: list });

    } else if (msg.type === "removeBlacklist") {
      const s = await getState();
      const list = (s.blacklist || []).filter(x => x !== msg.domain);
      await chrome.storage.local.set({ blacklist: list });
      sendResponse({ ok: true, blacklist: list });
    }
  })();
  return true;   // reponse asynchrone
});
