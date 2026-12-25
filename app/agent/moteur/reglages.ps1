# ===== Réglages de Windows faits à la place du client. Clé : « titre de la fiche::bouton »
function Adv($n,$v){ Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' $n $v }
function Theme($v){ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Reg-Mettre $k 'AppsUseLightTheme' $v; Reg-Mettre $k 'SystemUsesLightTheme' $v; [AgentVirtuel.Win]::Prevenir('ImmersiveColorSet') }
function Pw([string[]]$l){ foreach($x in $l){ [void](Executer 'powercfg.exe' $x) } }
function Loupe($on){ $a=[bool](Get-Process Magnify -EA SilentlyContinue); if($on -and -not $a){ Start-Process magnify.exe } elseif(-not $on -and $a){ [AgentVirtuel.Win]::Touches(0x5B,0x1B) } }
function Capot($v){ Pw "/setacvalueindex scheme_current sub_buttons lidaction $v","/setdcvalueindex scheme_current sub_buttons lidaction $v","/setactive scheme_current" }
function Sortie([string]$r){ $l=@([AgentVirtuel.Son]::Liste(0)|Where-Object{ $_ -match "\|.*($r)" })[0]; if($l){ [AgentVirtuel.Son]::Choisir(($l -split '\|')[0]); Petit-Son; Rep $true "Le son sort par : $(($l -split '\|')[1])." } else { Rep $false "Je ne vois pas cet appareil. Il n'est peut-être pas branché ou allumé." } }
function Police($v){ Reg-Mettre 'HKCU:\Software\Microsoft\Accessibility' 'TextScaleFactor' $v }
$global:REGL=@{
"Changer la résolution de l'écran::Remettre la résolution conseillée"=@{u=$global:REP.e_taille.u}
"Remettre l'écran à l'endroit::Remettre à l'endroit"=@{u={ Rep ([AgentVirtuel.Win]::Redresser()) }}
'Régler la luminosité::Plus clair'=@{u={ Lumiere 20 }}
'Régler la luminosité::Moins clair'=@{u={ Lumiere -20 }}
'Brancher un deuxième écran::Même image partout'=@{u={ Start-Process DisplaySwitch.exe '/clone'; Rep $true }}
'Brancher un deuxième écran::Agrandir le bureau'=@{u={ Start-Process DisplaySwitch.exe '/extend'; Rep $true }}
'Brancher un deuxième écran::Écran principal seulement'=@{u={ Start-Process DisplaySwitch.exe '/internal'; Rep $true }}
"Quand l'écran s'éteint et se met en veille::Attendre 15 minutes"=@{u={ Pw '/change monitor-timeout-ac 15','/change standby-timeout-ac 30'; Rep $true }}
"Quand l'écran s'éteint et se met en veille::Attendre 30 minutes"=@{u={ Pw '/change monitor-timeout-ac 30','/change standby-timeout-ac 60'; Rep $true }}
"Quand l'écran s'éteint et se met en veille::Ne jamais s'éteindre sur secteur"=@{u={ Pw '/change monitor-timeout-ac 0','/change standby-timeout-ac 0'; Rep $true }}
'Ce qui se passe quand je ferme le portable::Mettre en veille'=@{u={ Capot 1; Rep $true }}
'Ce qui se passe quand je ferme le portable::Ne rien faire'=@{u={ Capot 0; Rep $true }}
"L'écran de veille::L'enlever"=@{u={ [AgentVirtuel.Win]::EcranDeVeille($false); Rep $true }}
"Changer le fond d'écran::Remettre l'image de Windows"=@{u={ $f="$env:windir\Web\Wallpaper\Windows\img0.jpg"; Reg-Mettre 'HKCU:\Control Panel\Desktop' 'Wallpaper' $f 'String'; [AgentVirtuel.Win]::Fond($f); Rep (Test-Path $f) }}
'Passer en sombre ou en clair::Mettre en sombre'=@{u={ Theme 0; Rep $true }}
'Passer en sombre ou en clair::Mettre en clair'=@{u={ Theme 1; Rep $true }}
'Remettre les vraies couleurs::Remettre les vraies couleurs'=@{u=$global:REP.e_cont.u}
"Mieux voir avec plus de contraste::Activer le contraste"=@{u={ [AgentVirtuel.Win]::ReglerContraste($true); Rep $true }}
"Mieux voir avec plus de contraste::L'enlever"=@{u={ [AgentVirtuel.Win]::ReglerContraste($false); Rep $true }}
"Changer l'écran de verrouillage::Enlever les publicités et les astuces"=@{u={ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Reg-Mettre $k 'RotatingLockScreenOverlayEnabled' 0; Reg-Mettre $k 'SubscribedContent-338387Enabled' 0; Rep $true }}
'Mes icônes du bureau ont disparu::Réafficher mes icônes'=@{u={ Adv 'HideIcons' 0; Rep (Explorateur-Relancer) }}
'Mes icônes du bureau ont disparu::Remettre Ce PC et la Corbeille'=@{u={ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'; Reg-Mettre $k '{20D04FE0-3AEA-1069-A2D8-08002B30309D}' 0; Reg-Mettre $k '{645FF040-5081-101B-9F08-00AA002F954E}' 0; Rep (Explorateur-Relancer) }}
'Régler la barre du bas::Menu à gauche'=@{u={ Adv 'TaskbarAl' 0; Rep $true }}
'Régler la barre du bas::Menu au milieu'=@{u={ Adv 'TaskbarAl' 1; Rep $true }}
'Cacher la recherche, la météo ou les bulles::Cacher la recherche'=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0; Rep $true }}
'Régler le menu Démarrer::Enlever les suggestions'=@{u={ Pub-Couper; Rep $true }}
'Allumer ou éteindre la loupe::Éteindre la loupe'=@{u={ Loupe $false; Rep $true }}
'Allumer ou éteindre la loupe::Allumer la loupe'=@{u={ Loupe $true; Rep $true }}
"Le clavier sur l'écran::Afficher le clavier"=@{u={ Start-Process osk.exe; Rep $true }}
"L'ordinateur lit l'écran à voix haute::Le faire taire"=@{u={ if(Get-Process Narrator -EA SilentlyContinue){ [AgentVirtuel.Win]::Touches(0x5B,0x11,0x0D); Start-Sleep 2 }; Rep (-not (Get-Process Narrator -EA SilentlyContinue)) }}
"L'ordinateur lit l'écran à voix haute::Le lancer"=@{u={ Start-Process narrator.exe; Rep $true }}
'Aides pour mal entendre::Même son des deux côtés'=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Multimedia\Audio' 'AccessibilityMonoMixState' 1; Rep $true 'Ce sera actif au prochain démarrage.' }}
'Mettre le clavier en français::Remettre en français'=@{u=$global:REP.c_lang.u}
'Les touches qui se bloquent ou qui bippent::Tout désactiver'=@{u=$global:REP.c_aide.u}
'Les majuscules et les chiffres::Enlever les majuscules'=@{u={ if([AgentVirtuel.Win]::Verrou(0x14)){ [AgentVirtuel.Win]::Touches(0x14) }; Rep $true }}
'Les majuscules et les chiffres::Allumer les chiffres'=@{u={ if(-not [AgentVirtuel.Win]::Verrou(0x90)){ [AgentVirtuel.Win]::Touches(0x90) }; Rep $true }}
'Les majuscules et les chiffres::Allumer les chiffres à chaque démarrage'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' 'String'; Rep $true };a={ if(-not (Test-Path 'HKU:')){ New-PSDrive HKU Registry HKEY_USERS -Scope Global|Out-Null }; Set-ItemProperty 'HKU:\.DEFAULT\Control Panel\Keyboard' InitialKeyboardIndicators '2'; Rep $true }}
"Tout ce que j'ai copié::Garder mes copies"=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Clipboard' 'EnableClipboardHistory' 1; Rep $true 'Pour revoir vos copies : touches Windows et V.' }}
'La vitesse de la souris::Plus lente'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Mouse' 'MouseSensitivity' '6' 'String'; [AgentVirtuel.Win]::Souris(6); Rep $true }}
'La vitesse de la souris::Plus rapide'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Mouse' 'MouseSensitivity' '14' 'String'; [AgentVirtuel.Win]::Souris(14); Rep $true }}
'La vitesse de la souris::Double-clic plus facile'=@{u=$global:ACT.souris.u}
'Inverser les boutons de la souris::Bouton principal à gauche'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Mouse' 'SwapMouseButtons' '0' 'String'; [AgentVirtuel.Win]::Boutons($false); Rep $true }}
'Inverser les boutons de la souris::Bouton principal à droite'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Mouse' 'SwapMouseButtons' '1' 'String'; [AgentVirtuel.Win]::Boutons($true); Rep $true }}
'La molette de la souris::Aller moins vite'=@{u={ Reg-Mettre 'HKCU:\Control Panel\Desktop' 'WheelScrollLines' '2' 'String'; [AgentVirtuel.Win]::Molette(2); Rep $true }}
'Choisir par où sort le son::Haut-parleurs'=@{u={ Sortie 'Haut-parleur|Speaker' }}
'Choisir par où sort le son::Casque'=@{u={ Sortie 'Casque|Headphone|Headset|couteurs' }}
'Choisir par où sort le son::Télé ou écran'=@{u={ Sortie 'HDMI|Display|NVIDIA|TV|cran|Digital' }}
"Le volume d'un seul logiciel::Tout remettre au même niveau"=@{u=$global:REP.s_app.u}
'Régler le micro::Monter le micro'=@{u={ if(-not [AgentVirtuel.Son]::Existe(1)){ return Rep $false 'Aucun micro trouvé.' }; [AgentVirtuel.Son]::Regler(1,$false,90); Rep $true "Micro : $([AgentVirtuel.Son]::NomDefaut(1)), à 90 %." }}
'Relier un appareil Bluetooth::Allumer le Bluetooth'=@{u=$global:ACT.blue.u}
"Choisir l'imprimante principale::Empêcher Windows d'en changer"=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' 'LegacyDefaultPrinterMode' 1; Rep $true }}
"Ce qui s'ouvre quand je branche une clé::Ne rien faire"=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers' 'DisableAutoplay' 1; Rep $true }}
"Le mode Avion::L'éteindre"=@{u={ $a=Radio-Mettre 'WiFi' 'On'; [void](Radio-Mettre 'Bluetooth' 'On'); Rep $a }}
'Le VPN::Couper le VPN'=@{u=$global:ACT.vpn.u}
"L'antivirus de Windows::Vérifier et réactiver"=$global:ACT.def
'Autoriser le micro, la caméra ou la position::Autoriser les deux'=@{u={ Autoriser 'microphone' 'Allow'; Autoriser 'webcam' 'Allow'; Rep $true }}
'Autoriser le micro, la caméra ou la position::Tout bloquer'=@{u={ Autoriser 'microphone' 'Deny'; Autoriser 'webcam' 'Deny'; Rep $true }}
"Moins de publicité et d'espionnage dans Windows::Tout couper"=@{u={ Pub-Couper; Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0; Rep $true }}
"Les logiciels qui s'ouvrent à l'allumage::Garder seulement l'utile"=$global:ACT.vite
"Couper les messages dans le coin de l'écran::Tout couper"=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications' 'ToastEnabled' 0; Rep $true }}
"Le mode Jeu::L'activer"=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1; Rep $true }}
'Le mode Jeu::Le couper'=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 0; Rep $true }}
"Mettre l'ordinateur à l'heure::Remettre la bonne heure"=$global:REP.heure
"Mettre l'ordinateur à l'heure::Heure de Paris"=@{a={ Set-TimeZone -Id 'Romance Standard Time'; Rep $true "Il est $((Get-Date).ToString('HH:mm'))." }}
"Voir la version de Windows et le nom de l'ordinateur::Me l'écrire ici"=@{u={ $c=Get-CimInstance Win32_ComputerSystem; $o=Get-CimInstance Win32_OperatingSystem; Rep $true "$($o.Caption -replace 'Microsoft ',''), version $(Reg-Lire 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion'). Ordinateur : $($c.Manufacturer) $($c.Model). Nom : $env:COMPUTERNAME. Mémoire : $([int]($c.TotalPhysicalMemory/1GB)) Go" }}
'La place sur le disque::Faire de la place avec OptiPC'=$global:REP.place
'Mettre les mises à jour en pause::Pause d''une semaine'=@{a={ $k='HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; $d=[DateTime]::UtcNow; $f=$d.AddDays(7).ToString('yyyy-MM-ddTHH:mm:ssZ'); $d=$d.ToString('yyyy-MM-ddTHH:mm:ssZ'); foreach($n in 'PauseUpdatesStartTime','PauseFeatureUpdatesStartTime','PauseQualityUpdatesStartTime'){ Reg-Mettre $k $n $d 'String' }; foreach($n in 'PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime'){ Reg-Mettre $k $n $f 'String' }; Rep $true }}
'Mettre les mises à jour en pause::Reprendre'=@{a={ $k='HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; foreach($n in 'PauseUpdatesStartTime','PauseFeatureUpdatesStartTime','PauseQualityUpdatesStartTime','PauseUpdatesExpiryTime','PauseFeatureUpdatesEndTime','PauseQualityUpdatesEndTime'){ Reg-Oter $k $n }; Rep $true }}
'Les mises à jour de Windows::Chercher et installer'=$global:ACT.maj
"Choisir l'heure du redémarrage::De 8 h à 23 h"=@{a={ $k='HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'; Reg-Mettre $k 'SmartActiveHoursState' 0; Reg-Mettre $k 'ActiveHoursStart' 8; Reg-Mettre $k 'ActiveHoursEnd' 23; Rep $true }}
"Activer Windows::Vérifier l'activation"=$global:ACT.activ
"Se servir de l'ordinateur à distance::Vérifier que c'est bien coupé"=@{u={ $c=(Reg-Lire 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' 'fDenyTSConnections') -eq 1; Rep $true $(if($c){"C'est bien coupé."}else{'Attention : le Bureau à distance est allumé. Coupez-le dans la fenêtre des réglages.'}) }}
'Voir ce qui ralentit::Fermer ce qui est bloqué'=$global:ACT.fige
'Les emojis et les symboles::Ouvrir les emojis'=@{u={ [AgentVirtuel.Win]::Touches(0x5B,0xBE); Rep $true 'Cliquez sur un dessin : il se met dans la case en bas.' }}
'Faire une capture d''écran::Lancer la capture'=@{u={ Start-Process 'ms-screenclip:'; Rep $true 'Entourez avec la souris ce que vous voulez garder.' }}
}
