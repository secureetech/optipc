"use strict";
/* SecureeTech Protection - anti-pub YouTube, partie executee DANS la page.
 * Retire les pubs des donnees du lecteur avant qu'il ne les lise : la pub ne demarre pas.
 * Le reglage du client est lu dans localStorage (ecrit par youtube.js), seul acces immediat au chargement. */
(() => {
  const actif = () => { try { return localStorage.getItem("st-pub-off") !== "1"; } catch (e) { return true; } };
  const CLES = ["adPlacements", "playerAds", "adSlots", "adBreakHeartbeatParams"];

  function nettoyer(o) {
    if (!o || typeof o !== "object") return o;
    if (Array.isArray(o)) {
      if (o.length < 10) o.forEach((x) => { if (x && x.playerResponse) nettoyer(x.playerResponse); });
      return o;
    }
    for (const k of CLES) if (k in o) delete o[k];
    if (o.playerResponse && typeof o.playerResponse === "object") nettoyer(o.playerResponse);
    // Shorts : retire les videos sponsorisees de la file
    if (Array.isArray(o.entries)) {
      o.entries = o.entries.filter((e) => !e?.command?.reelWatchEndpoint?.adClientParams?.isAd);
    }
    return o;
  }
  const sur = (o) => { try { return actif() ? nettoyer(o) : o; } catch (e) { return o; } };

  // 1. donnees ecrites directement dans la page
  let initial;
  try {
    Object.defineProperty(window, "ytInitialPlayerResponse", {
      configurable: true, enumerable: true,
      get: () => initial,
      set: (v) => { initial = sur(v); }
    });
  } catch (e) { /* deja defini */ }

  // 2. donnees chargees ensuite (video suivante, clic sur une video)
  JSON.parse = new Proxy(JSON.parse, { apply: (f, t, a) => sur(Reflect.apply(f, t, a)) });
  Response.prototype.json = new Proxy(Response.prototype.json, {
    apply: (f, t, a) => Reflect.apply(f, t, a).then(sur)
  });
})();
