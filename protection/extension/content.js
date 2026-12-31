"use strict";

/* SecureeTech Protection - content script
 * Pub / cookies, selon les reglages du client.
 * Volontairement leger : la liste de filtres complete reste geree ailleurs. */

const CFG = { blockAds: true, blockCookies: true, enabled: true };

/* Selecteurs cosmetiques basiques pour bandeaux cookies. */
const COOKIE_SELECTORS = [
  "#onetrust-banner-sdk", "#onetrust-consent-sdk", ".ot-sdk-container",
  "#cookie-banner", "#cookie-notice", ".cookie-banner", ".cookie-consent",
  "#didomi-host", ".didomi-popup-container", "#cmpbox", ".cmp-container",
  "#tarteaucitronRoot", ".cc-window", "#axeptio_overlay", ".fc-consent-root"
];

/* Selecteurs cosmetiques basiques pour emplacements publicitaires. */
const AD_SELECTORS = [
  'ins.adsbygoogle', 'iframe[src*="doubleclick.net"]', 'iframe[src*="googlesyndication"]',
  '[id^="google_ads_"]', '[class^="ad-banner"]', '[class*=" ad-banner"]',
  '[class^="ad-slot"]', '[class*=" ad-slot"]', '[id^="banner-ad"]', '.advertisement', '[data-ad-slot]'
];

function hideAll(selectors) {
  for (const sel of selectors) {
    document.querySelectorAll(sel).forEach(el => { el.style.setProperty("display", "none", "important"); });
  }
}

/* Beaucoup de bandeaux cookies figent la page tant qu'on n'a pas repondu : on lui rend le defilement. */
function debloquerDefilement() {
  for (const el of [document.documentElement, document.body]) {
    if (el && getComputedStyle(el).overflowY === "hidden") el.style.setProperty("overflow-y", "auto", "important");
  }
}

function run() {
  if (!CFG.enabled) return;
  if (CFG.blockCookies && document.querySelector(COOKIE_SELECTORS.join(","))) { hideAll(COOKIE_SELECTORS); debloquerDefilement(); }
  if (CFG.blockAds) hideAll(AD_SELECTORS);
}

/* charge les reglages puis observe la page (contenu dynamique) */
chrome.storage.local.get(CFG, (s) => {
  Object.assign(CFG, s);
  run();
  let prevu = false;   // au plus un passage toutes les 300 ms, pour les PC lents
  const obs = new MutationObserver(() => {
    if (prevu) return;
    prevu = true;
    setTimeout(() => { prevu = false; run(); }, 300);
  });
  obs.observe(document.documentElement, { childList: true, subtree: true });
});

/* reagit aux changements de reglages faits depuis le popup */
chrome.storage.onChanged.addListener((changes) => {
  for (const k in changes) if (k in CFG) CFG[k] = changes[k].newValue;
});
