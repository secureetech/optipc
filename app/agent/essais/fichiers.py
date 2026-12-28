# Fabrique des fichiers bons et cassés pour les essais.
import os,sys,zipfile,subprocess
D=sys.argv[1];w=lambda n,b:open(os.path.join(D,n),'wb').write(b)
pdf=b'%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n'
w('bon.pdf',pdf);w('coupe.pdf',b'%PDF-1.4\n'+b'x'*9000);w('sale.pdf',b'HTTP junk\r\n\r\n'+pdf);w('page.pdf',b'<!DOCTYPE html><html>login</html>');w('protege.pdf',b'%PDF-1.4\n/Encrypt 5 0 R\n%%EOF');w('vide.pdf',b'');w('faux.pdf',b'MZ'+b'0'*50);w('photo.pdf',b'\xff\xd8\xff\xe0'+b'0'*50)
P=os.path.join(D,'bon.zip')
with zipfile.ZipFile(P,'w',zipfile.ZIP_DEFLATED) as z:
    for i in range(5): z.writestr('a%d.txt'%i,os.urandom(3000))
b=open(P,'rb').read();w('coupe.zip',b[:9000]);c=bytearray(b);c[4000]^=255;w('abime.zip',bytes(c))
c=bytearray(b);i=0
while 1:
    i=c.find(b'PK\x01\x02',i)
    if i<0: break
    c[i+8]|=1;i+=4
c[6]|=1;w('mdp.zip',bytes(c))
Q=os.path.join(D,'doc.docx')
with zipfile.ZipFile(Q,'w') as z: z.writestr('[Content_Types].xml','x');z.writestr('word/document.xml','x')
w('coupe.docx',open(Q,'rb').read()[:120])
try: subprocess.run(['tar.exe','-a','-cf',os.path.join(D,'bon.7z'),'--format','7zip','-C',D,'bon.pdf','page.pdf'],check=True)
except Exception as e: print('7z',e)
