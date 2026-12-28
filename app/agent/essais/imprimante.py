# Fausse imprimante HP DeskJet 2710 : SNMP, port 9100 et IPP. Seulement pour les essais.
import sys,socket,threading,http.server,struct
ETAT,RECU=sys.argv[1:3]
def etat():
    try: return open(ETAT,encoding='utf-8-sig').read().strip()
    except Exception: return 'ok'
def L(n): return bytes([n]) if n<128 else bytes([0x82,n>>8,n&255])
def B(t,*x): d=b''.join(x); return bytes([t])+L(len(d))+d
def O(o):
    p=[int(x) for x in o.split('.')]; r=[p[0]*40+p[1]]
    for v in p[2:]:
        t=[v&127]; v>>=7
        while v: t.insert(0,v&127|128); v>>=7
        r+=t
    return bytes(r)
I=lambda v:B(2,v.to_bytes(4,'big',signed=True))
S=lambda s:B(4,s if isinstance(s,bytes) else s.encode())
R='1.3.6.1.2.1.43.11.1.1.'
M={'1.3.6.1.2.1.25.3.5.1.2.1':S(b'\x44'),'1.3.6.1.2.1.25.3.2.1.3.1':S('HP DeskJet 2710')}
for i,(n,c,m,v) in enumerate([('Black Cartridge',3,100,40),('Tri-color Cartridge',3,300,120),('Waste toner',4,100,5),('Drum unit',3,100,1),('Cyan',3,100,-3)],1): M.update({R+'6.1.%d'%i:S(n),R+'4.1.%d'%i:I(c),R+'8.1.%d'%i:I(m),R+'9.1.%d'%i:I(v)})
key=lambda o:[int(x) for x in o.split('.')]

def dec(b):
    r=[b[0]//40,b[0]%40];v=0
    for x in b[1:]:
        v=v<<7|x&127
        if not x&128:r.append(v);v=0
    return '.'.join(map(str,r))
def snmp():
    s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);s.bind(('0.0.0.0',161))
    while 1:
        try:
            d,a=s.recvfrom(2000);i=d.index(b'\x06',18);o=dec(d[i+2:i+2+d[i+1]]);nx=d[13]==0xA1
            if nx:
                c=sorted([k for k in M if key(k)>key(o)],key=key);o=c[0] if c else None
            if o not in M: continue
            v=M[o]
            if o.startswith('1.3.6.1.2.1.25.3.5'): v=S({'vide':b'\x40','bourrage':b'\x04'}.get(etat(),b'\x00'))
            s.sendto(B(0x30,b'\x02\x01\x00',S('public'),B(0xA2,b'\x02\x01\x01\x02\x01\x00\x02\x01\x00',B(0x30,B(0x30,B(6,O(o)),v)))),a)
        except Exception as e: print('snmp',e,file=sys.stderr,flush=True)
def brut():
    s=socket.socket();s.bind(('0.0.0.0',9100));s.listen(20)
    def un(c):
        n=b''
        try:
            while 1:
                d=c.recv(65536)
                if not d: break
                n+=d
        except Exception: pass
        c.close()
        if n: open(RECU,'ab').write(n)
    while 1:
        c,_=s.accept();threading.Thread(target=un,args=(c,),daemon=True).start()
A=lambda t,n,v:bytes([t])+struct.pack('>H',len(n))+n.encode()+struct.pack('>H',len(v))+v
E=lambda n,v,t=0x23:A(t,n,struct.pack('>i',v))
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def do_POST(s):
        if 'content-length' in s.headers: q=s.rfile.read(int(s.headers['content-length']))
        else:
            q=b''
            while 1:
                n=int(s.rfile.readline().strip() or b'0',16)
                if not n: s.rfile.readline();break
                q+=s.rfile.read(n);s.rfile.readline()
        op=struct.unpack('>H',q[2:4])[0];print('ipp',hex(op),len(q),flush=True);u=('ipp://'+s.headers.get('host','x').split(':')[0]+':631/ipp/print').encode()
        b=q[:2]+b'\x00\x00'+q[4:8]+b'\x01'+A(0x47,'attributes-charset',b'utf-8')+A(0x48,'attributes-natural-language',b'fr')
        if op==0x0B:
            b+=b'\x04'+A(0x45,'printer-uri-supported',u)+A(0x44,'uri-security-supported',b'none')+A(0x44,'uri-authentication-supported',b'none')+A(0x42,'printer-name',b'HP DeskJet 2710')+E('printer-state',3)+A(0x44,'printer-state-reasons',b'none')+A(0x44,'ipp-versions-supported',b'1.1')+A(0x44,'',b'2.0')+E('operations-supported',2)+b''.join(E('',x) for x in(4,5,6,8,9,10,11))+A(0x47,'charset-configured',b'utf-8')+A(0x47,'charset-supported',b'utf-8')+A(0x48,'natural-language-configured',b'fr')+A(0x48,'generated-natural-language-supported',b'fr')+A(0x49,'document-format-default',b'application/pdf')+A(0x49,'document-format-supported',b'application/pdf')+A(0x49,'',b'image/pwg-raster')+A(0x49,'',b'image/jpeg')+A(0x22,'printer-is-accepting-jobs',b'\x01')+E('queued-job-count',0,0x21)+A(0x44,'pdl-override-supported',b'attempted')+E('printer-up-time',999,0x21)+A(0x44,'compression-supported',b'none')+A(0x41,'printer-make-and-model',b'HP DeskJet 2710')+A(0x45,'printer-uuid',b'urn:uuid:11111111-2222-3333-4444-555555555555')+A(0x44,'media-default',b'iso_a4_210x297mm')+A(0x44,'media-supported',b'iso_a4_210x297mm')+A(0x44,'sides-supported',b'one-sided')+A(0x44,'sides-default',b'one-sided')+A(0x44,'print-color-mode-supported',b'color')+A(0x44,'',b'monochrome')+A(0x44,'pwg-raster-document-type-supported',b'srgb_8')+A(0x32,'pwg-raster-document-resolution-supported',struct.pack('>iib',300,300,3))+A(0x44,'pwg-raster-document-sheet-back',b'normal')
        elif op in(2,5): b+=b'\x02'+E('job-id',1,0x21)+A(0x45,'job-uri',u+b'/1')+E('job-state',9 if op==2 else 3)+A(0x44,'job-state-reasons',b'none')
        elif op in(6,9): b+=b'\x02'+E('job-id',1,0x21)+E('job-state',9)+A(0x44,'job-state-reasons',b'job-completed-successfully')
        b+=b'\x03';s.send_response(200);s.send_header('content-type','application/ipp');s.send_header('content-length',str(len(b)));s.end_headers();s.wfile.write(b)
    def log_message(*a):pass
class T(http.server.ThreadingHTTPServer): daemon_threads=True
for f in(snmp,brut): threading.Thread(target=f,daemon=True).start()
T(('0.0.0.0',631),H).serve_forever()
