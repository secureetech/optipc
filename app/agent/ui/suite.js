// ===== les autres logiciels SecureeTech, le message de temps en temps, et la bouée de la barre des tâches
const imgS=x=>`<img src="data:image/png;base64,${x.image}" width="44" height="44" alt="">`;
const montrerSuite=()=>appel('suite','liste').then(r=>{const l=tab(r.l);if(!l.length)return;const el=add(`<h2>Les autres logiciels SecureeTech</h2><p class="aide">Ils sont gratuits à télécharger. Chacun a aussi une version Premium.</p>${l.map(x=>`<div class="souci suite">${imgS(x)}<div><h3>${esc(x.nom)}</h3><p>${esc(x.court)}</p><div class="l"><button${x.installe?'':' class="oui"'} data-suite="${x.id}">${x.installe?'Ouvrir':'Télécharger gratuitement'}</button></div></div></div>`).join('')}`,'rep');voir(el)});
$('suib').onclick=montrerSuite;
const lireBouee=q=>appel('bouee',q||'').then(r=>{$('boub').textContent=r.cachee?'Afficher la bouée':'Cacher la bouée';$('boub').title='La bouée de la barre des tâches';$('boub').dataset.c=r.cachee?1:''});
$('boub').onclick=()=>lireBouee($('boub').dataset.c?'montrer':'cacher');lireBouee();
// un message au plus toutes les deux semaines, tous logiciels confondus, et jamais avec une clé
const promo=async()=>{if(passe.length||fil.children.length>1)return;const lic=await lireLic(),r=await appel('suite','message',{pro:!!lic.pro}),x=r.m;if(!x||passe.length||!(await appel('suite','vu-'+x.id)).ok)return;
 const d=document.createElement('aside');d.id='promo';d.setAttribute('aria-label','Un autre logiciel SecureeTech');d.innerHTML=`<button class="x" aria-label="Fermer">✕</button>${imgS(x)}<div><h3>${esc(x.titre)}</h3><p>${esc(x.texte)}</p><div class="l"><button class="oui">${esc(x.bouton)}</button><button class="non">Plus tard</button></div></div>`;
 const fermer=()=>d.remove();d.querySelector('.x').onclick=d.querySelector('.non').onclick=fermer;d.querySelector('.oui').onclick=()=>{appel('ouvrir',x.url);fermer()};$('win').append(d)};
setTimeout(promo,6000);
