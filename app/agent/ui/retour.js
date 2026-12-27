// ===== revenir en arrière : avant chaque réponse du client, on garde la conversation et l'état du moteur.
// Une réparation faite ne se défait pas : on ne remonte donc jamais avant elle.
const passe=[];let repare=0,quandP=0;
const majRet=()=>{$('ret').hidden=!passe.length||repare>0};
const retenirEtat=()=>{if(Date.now()-quandP<60)return;quandP=Date.now();
 passe.push({n:[...fil.children].map(e=>[e,e.innerHTML]),d:JSON.stringify(D.exporter()),pas:pas&&{...pas},file:[...file],raisons,derniere,derniereQ,echecs,voulu,dos,ids:dossiers.map(x=>x.id),suite,domaine,enAct,essayes:new Set(essayes),vus:new Set(vus),incompris,offert});if(passe.length>40)passe.shift();majRet()};
const oublierPasse=()=>{passe.length=0;majRet()};
const revenir=()=>{const p=passe.pop();if(!p||repare)return majRet();vjeton++;bulle=echo=tape='';
 fil.replaceChildren(...p.n.map(([e,h])=>{if(e.innerHTML!==h)e.innerHTML=h;return e}));
 D.importer(JSON.parse(p.d));({pas,file,raisons,derniere,derniereQ,echecs,voulu,dos,suite,domaine,enAct,essayes,vus,incompris,offert}=p);
 dossiers=dossiers.filter(x=>p.ids.includes(x.id)||x.essais.length);garderD();if(pas)garderPas();else ranger('st-reprise',null);
 noter('Retour en arrière');majRet();const el=[...fil.children].reverse().find(e=>e.querySelector('button'))||fil.lastElementChild;if(el)voir(el);$('q').focus({preventScroll:true})};
const RETOUR=/^(je me suis tromp\w*|(revenir|retourner|retour|je veux revenir|reviens|revenez) (en |a l )?(arriere|avant)|en arriere|retour|question (precedente|d avant)|c est pas ca que je voulais( dire)?|mauvaise reponse|je voulais (dire|cliquer) autre chose)( .{0,16})?$/;
$('ret').onclick=revenir;
