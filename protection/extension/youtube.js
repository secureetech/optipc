"use strict";
/* SecureeTech Protection - anti-pub YouTube, partie extension.
 * Transmet le reglage du client a youtube-page.js, masque les encarts (youtube.css)
 * et, si une pub video passe quand meme, la saute puis remet le son comme avant. */

const REGLAGES = { blockAds: true, enabled: true };
let actif = false;
let etatAvant = null;   // son et vitesse du client avant la pub

function appliquer() {
  actif = !!(REGLAGES.blockAds && REGLAGES.enabled);
  document.documentElement?.toggleAttribute("data-st-pub", actif);
  try {
    if (actif) localStorage.removeItem("st-pub-off");
    else localStorage.setItem("st-pub-off", "1");
  } catch (e) { /* stockage bloque */ }
}

// Rien n'est applique avant d'avoir lu le reglage : sinon « coupe » serait oublie a chaque page.
chrome.storage.local.get(REGLAGES, (s) => { Object.assign(REGLAGES, s); appliquer(); });
chrome.storage.onChanged.addListener((c) => {
  for (const k in REGLAGES) if (c[k]) REGLAGES[k] = c[k].newValue;
  appliquer();
});

function passerPub() {
  const lecteur = document.querySelector(".html5-video-player");
  const video = lecteur?.querySelector("video");
  if (!video) return;
  const pub = actif && lecteur.classList.contains("ad-showing");

  if (!pub) {
    if (etatAvant) { video.muted = etatAvant.muet; video.playbackRate = etatAvant.vitesse; etatAvant = null; }
    return;
  }
  if (!etatAvant) etatAvant = { muet: video.muted, vitesse: video.playbackRate };
  video.muted = true;
  const bouton = lecteur.querySelector(".ytp-skip-ad-button, .ytp-ad-skip-button-modern, .ytp-ad-skip-button");
  if (bouton) bouton.click();
  if (isFinite(video.duration) && video.duration > 0) video.currentTime = video.duration;
}
setInterval(passerPub, 300);
