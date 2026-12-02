"""Test de la desinstallation dans l'interface OptiPC (Chromium + moteur simule).
Verifie qu'il n'y a jamais deux desinstallations en meme temps, que la serie
s'arrete proprement (limite gratuite, moteur occupe) et que rien n'est annonce
comme supprime quand le moteur a refuse.
Lancement : python3 tests/ui_uninstall_test.py"""
import json, sys
from pathlib import Path
from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
UI = HERE.parent / 'src' / 'ui'
# Reprend les reponses simulees du test principal (tout ce qui precede "errors = []").
src = (HERE / 'ui_test.py').read_text(encoding='utf-8').split('\nerrors = []')[0]
sys.argv = [sys.argv[0], '/tmp/optipc_shots_uninst']
ns = {'__file__': str(HERE / 'ui_test.py')}
exec(compile(src, 'ui_test_data', 'exec'), ns)
API = ns['API']

errors, fails = [], []

# Le moteur de desinstallation est simule DANS la page (delai, compteur d'appels simultanes).
MOCK = """
window.__u={mode:'ok',calls:[],active:0,max:0,delay:500};
(function(){
  const real=window.fetch.bind(window);
  window.fetch=function(url,opt){
    const path=String(url).split('?')[0];
    if(path!=='/api/apps/uninstall2'&&path!=='/api/apps/force-uninstall')return real(url,opt);
    const u=window.__u; let name='?';
    try{name=(JSON.parse(opt.body).app||{}).name||'?';}catch(e){}
    u.calls.push(name); u.active++; u.max=Math.max(u.max,u.active);
    const n=u.calls.length;
    let body;
    if(u.mode==='quota'&&n>2)body={ok:false,success:false,premium:true,quota:'uninstall',max:3};
    else if(u.mode==='premium')body={ok:false,success:false,premium:true,quota:'uninstall',max:3};
    else if(u.mode==='busy')body={success:false,busy:true,message:'Une desinstallation est deja en cours'};
    else body={success:true,log:['Desinstalleur officiel termine (code 0)'],message:name+' desinstalle',leftovers:{dirs:[],keys:[],runs:[],count:0,totalSize:'0 o'}};
    return new Promise(res=>setTimeout(()=>{u.active--;res(new Response(JSON.stringify(body),{status:200,headers:{'Content-Type':'application/json'}}));},u.delay));
  };
})();
"""

def handle(route):
    url = route.request.url
    path = url.split('optipc.local', 1)[1].split('?')[0]
    if path.startswith('/api/'):
        route.fulfill(status=200, content_type='application/json', body=json.dumps(API.get(path, {}))); return
    f = UI / (path.lstrip('/') or 'index.html')
    if not f.exists():
        route.fulfill(status=404, body=''); return
    ct = {'.html': 'text/html', '.css': 'text/css', '.js': 'application/javascript', '.png': 'image/png'}.get(f.suffix, 'application/octet-stream')
    route.fulfill(status=200, content_type=ct, body=f.read_bytes())

def check(label, got, want):
    ok = got == want
    print(('  ok    ' if ok else '  ECHEC ') + label + ('' if ok else f' : obtenu {got!r}, attendu {want!r}'))
    if not ok: fails.append(label)

def reset(mode, delay=500):
    pg.evaluate("(a)=>{Object.assign(window.__u,{mode:a[0],calls:[],active:0,max:0,delay:a[1]})}", [mode, delay])
def calls(): return pg.evaluate("window.__u.calls.length")

