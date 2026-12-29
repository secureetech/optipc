// Fabrique ui/index.html à partir de la fenêtre commune (maquette) et de reel.js. Usage : node construire.js <maquette/index.html>
const fs=require('fs'),D=__dirname+'/';let s=fs.readFileSync(process.argv[2],'utf8');
const r=(a,b,t)=>{const n=typeof a==='string'?s.split(a).length-1:(s.match(new RegExp(a.source,a.flags.includes('g')?a.flags:a.flags+'g'))||[]).length;if(!n||(!t&&n>1))throw Error(n+' fois : '+String(a).slice(0,90));s=typeof a==='string'?s.split(a).join(b):s.replace(a,()=>b)};
const bout=(deb,fin,b)=>{const i=s.indexOf(deb),j=s.indexOf(fin,i);if(i<0||j<0||s.indexOf(deb,i+1)>=0)throw Error('bout '+deb.slice(0,60));s=s.slice(0,i)+b+s.slice(j)};
const police=p=>fs.readFileSync(D+'polices/figtree-latin-'+p+'-normal.woff2').toString('base64');
r(/<link rel="stylesheet"[^>]*>/,'<style>'+[400,600,800].map(p=>`@font-face{font-family:Figtree;font-weight:${p};src:url(data:font/woff2;base64,${police(p)})}`).join('')+'</style>');
r(/<meta name="claude:search"[^>]*>\n/,'');
// le bon thème dès la première ligne : verre le jour, nuit dorée le soir. L'ancien thème de base est retiré.
r('<html lang="fr"><head><meta charset="utf-8">',"<html lang=\"fr\" data-look=\"nuit\"><head><meta charset=\"utf-8\"><script>{const h=new Date().getHours();if(h>=7&&h<19)document.documentElement.dataset.look='verre'}</script>");
r(/:root\{color-scheme:light dark;[^}]*\}\n:root\[data-theme=light\][^\n]*\n/,':root{--mei:#fff}\n');
// une seule fenêtre : ni faux bureau, ni fausse barre
r(/<button id="bur"[\s\S]*?<\/button>/,'');r(/<select id="pc"[^\n]*\n/,'');
r('<form id="f">','<div id="retz"><button id="ret" type="button" hidden><svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2.2" aria-hidden="true"><path d="M8 4 3 9l5 5M3 9h9a5 5 0 0 1 0 8H9"/></svg>Revenir en arrière</button></div>\n<form id="f">');
r('<button>Envoyer</button></form>','<button>Envoyer</button></form>\n<nav id="pied"><button id="bugb">Signaler une erreur</button><button id="licb">Ma licence</button><button id="suib">Nos autres logiciels</button><button id="boub"></button><button id="majb" hidden>Nouvelle version à télécharger</button></nav>');
r('</style></head>',`#fil table+table{margin-top:14px}main,html body main{padding:0!important}#win{width:100%;border-radius:0!important;box-shadow:none;border:0!important;animation:none}#fil>*{width:100%;max-width:640px;margin-inline:auto}#fil>.moi{width:auto;margin-right:max(0px,calc(50% - 320px))}
#pied{display:flex;gap:4px;padding:0 10px 8px;flex-wrap:wrap}#pied button{min-height:36px;border:0;background:none;color:var(--soft);font-size:15px;padding:0 8px;border-radius:8px;text-decoration:underline;text-underline-offset:3px}#pied button:hover{color:var(--ink)}#pied #majb{color:var(--act);font-weight:600;margin-left:auto}form{padding-bottom:4px}
.suite{display:flex;gap:14px;align-items:flex-start}.suite>img,#promo>img{flex:none}.suite .l,#promo .l{margin:0}#promo{position:absolute;right:14px;bottom:128px;z-index:6;width:min(400px,calc(100% - 28px));display:flex;gap:14px;padding:18px 18px 16px;border-radius:20px;background:light-dark(#fff,#1c2026);color:var(--ink);border:1px solid var(--soft);box-shadow:0 18px 50px #0006;animation:vient .3s ease-out}#promo h3{margin:0 34px 4px 0;font-size:1.1em;line-height:1.3}#promo p{margin:0 0 12px}#promo .x{position:absolute;top:8px;right:8px;width:40px;height:40px;border:0;border-radius:12px;background:none;color:var(--soft);font-size:18px}#win{position:relative}
#retz{padding:0 14px;max-width:668px;width:100%;margin:0 auto}#ret{display:inline-flex;align-items:center;gap:8px;min-height:44px;margin:8px 0 2px;padding:0 16px 0 12px;border:1px solid var(--soft);border-radius:14px;background:var(--carte);color:var(--ink);font-weight:600}#ret[hidden]{display:none}#ret:hover{border-color:var(--act)}
.champ{display:block;width:100%;min-height:50px;border:2px solid var(--soft);border-radius:12px;background:var(--carte);color:var(--ink);font:inherit;padding:10px 14px;margin:0 0 12px;resize:vertical}.err{color:var(--act);font-weight:600}.err:empty{display:none}.mini{border:0;background:none;padding:4px 0;color:inherit;text-decoration:underline}
.art{display:block;width:100%;text-align:left;margin:14px 0 0;padding:12px 0 4px;border:0;border-top:1px solid var(--line);background:none;color:var(--act);font-weight:600;text-decoration:underline;text-underline-offset:3px}.art span{display:block;color:var(--soft);font-weight:400;text-decoration:none}.art:hover{color:var(--ink)}</style></head>`);
r(/\$\('bur'\)\.onclick=[^\n]*\n/,'');
bout("$('pc').innerHTML=","// sujet de secours","");
r("$('svi').onclick=suivi;","$('svi').onclick=suivi;\n// vue de l'équipe : Ctrl + Maj + E, jamais affichée au client\naddEventListener('keydown',e=>{if(e.ctrlKey&&e.shiftKey&&e.key.toLowerCase()==='e'){e.preventDefault();equipe()}});");
r("$('win').hidden=false;const el=add(`<h2>Journal","const el=add(`<h2>Journal");
r(' Dans le vrai logiciel, elle sera dans votre CRM.',' Elle s\'ouvre avec Ctrl, Maj et E.');
r("const garderB=()=>{bugs=bugs.slice(0,200);ranger('st-bugs',bugs)};","const garderB=()=>{bugs=bugs.slice(0,200);ranger('st-bugs',bugs);appel('garder','',{bugs,appris,stats})};");
// le lien avec Windows
r("// ===== la conversation : répondre comme",()=>0);
s=s.replace('()=>0',()=>fs.readFileSync(D+'reel.js','utf8').replace('/*FAIT*/{}',()=>fs.readFileSync(D+'fait.json','utf8').trim())+'\n// ===== la conversation : répondre comme');
// ouvrir pour de vrai
bout("// maquette : la fenêtre","const ouvrirPas=","const ouverts=new Set();let nOuv=0;\nconst simul=o=>{const i='o'+(++nOuv);if(!ouverts.has(o)){ouverts.add(o);appel('ouvrir',o.u).then(r=>{if(!r.ok){const e=$(i);if(e)e.innerHTML=/^SecureeTech|OptiPC/.test(o.u)?`<p>${esc(o.u)} n'est pas installé sur cet ordinateur. Vous le trouverez sur secureetech.com.</p>`:\"<p>Windows n'a pas pu l'ouvrir.</p>\"}})}return `<div class=\"fen\" id=\"${i}\"><b>${esc(o.n[0].toUpperCase()+o.n.slice(1))}</b><p>Je viens de l'ouvrir. Regardez derrière ou à côté de cette fenêtre. ${esc(o.f||'')}</p></div>`};\n");
r("u:'chromewebstore.google.com/detail","u:'https://chromewebstore.google.com/detail",1);r("u:'SecureeTech PDF, ouvert sur le bon outil',f:'Le bon outil est affiché.'","u:'SecureeTech PDF',f:''");
r("J'ouvre directement le bon outil.","Je vous l'ouvre.");
// réglages de Windows : seuls les boutons réellement faisables sont montrés
r("${r.o.length?`<p class=\"aide\">Je peux le faire pour vous :</p>","${r.o.some(o=>FAIT.reg.has(r.t+'::'+o))?`<p class=\"aide\">Je peux le faire pour vous :</p>");
r("r.o.map((o,i)=>`<button data-reg=\"${REG.indexOf(r)}\" data-o=\"${i}\">${esc(o)}</button>`)","r.o.map((o,i)=>FAIT.reg.has(r.t+'::'+o)?`<button data-reg=\"${REG.indexOf(r)}\" data-o=\"${i}\">${esc(o)}</button>`:'')");
bout(" if(d.reg){"," if(d.ouvp){",` if(d.reg){const r=REG[+d.reg],o=d.o!=null?r.o[+d.o]:null,m=add(esc(o||'Ouvrir ce réglage'),'moi');noter(o?'Réglage fait':'Raccourci ouvert');
  if(!o){const el=add((/^touches/.test(r.u)?'<p>Appuyez en même temps sur la touche Windows et sur le point.</p>':simul({n:r.n,u:r.u,f:r.f}))+'<div class="l"><button class="oui" data-a="themes">C\\'est bon, autre question</button><button data-lib="1">Je n\\'y arrive pas</button></div>','rep');voir(m);return}
  if(/emojis/.test(o))$('q').focus();const el=add('<p>Je le fais…</p>','rep');voir(m);return void faire('reg',r.t+'::'+o,{},el).then(z=>{el.innerHTML=\`<h2>\${z.ok?"C'est fait":z.refus?"Je n'ai rien changé":"Je n'ai pas réussi"}</h2><p>\${esc(z.dit||(z.ok?o+'. Regardez votre écran.':'Je vous montre le réglage : cliquez ci-dessous.'))}</p><div class="l">\${z.ok&&z.avant?'<button data-avant="1">Remettre comme avant</button>':''}<button data-reg="\${d.reg}">Ouvrir le réglage</button><button class="oui" data-a="themes">J'ai une autre question</button></div>\`;if(!z.ok&&!z.refus)bug('Réglage sans effet',o);})}
 if(d.avant){const m=add(esc(x),'moi');voir(m);return void appel('avant').then(z=>{const el=add(\`<h2>\${esc(z.dit||'')}</h2><div class="l"><button data-lib="1">Chercher autrement</button><button class="oui" data-a="themes">J'ai une autre question</button></div>\`,'rep');})}
`);
// ordres directs
bout(" if(d.ordre){"," if(d.pil)",` if(d.ordre){const m=add(esc(x),'moi');voir(m);if(d.ordre==='non')return void add("<p>D'accord, je ne fais rien.</p>",'rep');return void faire('ord',d.ordre,{},m).then(z=>add(\`<p>\${esc(z.dit||"C'est fait.")}</p>\`,'rep'))}
`);
r("(f[1]==='Remettre le son'&&(PC.muet=0),`<p>${esc(f[1])} : c'est fait.</p><p class=\"aide\">Maquette : rien n'a changé sur votre ordinateur.</p>`)","(faire('ord',f[1]).then(z=>{const e=$('ord'+nOrd);if(e)e.textContent=z.dit||\"C'est fait.\"}),`<p id=\"ord${++nOrd}\">Je le fais…</p>`)");
r("const ordre=q=>","let nOrd=0;const ordre=q=>");
// contrôles réels
r("OptiPC l'enlève en entier, même s'il résiste.","Choisissez le logiciel dans la liste, puis Désinstaller.");
bout("const verifier=async(g,titre)=>","// ===== rapport dans la conversation",`const verifier=async(g,titre)=>{const j=++vjeton,l=controlerG(g),el=add(\`<h2>\${esc(titre)}</h2><p class="aide">Je lis seulement des réglages. Je n'ouvre ni vos documents, ni vos photos, ni vos mails.</p><ul class="ck">\${l.map(c=>\`<li data-k="\${c.k}"><b>…</b><span>\${esc(c.n)}</span></li>\`).join('')}</ul>\`,'rep');
 const s=[];let bons=0,n=0;l.forEach(c=>lireSec(secDe(c)));for(const c of l){await lireSec(secDe(c));if(j!==vjeton)return null;const li=el.querySelector(\`[data-k="\${c.k}"]\`),w=c.att&&c.att(PC);if(!w&&!vuDe(c)){li.remove();continue}n++;const x=w?null:c.t(PC);li.className=w?'':x?'ko':'ok';if(!w&&!x)bons++;li.innerHTML=w?\`<b>Ensuite</b><span>\${esc(c.n)}. \${esc(w)}.</span>\`:x?\`<b>À régler</b><span>\${esc(x.t)}</span>\`:\`<b>Bon</b><span>\${esc(typeof c.ok==='function'?c.ok(PC):c.ok)}</span>\`;if(x&&!s.some(z=>z.x.id===x.id))s.push({c,x});await attendre(60)}
 if(!n)el.innerHTML='<h2>'+esc(titre)+"</h2><p>Je ne peux pas contrôler cela d'ici. Je vais vous poser quelques questions.</p>";
 if(n>3){const ul=el.querySelector('ul'),d=document.createElement('details'),u2=ul.cloneNode(false);d.innerHTML=\`<summary>\${bons===n?\`\${bons} points vérifiés, tout est bon\`:\`\${bons} points sur \${n} sont bons\`}</summary>\`;ul.querySelectorAll('.ok').forEach(x=>u2.append(x));d.append(u2);ul.after(d);if(!ul.children.length)ul.remove()}
 return{el,s,n,bons}};
`);
r("ouvrir(null,'Ordinateur complet',CTRL.length,CTRL.length-n,","ouvrir(null,'Ordinateur complet',v.n,v.bons,");
r(" if(voulu){voulu=0;etat('Rien à régler')"," if(voulu&&v.n){voulu=0;etat('Rien à régler')");
r("(ca||cause(g)&&'')+\"<p>De ce côté, tout est en ordre. Quelques questions pour trouver la suite.</p>\"","v.n?ca+\"<p>De ce côté, tout est en ordre. Quelques questions pour trouver la suite.</p>\":ca||'<p>Commençons.</p>'");
// réparations réelles
bout("const reparer=async k=>","// OptiPC fait l'étape",`const reparer=async k=>{const c=controleDe(k),x=c.t(PC);if(!x||!x.r)return;const id=x.id,[quoi,qi]=AUTREREP[id]||['rep',id],r=await deroule('Réparation en cours',x.r.e,quoi,qi);
 if(r.refus)return refuse(r,\`<button class="oui" data-v="go" data-k="\${k}">Réessayer</button><button data-v="guide" data-k="\${k}">Me guider</button>\`);
 (c.a||[]).forEach(a=>essayes.add(a));if(r.ok&&!r.vu&&id!=='jours')await lireSec(secDe(c),1);const reste=r.vu||id==='jours'?null:c.t(PC),ok=r.ok&&(id==='place'||!reste||reste.id!==id);
 if(!ok){offreFin(0);essai(x.t,0);echecs++;noter('Réparation sans effet');bug('Réparation sans effet',x.t);if(r.piece){const f=add(htmlR(dos)+'<p>'+esc(r.dit)+'</p>'+cartePiece(r.piece),'rep');voir(f);return}return echoue(k,(r.dit&&!r.ok?r.dit+' ':"J'ai revérifié : le souci est toujours là. ")+'Je peux passer à une autre solution.')}
 setTimeout(offreFin,0,1);essai(x.t,1);if(id==='jours'){const f=add('<p class="pas">'+esc(r.dit)+'</p>','rep');voir(f);return}
 if(reste&&reste.id!==id){const el=add(\`<p>C'est réparé. Il reste encore ceci :</p>\${carteSouci({c,x:reste})}\`,'rep');voir(el);return}
 ({impr:['file'],son:['son'],place:['place'],navig:['navig'],web:['net'],heure:['heure']}[k]||[]).forEach(a=>essayes.add(a));
 noter('Réparé automatiquement');fini("C'est fait",r.dit||((k==='impr'||c.g==='imp')?'Imprimez une seule page pour essayer.':k==='son'||c.g==='son'?'Lancez une vidéo pour essayer.':c.g==='word'?'Ouvrez Word pour essayer.':c.g==='mail'?'Regardez si vos mails arrivent et partent.':"J'ai vérifié : ce souci est réglé."),k)};
const lot=async g=>{const L=controlerG(g),bons=()=>{const v=[];for(const c of L){const x=c.att&&c.att(PC)||!vuDe(c)?null:c.t(PC);if(x&&!v.some(z=>z.x.id===x.id))v.push({c,x})}return v},l=bons().filter(z=>z.x.r&&z.x.id!=='jours');if(!l.length)return void add("<p>C'est déjà réparé.</p>",'rep');let rates=0,refus=null;
 const j=++vjeton,li=add(\`<h2>Je répare, puis je revérifie</h2><ul class="ck">\${l.map(z=>\`<li><b>…</b><span>\${esc(z.x.t)}</span></li>\`).join('')}</ul>\`,'rep'),dits=[];voir(li);
 for(let i=0;i<l.length;i++){const z=l[i],e=li.querySelectorAll('li')[i];(z.c.a||[]).forEach(a=>essayes.add(a));let x=z.x,ok=false;e.firstChild.textContent='En cours';
  for(let n=0;x&&x.r&&n<5&&!refus;n++){const id=x.id,[quoi,qi]=AUTREREP[id]||['rep',id],r=await faire(quoi,qi,{},li);if(r.refus){refus=r;break}if(r.dit)dits.push(r.dit);if(!r.ok)break;if(!r.vu)await lireSec(secDe(z.c),1);const y=r.vu||id==='place'?null:z.c.t(PC);if(!y||!y.r){ok=true;break}if(y.id===id)break;x=y}
  if(refus)break;if(!ok){rates++;echecs++;bug('Réparation sans effet',z.x.t)}essai(z.x.t,ok?1:0);e.className=ok?'ok':'ko';e.firstChild.textContent=ok?'Réparé':'Échec'}
 if(refus){li.querySelectorAll('li:not(.ok):not(.ko) b').forEach(b=>b.textContent='Pas fait');return refuse(refus,\`<button class="oui" data-v="lot"\${g?\` data-g="\${g}"\`:''}>Réessayer</button>\`)}
 noter(rates?'Réparé en partie':'Réparé automatiquement');
 const reste=bons().filter(z=>!dos.essais.some(e=>e.t===z.x.t));dos.reste=reste.map(z=>z.x.t);garderD();
 const el=add(\`\${htmlR(dos)}\${dits.length?\`<ul>\${[...new Set(dits)].map(t=>\`<li>\${esc(t)}</li>\`).join('')}</ul>\`:''}\${reste.length?\`<p>Il reste \${reste.length>1?'ces points':'ce point'}. J'ai besoin de vous.</p>\${reste.map(carteSouci).join('')}\`:''}<p class="pas">\${g?'Essayez. Est-ce que cela marche maintenant ?':'Est-ce que tout va bien maintenant ?'}</p><div class="l"><button class="oui" data-v="bon">Oui, ça marche</button><button data-v="rate" data-k="\${g||suite?'act':'libre'}">\${g?"Rien n'a changé":"J'ai encore un souci"}</button></div>\`,'rep');voir(el);};
`);
bout("const faireAct=async()=>","const dejaFait=",`const faireAct=async()=>{const{a}=enAct;if(a.k==='desin'&&!a.p)return choisirProg();if(a.pick){const c=await appel('choisir',a.pick);if(!c.ok)return;if(a.k==='fichierui')return choisirFichier(c.f);a.p={f:c.f}}const ouv=a.url?[a.url,a.f()]:OUVRE[a.k]&&OUVRE[a.k]();let r;
 if(ouv){r=await appel('ouvrir',ouv[0]);r.dit=r.ok?ouv[1]:"Je n'ai pas réussi à l'ouvrir."}else if(a.multi)r=await enSuite(a);else r=await deroule('Réparation en cours',a.e,'act',a.app?'pil':a.fait||a.k,a.p||(a.app?{g:a.app.g}:{g:domaine||'ecran'}));
 if(r.refus)return refuse(r,'<button class="oui" data-v="act">Réessayer</button><button data-v="main">Je préfère le faire moi-même</button>');
 essayes.add(a.k);for(const s in lus)lus[s].h=0;essai(a.t,r.ok?1:0);if(!OUVRE[a.k]&&!a.url)setTimeout(offreFin,0,r.ok&&!r.stop);if(['battetat','gros','ram','desin','force','majlog'].includes(a.k)){noter(a.t);const f=add('<h2>'+(r.ok?esc(a.t):'À savoir')+'</h2><p>'+esc(r.dit||'')+'</p>'+(tab(r.liste).length?'<ul>'+tab(r.liste).map(x=>'<li>'+esc(x)+'</li>').join('')+'</ul>':'')+'<div class="l">'+(a.k==='gros'?'<button data-acc="fond" data-q="propre">Nettoyer le disque</button>':a.k==='desin'?'<button data-acc="listeprog">Désinstaller un autre logiciel</button>':a.k==='ram'&&r.ok&&/prêt/.test(r.dit)?'<button data-acc="fond" data-q="redem">Redémarrer maintenant</button>':'')+'<button class="oui" data-a="themes">Autre question</button></div>','rep');voir(f);return}if(!r.ok&&r.guide){const f=add('<h2>C\\'est l\\'imprimante qui attend</h2><p>'+esc(r.dit)+'</p><div class="l"><button class="oui" data-v="act">C\\'est fait, réessayer</button><button data-acc="aller" data-q="'+esc(r.guide)+'">Me montrer comment</button></div>','rep');voir(f);return}if(!r.ok){echecs++;noter('Réparation sans effet');bug('Réparation sans effet',a.t);if(r.piece){domaine=r.piece;const f=add(htmlR(dos)+'<p>'+esc(r.dit)+'</p>'+cartePiece(r.piece)+'<div class="l"><button data-v="rate" data-k="act" data-n="1">Essayer une autre solution</button></div>','rep');voir(f);return}return echoue('act',r.dit||"Je n'ai pas réussi.")}
 noter('Réparé automatiquement');if(a.k==='redem'){const f=add('<p class="pas">'+esc(r.dit)+'</p>','rep');voir(f);return}if(r.stop){const f=add('<h2>Sauvez d\\'abord vos fichiers</h2><p>'+esc(r.dit)+'</p><div class="l"><button class="oui" data-acc="aller" data-q="sauvegarder mes photos">Comment copier mes fichiers</button><button data-acc="disque">Voir l\\'état du disque</button></div>','rep');voir(f);return}fini("C'est fait",r.dit||'Essayez maintenant.','act',a.o)};
`);
r("s.r.v||'D\\'accord, réparer'","s.r.v||(s.id==='jours'?'C\\'est enregistré, redémarrer':'D\\'accord, réparer')");
// outils officiels : on ouvre la page ou l'outil de Windows
bout("const outilDe=(g,p)=>","// ===== qui parle",`const outilDe=(g,p)=>{const m=g==='imp'&&p.impr&&oImp[p.impr.m]&&MARP[p.impr.m],b={k:'outil',outil:1,v:"Oui, l'ouvrir",m:'Non, continuer',e:[]};
 if(m)return{...b,url:m.u,t:'Essayer la page de la marque',b:\`J'ouvre la page d'aide officielle de \${m.t}. Tapez votre modèle, \${p.impr.n}, puis choisissez l'outil de diagnostic ou de réparation.\`,f:()=>'La page est ouverte. Téléchargez l\\'outil proposé et suivez ses étapes.'};
 if(g==='mail'&&p.mailapp!=='oc')return null;
 if(g==='word'||g==='mail')return{...b,fait:'officeplus',t:'Réparer Office en profondeur',b:"Je lance la réparation complète de Microsoft. Elle remet Word, Excel et Outlook à neuf. Il faut Internet et environ 30 minutes. Vos documents et vos mails restent là. Fermez-les d'abord.",v:'Oui, réparer',e:["Je répare Office en entier"]};
 if(oWin[g])return{...b,url:'ms-settings:troubleshoot',t:"Essayer l'outil de Microsoft",b:\`J'ouvre l'outil de dépannage de Windows. Choisissez \${oWin[g]} dans la liste.\`,f:()=>"L'outil est ouvert. Suivez ce qu'il affiche."};
 return null};
`);
bout(" b:simple?`Pour une souris"," f:()=>g==='imp'?'Une page"," b:simple?`Je cherche d'abord un pilote plus récent dans Windows. S'il n'y en a pas, je remets celui-ci à neuf. ${g==='clav'?'Le clavier':'La souris'} peut s'arrêter quelques secondes.`:`Je cherche le pilote officiel de ${a.n} dans Windows. S'il n'y a rien de plus récent, je remets l'ancien à neuf. ${g==='imp'?\"Laissez l'imprimante allumée.\":g==='ecran'?\"L'écran peut clignoter.\":g==='net'?\"Internet peut s'arrêter une minute.\":''}`,\n e:[`Je cherche le pilote de : ${a.n}`,\"Je l'installe, ou je remets l'ancien à neuf\",\"Je vérifie\"],\n");
// l'extension : on regarde si elle est vraiment là
bout(" if(d.ext){","if(d.s){vjeton++;return suivre"," if(d.ext){const m=add(esc(x),'moi');voir(m);return void lireSec('nav',1).then(()=>add(PC.ko.includes('p_ext')?'<p>Je ne la vois pas encore dans votre navigateur. Vérifiez que vous avez bien cliqué sur Ajouter, puis fermez et rouvrez le navigateur.</p>':'<h2>Parfait !</h2><p>Rouvrez la page qui vous gênait. Si vous avez une autre question, écrivez-la ici.</p>','rep'))}");
s=s.replace(/OPTI=\[[^\]]*\]/,"OPTI=[]");
// pour l'équipe : tout copier d'un coup
r('<button data-app="journal">Voir le journal complet</button>','<button data-app="journal">Voir le journal complet</button><button data-app="copie">Tout copier pour SecureeTech</button>');
r("if(d.app==='journal')return journal();","if(d.app==='journal')return journal();if(d.app==='copie')return void appel('journal').then(z=>navigator.clipboard.writeText((JSON.stringify({pc:PC,bugs,appris,stats,dossiers:dossiers.slice(0,10)},null,1)+'\\n\\n'+(z.dit||'')).replace(/[\\w.+-]+@[\\w-]+\\.\\w+/g,'[mail]'))).then(()=>b.textContent='Copié',()=>b.textContent='Copie impossible');");
r("${d.pts} points vérifiés, ${d.bons} bons.","${d.pts} point${d.pts>1?'s':''} vérifié${d.pts>1?'s':''}, ${d.bons} bon${d.bons>1?'s':''}.");
r("Lancer l'analyse OptiPC","Lancer l'analyse antivirus");
// outils nommés par le client, matériel et achat
r("const bt=repBouton(q);if(bt){bulle=q;return bt.click()}","const bt=repBouton(q);if(bt){bulle=q;return bt.click()}\n if(MAT.test(p)&&!ECHEC.test(p)){const m=add(esc(q),'moi');return conseilMat(m)}\n {const z=pieceDem(q);if(z)return lancerPieceQ(z,q)}\n {const k=outilDem(q);if(k&&!encours)return lancerOutil(k,q)}");
r("if(d.v==='lot')return lot(d.g);","if(d.v==='lot')return lot(d.g);\n if(d.v==='mat')return conseilMat(m);\n if(d.v==='achat'){neuf();pas=null;D.tous();dire(D.lire('acheter un ordinateur'));return voir(m)}");
// base des réponses : celle du serveur si elle est plus récente, sinon celle du logiciel
let ARTL;{const i=s.indexOf('const F=['),j=s.indexOf('];\n',i)+1,F=s.slice(i+8,j);s=s.slice(0,i)+'const F=BASE?BASE.F:'+F+s.slice(j);
 const a=s.indexOf('const Q={'),b=s.indexOf('};',a)+1,Q=s.slice(a+8,b);s=s.slice(0,a)+'const Q=BASE?BASE.Q:'+Q+s.slice(b);
 const c=s.indexOf('const PIDX=['),e=s.indexOf('];\n',c)+1,P=s.slice(c+11,e);s=s.slice(0,c)+'const PIDX=BASE?BASE.PIDX:'+P+s.slice(e);
 const V=+(process.env.BASEV||new Date().toISOString().replace(/\D/g,'').slice(0,12)),L_=ARTL=fs.readFileSync(D+'articles.txt','utf8').trim().split('\n').map(l=>{const[a,b,...c]=l.split('|');return[a,b,c.join('|')]}),B={v:V,min:1,A:ARTL,F:JSON.parse(F),Q:JSON.parse(Q),PIDX:JSON.parse(P)};fs.writeFileSync(D+'base.json',JSON.stringify(B));fs.writeFileSync(D+'base.version',String(V));
 r('<script>\n{\n','<script>/*BASE-EN-LIGNE*/</script>\n<script>\n{\nconst BASE=window.BASE_EN_LIGNE&&window.BASE_EN_LIGNE.v>'+V+'&&window.BASE_EN_LIGNE.F.length>500?window.BASE_EN_LIGNE:null;\n')}
