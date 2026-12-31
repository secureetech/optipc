"use strict";
/* Faux ecrans de virus : il faut LES TROIS a la fois, pour ne pas alerter sur un article qui parle d'arnaques :
 *  1. un message alarmant,  2. un numero a appeler,  3. un geste qui coince le client (voir alerte-page.js). */
(() => {
  const PEUR = /(virus|trojan|cheval de troie|spyware|logiciel(s)? (espion|malveillant)|malware|infect[ée]|pirat[ée]|hacke|compromis|zeus|ordinateur (a été |est )?(bloqu|verrouill)|(computer|pc) (has been |is )?(blocked|locked|infected)|acc[eè]s (bloqu|refus)|error\s*#?\s*0x|erreur\s*#?\s*0x)/i;
  const MARQUE = /(microsoft|windows|defender|apple|macos|support technique|technical support|assistance technique|s[ée]curit[ée] windows)/i;
  const APPEL = /(appel|contact|call|t[ée]l[ée]phon|composez|joindre)/i;
  const NUMERO = /(\+|00)?\s?(33|32|41|1)?[\s().-]{0,3}(0?[1-9])([\s().-]{0,2}\d{2,3}){3,4}/;
  let geste = false;
  let fini = false;

  function verifier() {
    if (fini || !geste || !document.body) return;
    const t = (document.title + " " + document.body.innerText).slice(0, 20000);
    if (t.length > 12000) return;   // vrai article, forum... : un faux ecran est court
    if (PEUR.test(t) && MARQUE.test(t) && APPEL.test(t) && NUMERO.test(t)) {
      fini = true;
      document.dispatchEvent(new CustomEvent("st-alerte"));
      if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
      chrome.runtime.sendMessage({ type: "fauxEcran" });
    }
  }
  document.addEventListener("st-geste", () => { geste = true; verifier(); setTimeout(verifier, 1500); });
  document.addEventListener("fullscreenchange", () => {
    const e = document.fullscreenElement;
    if (e && e.tagName !== "VIDEO" && !e.querySelector("video")) { geste = true; verifier(); }
  });
})();
