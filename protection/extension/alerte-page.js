"use strict";
/* Faux ecrans de virus, partie executee dans la page : repere les gestes qui servent a coincer
 * le client (plein ecran, clavier verrouille, fenetres a repetition, sortie empechee) et les signale a alerte.js. */
(() => {
  let alerte = false;
  let fenetres = 0;
  const signaler = (geste) => document.dispatchEvent(new CustomEvent("st-geste", { detail: geste }));
  const suivre = (objet, nom, geste) => {
    const vrai = objet?.[nom];
    if (typeof vrai !== "function") return;
    objet[nom] = new Proxy(vrai, { apply(f, ceci, args) { geste(ceci); return Reflect.apply(f, ceci, args); } });
  };
  const pleinEcran = (el) => { if (!el?.querySelector?.("video") && el?.tagName !== "VIDEO") signaler("plein-ecran"); };
  suivre(Element.prototype, "requestFullscreen", pleinEcran);
  suivre(Element.prototype, "webkitRequestFullscreen", pleinEcran);
  suivre(Element.prototype, "requestPointerLock", () => signaler("souris"));
  if (navigator.keyboard) suivre(Object.getPrototypeOf(navigator.keyboard), "lock", () => signaler("clavier"));
  for (const nom of ["alert", "confirm", "prompt"]) suivre(window, nom, () => { if (++fenetres >= 2) signaler("fenetres"); });

  // premier inscrit, donc premier servi : une fois l'alerte donnee, la page ne peut plus retenir le client
  window.addEventListener("beforeunload", (e) => { if (alerte) e.stopImmediatePropagation(); else if (window.onbeforeunload) signaler("sortie"); }, true);
  document.addEventListener("st-alerte", () => { alerte = true; });
})();