// articles, licence, bug
r("const rp=lireR('st-reprise');",fs.readFileSync(D+'plus.js','utf8').replace('/*ARTICLES*/[]',()=>'BASE&&BASE.A||'+JSON.stringify(ARTL))+'\n'+fs.readFileSync(D+'retour.js','utf8')+'\n'+fs.readFileSync(D+'suite.js','utf8')+'\n'+fs.readFileSync(D+'piece.js','utf8')+'\n'+fs.readFileSync(D+'accel.js','utf8')+"\nconst rp=lireR('st-reprise');");
r("if(!b)return;const d=b.dataset,x=b.textContent;","if(!b)return;const d=b.dataset,x=b.textContent;if(plusClic(d,b))return;retenirEtat();");
r("if(q.split(' ').length>2)tape=q;parle(q)","if(RETOUR.test(plat(q))&&passe.length)return revenir();if(q.split(' ').length>2)tape=q;retenirEtat();parle(q)");
r("s=c&&c.t(PC);\n if(d.v==='tout')","s=c&&c.t(PC);\n if(bloque(d,s))return carteLic(d);\n if(d.v==='tout')");
r("${p.k?'<button data-p=\"-1\">Revenir</button>':''}</div>`;};","${p.k?'<button data-p=\"-1\">Revenir</button>':''}</div>${p.info?'':lienArt(p.t)}`;};");
r("<button data-a=\"themes\">Autre problème</button></div>`,'rep');\n if(r.type==='choix')","<button data-a=\"themes\">Autre problème</button></div>${lienArt('')}`,'rep');\n if(r.type==='choix')");
// ordinateur lent et santé du disque
r("${v.s.map(carteSouci).join('')}${pasca()}`,'rep');noter(v.s.length+","${v.s.map(carteSouci).join('')}${carteG(g)}${pasca()}`,'rep');noter(v.s.length+");
r("if(voulu&&v.n){voulu=0;etat('Rien à régler');const o=","if(rienVu(g,q||derniere,v))return;\n if(voulu&&v.n){voulu=0;etat('Rien à régler');const o=");
r('data-v="guide" data-k="${c.k}">Me guider</button></div></div>`;','data-v="guide" data-k="${c.k}">Me guider</button>${c.k===\'sante\'?\'<button data-acc="disque">Contrôler le disque à fond</button>\':/^i_(moitie|cable)$/.test(c.k)?\'<button data-acc="piece" data-g="imp" data-n="usb1">Vérifier le câble</button>\':\'\'}</div></div>`;');
r('<button data-a="themes">Autre sujet</button></div>`','<button data-acc="fichier">Un fichier ne s\'ouvre pas</button><button data-a="themes">Autre sujet</button></div>`');
r("const el=montre(r);return el};","const el=montre(r);if(r.type==='bilan'&&domaine&&carteG(domaine,1))add(carteG(domaine,1),'rep');return el};");
r("if(d.v==='rate'&&d.k==='libre')","if(d.v==='rate'&&d.k!=='libre'&&!d.n&&sujetP()&&carteG(sujetP(),1)){echecs++;if(!domaine)domaine=sujetP();add(`<h2>${titreG(sujetP())}</h2>${carteG(sujetP(),1)}<div class=\"l\"><button data-v=\"rate\" data-k=\"${d.k||''}\" data-n=\"1\">Voir les autres solutions</button></div>`,'rep');return}\n if(d.v==='rate'&&d.k==='libre')");
// chaque fiche mène d'abord à une réparation quand il y en a une
r("const actFiche=f=>{","const actFiche=f=>{const z=ficheAuto(f);if(z)return z;");
// contrôles supprimés de la démo
s=s.replace(/PCS\.soucis\.hist=[^\n]*?choisirPC\('soucis'\);/,'');
s=s.replace(/Dans la maquette, l'ordinateur est fictif[^\n]*/,'').replace(' (remplace le PC fictif de la maquette)','');if(/maquette/i.test(s))throw Error('reste maquette');
r('</body></html>',"<script>chrome.webview.postMessage({n:0,quoi:'pret',id:'',p:'',adm:''})</script></body></html>");
{const i=s.lastIndexOf('</style>',s.indexOf('<form id="f">'));s=s.slice(0,i)+fs.readFileSync(D+'compact.css','utf8')+s.slice(i)} // petite fenêtre
for(const x of s.matchAll(/<script>([\s\S]*?)<\/script>/g))new Function(x[1]); // arrête tout si le code est cassé
fs.writeFileSync(D+'index.html',s);console.log('fenêtre :',Math.round(s.length/1024),'Ko');
