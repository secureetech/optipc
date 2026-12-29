# ===== Licence de l'Agent virtuel. Les réparations automatiques demandent une clé « Agent virtuel »,
# ou une clé « tous logiciels ». Diagnostic et conseils restent gratuits.
# Les fonctions ci-dessous (lecture et contrôle du jeton signé) sont recopiées d'OptiPC : app/src/engine/functions.ps1.
function Get-OptiPCPubKeySpki {
    # Cle PUBLIQUE de H2OCONSULTING - FZCO (format standard SPKI/X.509, celle
    # d'un fichier "-----BEGIN PUBLIC KEY-----", sans les lignes BEGIN/END).
    # Elle ne permet que de VERIFIER une licence, jamais d'en fabriquer.
    # La cle privee correspondante reste sur le serveur (variable
    # LICENSE_PRIVATE_KEY dans Railway). Regeneree le 14/09/2026 (2e fois)
    # suite a la perte de la cle precedente avant son installation reussie
    # sur Railway.
    'MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAwKIywxBtJ/gluJ5G/5B1s31wXjH9E9GlJlYv62M3QbFZ7P1WX0smHRfk9EyXjKC7pooYRySKSjaKNBjYWXsNPP9CCshJLQcRIqbiwqg/ZVQg2kXvi6xKlnu3Dm7wzKzUeQvtaALQT2X9V7Hb9hVN43p768ZxSjImRwmbXU6NjEo55OAS1wx/bVhLiBDsAIQSHuGjftCRDnip6SZAn56aFxciF4eACet/SF0Bae44XGg8LWBVxW1e8HkqMenBQqNMEtp2vu4V4Rpvoo6odHrQU8txe7szx7FMH7t0jvpA7ZgUtuhTDDV+Wy15bCrQO2LXjoKS3fHUiCj5OZQcf0J+vQIDAQAB'
}
function ConvertFrom-B64Url($s) {
    $t = ([string]$s).Replace('-','+').Replace('_','/')
    switch($t.Length % 4){ 2 { $t += '==' } 3 { $t += '=' } }
    [Convert]::FromBase64String($t)
}
function New-OptiPCRsaVerifier {
    # PowerShell 5.1 (Windows PowerShell, .NET Framework) et PowerShell 7
    # (.NET moderne) n'exposent pas RSA de la meme facon. Sur du Windows
    # PowerShell 5.1 avec un .NET Framework pas assez recent,
    # ImportSubjectPublicKeyInfo() n'existe carrement pas (confirme le
    # 14/09/2026 sur un poste client : erreur "ne contient pas de methode").
    # On essaie d'abord la methode moderne, puis on retombe sur la
    # reconstruction manuelle du module/exposant RSA (marche partout,
    # y compris sur les tres vieilles versions de .NET Framework).
    $der = [Convert]::FromBase64String((Get-OptiPCPubKeySpki))
    foreach($mode in @('cng','aes','default')){
        try {
            $rsa = $null
            if($mode -eq 'cng'){
                $rsa = New-Object System.Security.Cryptography.RSACng
            } elseif($mode -eq 'aes'){
                $csp = New-Object System.Security.Cryptography.CspParameters 24
                $csp.Flags = [System.Security.Cryptography.CspProviderFlags]::UseMachineKeyStore
                $rsa = New-Object System.Security.Cryptography.RSACryptoServiceProvider $csp
            } else {
                $rsa = [System.Security.Cryptography.RSA]::Create()
            }
            $bytesRead = 0
            $rsa.ImportSubjectPublicKeyInfo($der, [ref]$bytesRead)
            return $rsa
        } catch {}
    }

    # Repli universel : module (n) et exposant (e) RSA extraits une fois
    # pour toutes de la cle publique SPKI ci-dessus, encodes en base64.
    # Ça fonctionne avec RSAParameters sur toutes les versions de .NET,
    # meme les plus anciennes.
    try {
        $modulusB64  = 'wKIywxBtJ/gluJ5G/5B1s31wXjH9E9GlJlYv62M3QbFZ7P1WX0smHRfk9EyXjKC7pooYRySKSjaKNBjYWXsNPP9CCshJLQcRIqbiwqg/ZVQg2kXvi6xKlnu3Dm7wzKzUeQvtaALQT2X9V7Hb9hVN43p768ZxSjImRwmbXU6NjEo55OAS1wx/bVhLiBDsAIQSHuGjftCRDnip6SZAn56aFxciF4eACet/SF0Bae44XGg8LWBVxW1e8HkqMenBQqNMEtp2vu4V4Rpvoo6odHrQU8txe7szx7FMH7t0jvpA7ZgUtuhTDDV+Wy15bCrQO2LXjoKS3fHUiCj5OZQcf0J+vQ=='
        $exponentB64 = 'AQAB'
        $rsaParams = New-Object System.Security.Cryptography.RSAParameters
        $rsaParams.Modulus  = [Convert]::FromBase64String($modulusB64)
        $rsaParams.Exponent = [Convert]::FromBase64String($exponentB64)
        $rsa = [System.Security.Cryptography.RSA]::Create()
        $rsa.ImportParameters($rsaParams)
        return $rsa
    } catch {}

    $null
}
function Test-OptiPCSignatureState($bodyText, $sigBytes) {
    # Renvoie 'valide', 'invalide' ou 'moteur_absent'.
    # Cette distinction est capitale et manquait jusqu'ici : une signature
    # REFUSEE signifie jeton falsifie (on refuse la licence), alors qu'un
    # MOTEUR DE VERIFICATION indisponible (vieux .NET Framework, fournisseur
    # RSA non accessible sous certains comptes Windows) ne dit strictement
    # rien sur le jeton. Les confondre revenait a refuser la licence d'un
    # client qui avait pourtant paye - et dont le poste etait deja consomme
    # cote serveur.
    $rsa = New-OptiPCRsaVerifier
    if(-not $rsa){ return 'moteur_absent' }
    try {
        $data = [Text.Encoding]::UTF8.GetBytes([string]$bodyText)
        $alg  = [System.Security.Cryptography.HashAlgorithmName]::SHA256
        $pad  = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
        if($rsa.VerifyData($data, $sigBytes, $alg, $pad)){ return 'valide' }
        return 'invalide'
    } catch { return 'moteur_absent' }
    finally { try { $rsa.Dispose() } catch {} }
}
function Get-OptiPCEpochNow {
    # ─────────────────────────────────────────────────────────────────────
    # BUG MAJEUR CORRIGE LE 15/09/2026 - la panne "plus rien ne marche".
    # Le code ecrivait :
    #     [int][double]::Parse( (...).TotalSeconds )
    # [double]::Parse lit la chaine AVEC LA LANGUE DE WINDOWS. Sur un
    # Windows FRANCAIS, le separateur decimal est la virgule : la chaine
    # "1789430034.759" produite par PowerShell y est jugee invalide et la
    # methode leve une exception. Read-OptiPCToken plantait donc net, ET
    # UNIQUEMENT UNE FOIS QU'UNE LICENCE VALIDE EXISTAIT sur le poste (sans
    # jeton, la fonction sort avant cette ligne). D'ou le symptome : tant
    # que les cles ne marchaient pas, le logiciel fonctionnait ; des que
    # l'activation a marche, toutes les routes touchant a la licence se
    # sont mises a repondre 500 (etat Pro, controle serveur, mise en
    # quarantaine et suppression des menaces).
    # On ne convertit plus aucun nombre en texte : on demande directement
    # l'heure Unix a .NET.
    # ─────────────────────────────────────────────────────────────────────
    try { return [int][System.DateTimeOffset]::UtcNow.ToUnixTimeSeconds() } catch {}
    try { return [int][Math]::Floor(((Get-Date).ToUniversalTime() - (New-Object DateTime 1970,1,1)).TotalSeconds) } catch {}
    0
}
function Read-OptiPCToken {
    # Lit le jeton stocke, verifie la SIGNATURE, la DATE et l'ORDINATEUR.
    # Tant que ces trois controles ne passent pas, le poste reste en gratuit.
    # Cette fonction ne doit JAMAIS lever d'exception : elle est appelee par
    # l'etat Pro, le controle serveur et les fonctions de securite. Une
    # exception ici mettait hors service toutes ces routes d'un coup.
    try {
    $f = Get-LicenseTokenFile
    if(-not(Test-Path $f)){ return @{valid=$false;reason='absent'} }
    $tok = ''
    try { $tok = ([IO.File]::ReadAllText($f,[Text.Encoding]::UTF8)).Trim() } catch {}
    if(-not $tok -or $tok -notmatch '^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$'){ return @{valid=$false;reason='illisible'} }
    $parts = $tok.Split('.')
    $sigState = 'invalide'
    try { $sigState = Test-OptiPCSignatureState $parts[0] (ConvertFrom-B64Url $parts[1]) } catch { $sigState = 'moteur_absent' }
    if($sigState -eq 'invalide'){
        return @{valid=$false;reason='signature'}
    }
    $p = $null
    try { $p = [Text.Encoding]::UTF8.GetString((ConvertFrom-B64Url $parts[0])) | ConvertFrom-Json } catch {}
    if(-not $p){ return @{valid=$false;reason='contenu'} }
    $now = Get-OptiPCEpochNow
    if($now -gt 0 -and [int]$p.exp -le $now){ return @{valid=$false;reason='expire';payload=$p} }
    $mid = ''
    try { $mid = Get-MachineFingerprint } catch {}
    if($p.mid -and $mid -and ([string]$p.mid -ne [string]$mid)){ return @{valid=$false;reason='autre_ordinateur';payload=$p} }
    @{valid=$true;payload=$p;token=$tok;unverified=($sigState -ne 'valide')}
    } catch {
        @{valid=$false;reason='erreur_locale';error=[string]$_.Exception.Message}
    }
}
function Get-MachineFingerprint {
    # Empreinte stable de l'ordinateur. On combine trois sources car aucune
    # n'est fiable seule : l'UUID SMBIOS est a zero sur certains lots OEM
    # entiers, le MachineGuid change a la reinstallation de Windows, et le
    # numero de serie du volume change au formatage.
    # Le tout est hache : aucun identifiant materiel n'est conserve en clair.
    $parts = @()
    try {
        $u = (Get-CimInstance Win32_ComputerSystemProduct -EA SilentlyContinue).UUID
        if($u -and $u -notmatch '^[0\-]+$' -and $u -ne 'FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF'){ $parts += "U:$u" }
    } catch {}
    try {
        $g = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid -EA SilentlyContinue).MachineGuid
        if($g){ $parts += "G:$g" }
    } catch {}
    try {
        $v = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -EA SilentlyContinue).VolumeSerialNumber
        if($v){ $parts += "V:$v" }
    } catch {}
    if($parts.Count -eq 0){ $parts += "N:$env:COMPUTERNAME-$env:USERNAME" }
    $raw = ($parts -join '|')
    try {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $h = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($raw))
        $sha.Dispose()
        ([BitConverter]::ToString($h) -replace '-','').ToLower()
    } catch {
        ([string]$raw.GetHashCode()).Replace('-','n').PadRight(32,'0')
    }
}
function Get-OptiPCApiBase { 'https://api.secureetech.com' }
function Resolve-OptiPCViaDoH($hostname) {
    # Initialisation paresseuse et DANS la fonction (pas en instruction de
    # premier niveau) : le pool de runspaces de ce logiciel precharge les
    # fonctions individuellement (voir plus bas, "PERFORMANCE : precharger
    # les fonctions") et ignore toute instruction hors fonction - une
    # variable initialisee en dehors d'une fonction ne survivrait pas a ce
    # prechargement.
    if(-not $script:OptiPCDnsCache){ $script:OptiPCDnsCache = @{} }
    $now = Get-Date
    if($script:OptiPCDnsCache.ContainsKey($hostname)){
        $c = $script:OptiPCDnsCache[$hostname]
        if(($now - $c.at).TotalMinutes -lt 10){ return $c.ip }
    }
    $providers = @(
        @{ Uri = "https://1.1.1.1/dns-query?name=$hostname&type=A"; Headers = @{ Accept = 'application/dns-json' } }
        @{ Uri = "https://8.8.8.8/resolve?name=$hostname&type=A";   Headers = @{} }
    )
    foreach($p in $providers){
        try {
            $r = Invoke-RestMethod -Uri $p.Uri -Headers $p.Headers -TimeoutSec 5 -UseBasicParsing
            $ip = $r.Answer | Where-Object { $_.type -eq 1 } | Select-Object -First 1 -ExpandProperty data -EA SilentlyContinue
            if($ip -and $ip -match '^\d{1,3}(\.\d{1,3}){3}$'){
                $script:OptiPCDnsCache[$hostname] = @{ ip = $ip; at = $now }
                return $ip
            }
        } catch {}
    }
    $null
}
function Invoke-OptiPCCurlDirect($url, $method, $bodyObj, $timeoutSec, $ip) {
    $curlCmd = Get-Command curl.exe -EA SilentlyContinue
    if(-not $curlCmd){ return $null }
    $uri = [Uri]$url
    $port = if($uri.Port -gt 0){ $uri.Port } else { 443 }
    $resolveArg = '{0}:{1}:{2}' -f $uri.Host, $port, $ip
    $tmpOut  = [IO.Path]::GetTempFileName()
    $tmpBody = $null
    try {
        $curlArgs = @(
            '--resolve', $resolveArg,
            '-sS', '-X', $(if($method){$method}else{'GET'}),
            '--max-time', [string]$timeoutSec,
            '--tlsv1.2',
            '-o', $tmpOut,
            '-w', 'HTTPSTATUS:%{http_code}'
        )
        if($bodyObj){
            $tmpBody = [IO.Path]::GetTempFileName()
            $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
            [IO.File]::WriteAllText($tmpBody, ($bodyObj | ConvertTo-Json -Compress), $utf8NoBom)
            $curlArgs += @('-H', 'Content-Type: application/json; charset=utf-8', '--data-binary', "@$tmpBody")
        }
        $curlArgs += $url
        $out = & $curlCmd.Source @curlArgs 2>&1
        $exitCode = $LASTEXITCODE
        $body = ''
        try { $body = [IO.File]::ReadAllText($tmpOut, [Text.Encoding]::UTF8) } catch {}
        $code = 0
        if(([string]$out) -match 'HTTPSTATUS:(\d+)'){ $code = [int]$matches[1] }
        if($exitCode -ne 0 -or $code -eq 0){ return $null }  # curl non plus n'a pas pu se connecter : on abandonne le repli
        if($code -ge 200 -and $code -lt 300){
            $data = $null
            try { $data = $body | ConvertFrom-Json } catch {}
            return @{ ok = $true; data = $data }
        }
        $human = ''
        try { $j = $body | ConvertFrom-Json; if($j.message){ $human = [string]$j.message } } catch {}
        return @{ ok = $false; status = $code; error = "HTTP $code"; server = $body; serverMessage = $human }
    } catch {
        $null
    } finally {
        # $tmpBody peut etre $null (requete GET sans corps) : Remove-Item leve
        # une erreur de LIAISON DE PARAMETRE (pas une erreur "normale") si on
        # lui passe $null dans le tableau de chemins, et -ErrorAction ne la
        # supprime pas. On filtre donc les valeurs non-nulles avant l'appel.
        @($tmpOut, $tmpBody) | Where-Object { $_ } | Remove-Item -Force -EA SilentlyContinue
    }
}
function Invoke-OptiPCWeb($url, $method, $bodyObj, $timeoutSec) {
    # TLS 1.2/1.3 : Windows 10/11 en PowerShell 5.1 negocie encore TLS 1.0 par
    # defaut sur certaines configurations, ce qui ferait echouer chaque appel.
    try {
        $sp = [Net.SecurityProtocolType]::Tls12
        try { $sp = $sp -bor [Net.SecurityProtocolType]::Tls13 } catch {}
        [Net.ServicePointManager]::SecurityProtocol = $sp
    } catch {}
    if(-not $timeoutSec){ $timeoutSec = 20 }
    try {
        $p = @{ Uri = $url; Method = $(if($method){$method}else{'GET'}); TimeoutSec = $timeoutSec; UseBasicParsing = $true }
        if($bodyObj){
            $p.Body = ($bodyObj | ConvertTo-Json -Compress)
            $p.ContentType = 'application/json; charset=utf-8'
        }
        # Proxy d'entreprise eventuel : on reprend celui de Windows.
        try {
            $px = [Net.WebRequest]::GetSystemWebProxy().GetProxy([Uri]$url)
            if($px -and $px.AbsoluteUri -ne ([Uri]$url).AbsoluteUri){
                $p.Proxy = $px.AbsoluteUri
                $p.ProxyUseDefaultCredentials = $true
            }
        } catch {}
        $r = Invoke-RestMethod @p
        @{ ok = $true; data = $r }
    } catch {
        $ex = $_.Exception

        # Aucune reponse HTTP recue du tout (par opposition a un code d'erreur
        # renvoye par le serveur) : c'est le signe d'un probleme de connexion
        # ou de DNS local. On tente le repli DNS-over-HTTPS + curl.exe avant
        # d'abandonner - exactement le cas rencontre le 14/09/2026.
        $hasResponse = $false
        try { if($ex.Response){ $hasResponse = $true } } catch {}
        if(-not $hasResponse){
            try {
                $hostName = ([Uri]$url).Host
                $ip = Resolve-OptiPCViaDoH $hostName
                if($ip){
                    $fallback = Invoke-OptiPCCurlDirect $url $method $bodyObj $timeoutSec $ip
                    if($fallback){ return $fallback }
                }
            } catch {}
        }

        # Lecture ROBUSTE du code HTTP et du message renvoye par le serveur.
        # Sans cela, une reponse "cle inconnue" ou "poste deja utilise" etait
        # confondue avec une panne de reseau.
        $code = 0
        $srvMsg = ''
        foreach($try in 1..3){
            try {
                if($try -eq 1 -and $ex.Response){ $code = [int]$ex.Response.StatusCode }
                elseif($try -eq 2 -and $_.PSObject.Properties.Name -contains 'ErrorDetails'){ }
                elseif($try -eq 3 -and $ex.InnerException -and $ex.InnerException.Response){ $code = [int]$ex.InnerException.Response.StatusCode }
            } catch {}
            if($code -gt 0){ break }
        }
        if($code -eq 0){
            # Dernier recours : extraire le code du texte de l'erreur (ex. "(409) Conflict")
            try { if("$($ex.Message)" -match '\((\d{3})\)'){ $code = [int]$matches[1] } } catch {}
        }
        # Corps de la reponse : PowerShell 5.1 le place dans ErrorDetails
        try { if($_.ErrorDetails -and $_.ErrorDetails.Message){ $srvMsg = [string]$_.ErrorDetails.Message } } catch {}
        if(-not $srvMsg){
            try {
                $st = $ex.Response.GetResponseStream()
                if($st){ $srvMsg = (New-Object IO.StreamReader($st)).ReadToEnd() }
            } catch {}
        }
        $human = ''
        try { if($srvMsg){ $j = $srvMsg | ConvertFrom-Json; if($j.message){ $human = [string]$j.message } } } catch {}
        @{ ok = $false; status = $code; error = $ex.Message; server = $srvMsg; serverMessage = $human }
    }
}
$global:VERSION='1.4.0'
function Get-OptiPCVersion { $global:VERSION }
function Licence-Racine { if($env:AGENT_LAD){ $env:AGENT_LAD } else { $env:LOCALAPPDATA } }
function Get-LicenseTokenFile { $global:JETON }
function Licence-Etat {
    if([AgentVirtuel.Win]::Essai -and $env:AGENT_ESSAI -eq '1'){ return @{ok=$true;pro=$true;par='essai'} }
    $r=Licence-Racine
    # L'Agent virtuel a sa propre clé : un jeton d'un autre logiciel ne vaut rien ici.
    $global:JETON="$r\AgentVirtuel\licence.jeton"
    if(Test-Path $global:JETON){
        $t=Read-OptiPCToken
        if($t.valid -and [string]$t.payload.prod -eq 'agent'){ return @{ok=$true;pro=$true;par='agent';fin=([DateTimeOffset]::FromUnixTimeSeconds([long]$t.payload.exp).LocalDateTime.ToString('dd/MM/yyyy'))} }
    }
    @{ok=$true;pro=$false;offre=[bool](Offre-Libre)}
}
# Première réparation offerte : une par ordinateur. Elle n'est comptée que si la réparation a marché.
# Le serveur s'en souvient (réinstaller n'en redonne pas). Sans Internet, on l'accorde quand même : c'est souvent la panne.
function Offre-Fichier { "$(Licence-Racine)\AgentVirtuel\offerte.txt" }
function Offre-Lire { $f=Offre-Fichier; if(Test-Path $f){ ([IO.File]::ReadAllText($f)).Trim() } else { '' } }
function Offre-Ecrire([string]$t){ $f=Offre-Fichier; [void][IO.Directory]::CreateDirectory((Split-Path $f)); [IO.File]::WriteAllText($f,$t) }
function Offre-Serveur([bool]$fin){ Invoke-OptiPCWeb ((Get-OptiPCApiBase)+'/v1/agent/offerte') 'POST' @{machine_id=(Get-MachineFingerprint);fin=$fin} 8 }
function Offre-Libre { (Offre-Lire) -notlike 'finie*' }
function Offre-EnCours { $t=Offre-Lire; if($t -notlike 'cours *'){ return $false }; $h=[long]0; if(-not [long]::TryParse($t.Substring(6),[ref]$h)){ return $false }; $d=((Get-Date).ToUniversalTime().Ticks-$h)/[TimeSpan]::TicksPerHour; $d -ge 0 -and $d -lt 4 }
function Offre-Prendre {
    if(-not (Offre-Libre)){ return Rep $false 'La réparation offerte a déjà servi sur cet ordinateur.' }
    $r=Offre-Serveur $false; if($r.ok -and $r.data.deja){ Offre-Ecrire 'finie envoyee'; return Rep $false 'La réparation offerte a déjà servi sur cet ordinateur.' }
    Offre-Ecrire "cours $((Get-Date).ToUniversalTime().Ticks)"; Rep $true
}
function Offre-Finir { if(Offre-EnCours){ Offre-Ecrire 'finie'; if((Offre-Serveur $true).ok){ Offre-Ecrire 'finie envoyee' } }; Rep $true }
function Licence-Activer([string]$cle){
    $k=$cle.ToUpper().Trim(); if(-not $k){ return Rep $false 'Collez votre clé.' }
    $o=''; try{ $o=[string](Get-CimInstance Win32_OperatingSystem).Caption }catch{}
    $r=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+'/v1/agent/activate') 'POST' @{key=$k;machine_id=(Get-MachineFingerprint);hostname=$env:COMPUTERNAME;os=$o;app_version=$global:VERSION} 25
    if($r.ok -and $r.data.token){ $d="$(Licence-Racine)\AgentVirtuel"; [void][IO.Directory]::CreateDirectory($d); [IO.File]::WriteAllText("$d\licence.jeton",[string]$r.data.token); $e=Licence-Etat; if($e.pro){ $e.dit='Votre clé est activée. Merci !'; return $e }; return Rep $false "La licence reçue n'a pas pu être vérifiée. Écrivez à support@secureetech.com." }
    $m=[string]$r.data.error; if(-not $m){ $m=[string]$r.serverMessage }; if(-not $m -or $m -match '^\w+$'){ $m=if([int]$r.status -gt 0){ "Cette clé est refusée. Vérifiez-la, ou écrivez à support@secureetech.com." }else{ "Je n'arrive pas à joindre SecureeTech. Vérifiez Internet, puis réessayez." } }
    Rep $false $m
}
# Clés OptiPC d'avant la séparation, et clés « tous logiciels » : le serveur donne le jeton de l'Agent virtuel, une demande par jour.
function Licence-Comprise {
    $r=Licence-Racine; $o="$r\OptiPC\license.token"; $v="$r\AgentVirtuel\comprise.txt"
    if(-not (Test-Path $o) -or ((Test-Path $v) -and (Get-Item $v).LastWriteTime -gt (Get-Date).AddDays(-1))){ return }
    $w=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+'/v1/agent/heartbeat') 'POST' @{token=[IO.File]::ReadAllText($o).Trim();app_version=$global:VERSION} 20
    [void][IO.Directory]::CreateDirectory("$r\AgentVirtuel"); if([int]$w.status -gt 0 -or $w.ok){ [IO.File]::WriteAllText($v,'') }
    if($w.ok -and $w.data.token){ [IO.File]::WriteAllText("$r\AgentVirtuel\licence.jeton",[string]$w.data.token) }
}
# Renouvellement discret, tous les trois jours.
function Licence-Renouveler {
    if((Offre-Lire) -eq 'finie' -and (Offre-Serveur $true).ok){ Offre-Ecrire 'finie envoyee' }
    $f="$(Licence-Racine)\AgentVirtuel\licence.jeton"; if(-not (Test-Path $f) -or (Get-Item $f).LastWriteTime -gt (Get-Date).AddDays(-3)){ $e=Licence-Etat; if(-not $e.pro){ Licence-Comprise; $e=Licence-Etat }; return $e }
    $r=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+'/v1/agent/heartbeat') 'POST' @{token=[IO.File]::ReadAllText($f).Trim();app_version=$global:VERSION} 20
    if($r.ok -and $r.data.token){ [IO.File]::WriteAllText($f,[string]$r.data.token) } elseif($r.data.revoked){ Remove-Item $f -Force -EA SilentlyContinue }
    Licence-Etat
}
# Signalement d'un bug, et questions que l'agent n'a pas comprises (sans nom, adresse ni mot de passe).
function Envoyer([string]$chemin,$o){ $h=@{app='agent';version=$global:VERSION;poste=(Get-MachineFingerprint).Substring(0,16)}; foreach($p in $o.PSObject.Properties){ $h[$p.Name]=$p.Value }; $r=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+$chemin) 'POST' $h 25; Rep ([bool]$r.ok) }
function Prix-Agent { try{ $r=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+'/v1/prix') 'GET' $null 12; $p=$r.data.produits.agent; if($p.prix){ return @{ok=$true;prix=[string]$p.prix;periode=[string]$p.periode} } }catch{}; Rep $false }
# Nouvelle version : seulement pour l'agent installé seul. Avec OptiPC, c'est OptiPC qui le met à jour.
function Maj-Agent { $r=Invoke-OptiPCWeb ((Get-OptiPCApiBase)+"/v1/agent/update?version=$global:VERSION&machine=$(Get-MachineFingerprint)") 'GET' $null 15; $seul=[Diagnostics.Process]::GetCurrentProcess().MainModule.FileName -notmatch '\\OptiPC'; @{ok=$true;maj=[bool]($seul -and $r.ok -and $r.data.update_available)} }
# Ce qui reste gratuit : sauver un document, analyser les virus, rallumer la protection, redémarrer.
$global:LIBRES='w_recup','p_ext','analyse','def','redem','disque','remets','fichier','retour','piece'
