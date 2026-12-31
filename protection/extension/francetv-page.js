"use strict";
/* france.tv : la regie video (FreeWheel) recoit une reponse vide, le programme demarre sans pub. */
(() => {
  const vrai = window.fetch;
  window.fetch = function (cible, ...reste) {
    try {
      const url = String(cible?.url || cible);
      if (new URL(url, location.href).hostname.endsWith(".fwmrm.net")) return Promise.resolve(new Response("", { status: 200 }));
    } catch (e) { /* adresse illisible : on laisse passer */ }
    return vrai.call(this, cible, ...reste);
  };
})();