CONFIRM = "document.getElementById('_mokbtn').click()"
SELECT3 = "document.querySelectorAll('.app-cb').forEach((c,i)=>{c.checked=i<3});updateSel()"
CLOSE = "['_logmodal','_modal','_livelog','_progate'].forEach(i=>{const e=document.getElementById(i);if(e)e.remove()});document.querySelectorAll('.modal-overlay').forEach(e=>e.remove())"

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={'width': 1440, 'height': 900})
    pg.on('pageerror', lambda e: errors.append('PAGEERROR ' + str(e)))
    pg.on('console', lambda m: errors.append('CONSOLE ' + m.text) if m.type == 'error' else None)
    pg.route('https://optipc.local/**', handle)
    pg.add_init_script("window.chrome={webview:{postMessage:function(m){}}};" + MOCK)
    pg.goto('https://optipc.local/index.html'); pg.wait_for_timeout(2000)
    pg.evaluate("closeWelcome()"); pg.evaluate("goSec('apps')"); pg.wait_for_timeout(900)
    nb = pg.evaluate("document.querySelectorAll('.app-cb').length")
    check('liste des logiciels affichee', nb >= 3, True)

    print('Serie de 3 logiciels, avec clics repetes pendant la serie')
    reset('ok', 600)
    pg.evaluate(SELECT3); pg.evaluate("deleteSelectedApps()"); pg.evaluate(CONFIRM)
    pg.wait_for_timeout(250)
    check('bouton de serie desactive pendant la serie', pg.evaluate("document.getElementById('btn-del-sel').disabled"), True)
    # Le client s'impatiente : il relance la serie, une desinstallation simple et une suppression forcee.
    pg.evaluate(SELECT3); pg.evaluate("deleteSelectedApps()"); pg.evaluate(CONFIRM)
    pg.evaluate("uninstallApp(4)"); pg.evaluate(CONFIRM)
    pg.evaluate("forceApp(5)"); pg.evaluate(CONFIRM)
    check('indicateur visible pendant la serie', pg.evaluate("(()=>{const e=document.getElementById('_loadbar');return !!e&&e.style.display!=='none'})()"), True)
    pg.wait_for_timeout(2600)
    check('3 desinstallations lancees, pas une de plus', calls(), 3)
    check('jamais deux en meme temps', pg.evaluate('window.__u.max'), 1)
    check('bilan affiche 3/3', '3/3' in pg.evaluate("(document.getElementById('_logmodal')||{}).innerText||''"), True)
    check('indicateur retire a la fin', pg.evaluate("(()=>{const e=document.getElementById('_loadbar');return !e||e.style.display==='none'||e.style.opacity==='0'})()"), True)
    pg.evaluate(CLOSE)

    print('Une nouvelle desinstallation repart normalement apres la serie')
    reset('ok', 100); pg.wait_for_timeout(500)
    pg.evaluate("uninstallApp(3)"); pg.evaluate(CONFIRM); pg.wait_for_timeout(900)
    check('desinstallation simple lancee', calls(), 1)
    pg.evaluate(CLOSE)

    print('Limite de la version gratuite atteinte au 3e logiciel')
    reset('quota', 100); pg.evaluate("_isPro=false"); pg.wait_for_timeout(400)
    pg.evaluate(SELECT3); pg.evaluate("deleteSelectedApps()"); pg.evaluate(CONFIRM); pg.wait_for_timeout(1500)
    check('serie arretee au refus (3 appels, pas plus)', calls(), 3)
    txt = pg.evaluate("(document.getElementById('_logmodal')||{}).innerText||''")
    check('bilan 2/3 et message de limite', ('2/3' in txt) and ('Limite de la version gratuite' in txt), True)
    pg.evaluate(CLOSE)

    print('Moteur occupe (autre desinstallation en cours)')
    reset('busy', 100); pg.wait_for_timeout(300)
    pg.evaluate(SELECT3); pg.evaluate("deleteSelectedApps()"); pg.evaluate(CONFIRM); pg.wait_for_timeout(900)
    check('serie arretee des le premier refus', calls(), 1)
    pg.evaluate(CLOSE)
    logs_before = pg.evaluate("_logs.length")
    pg.evaluate("uninstallApp(2)"); pg.evaluate(CONFIRM); pg.wait_for_timeout(700)
    check('aucune fenetre « desinstallation terminee » sur refus', pg.evaluate("!!document.getElementById('_logmodal')"), False)
    check('rien d inscrit au rapport sur refus', pg.evaluate("_logs.length"), logs_before)
    pg.evaluate(CLOSE)

    print('Suppression forcee refusee (limite gratuite)')
    reset('premium', 100); pg.wait_for_timeout(300)
    logs_before = pg.evaluate("_logs.length")
    pg.evaluate("forceApp(1)"); pg.evaluate(CONFIRM); pg.wait_for_timeout(900)
    check('journal en direct referme', pg.evaluate("!!document.getElementById('_livelog')"), False)
    check('pas de « Supprime ! » au rapport', pg.evaluate("_logs.length"), logs_before)
    pg.evaluate(CLOSE)
    reset('ok', 100); pg.wait_for_timeout(300)
    pg.evaluate("uninstallApp(0)"); pg.evaluate(CONFIRM); pg.wait_for_timeout(900)
    check('verrou relache apres un refus', calls(), 1)
    b.close()

print('ERREURS JS :', len(errors))
for e in errors[:20]: print('  ', e)
print('RESULTAT :', 'tous les tests passent' if not fails and not errors else f'{len(fails)} ECHEC(S)')
sys.exit(1 if fails or errors else 0)
