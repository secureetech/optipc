// Proposer les autres logiciels SecureeTech. Même fichier dans OptiPC, Agent virtuel, SecureeTech PDF et SecureeTech Recovery.
// Règles (27/12/2026) : jamais avec Premium ou pendant un essai ; un message au plus toutes les deux semaines, tous logiciels
// confondus ; le même logiciel n'est proposé que toutes les six semaines ; rien la première semaine.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using Microsoft.Win32;

namespace SecureeTech.Commun
{
    public sealed class Logiciel
    {
        public string Id, Nom, Court, Titre, Texte, Premium, Page, Telecharger, Achat, Desinstallation;
        /// <summary>Chemin du programme installé, ou null.</summary>
        public string Programme;
        public bool Installe { get { return Programme != null; } }
    }

    public static class Promo
    {
        public const int JoursEntreDeux = 14, JoursMemeLogiciel = 42, JoursAuDebut = 7;
        const string Api = "https://api.secureetech.com/v1/", Site = "https://secureetech.com/";

        static Logiciel[] Catalogue()
        {
            return new[]
            {
                new Logiciel { Id = "agent", Nom = "Agent virtuel", Court = "Trouve la panne et vous guide : imprimante, Internet, mails, son.",
                    Titre = "Un souci avec l'ordinateur ?", Texte = "L'Agent virtuel cherche la panne et vous guide pas à pas. Diagnostic gratuit, et votre première réparation est offerte.",
                    Premium = "Avec sa clé, l'Agent virtuel répare à votre place, autant de fois que nécessaire.",
                    Page = Site + "agent-virtuel/", Telecharger = Api + "agent/download", Achat = Site + "agent-virtuel/#tarifs-agent", Desinstallation = "Agent virtuel" },
                new Logiciel { Id = "optipc", Nom = "OptiPC", Court = "Nettoie, accélère et protège votre ordinateur.",
                    Titre = "Votre ordinateur est lent ?", Texte = "OptiPC enlève les fichiers inutiles, accélère le démarrage et cherche les menaces. Il est gratuit à télécharger.",
                    Premium = "OptiPC Premium nettoie tout seul chaque mois et supprime les menaces trouvées.",
                    Page = Site + "logiciel-optimisation-pc/", Telecharger = Api + "optipc/download", Achat = Site + "logiciel-optimisation-pc/", Desinstallation = "OptiPC" },
                new Logiciel { Id = "pdf", Nom = "SecureeTech PDF", Court = "Lit, modifie, remplit et signe vos PDF.",
                    Titre = "Un PDF à remplir ou à signer ?", Texte = "SecureeTech PDF ouvre, remplit et fusionne vos documents, sans rien imprimer. Il est gratuit à télécharger.",
                    Premium = "Avec Premium, modifiez le texte d'un PDF, signez-le et passez-le en Word.",
                    Page = Site + "secureetech-pdf/", Telecharger = Api + "pdf/download", Achat = Site + "secureetech-pdf/", Desinstallation = "SecureeTech PDF" },
                new Logiciel { Id = "recovery", Nom = "SecureeTech Recovery", Court = "Retrouve les photos et documents effacés.",
                    Titre = "Une photo effacée par erreur ?", Texte = "SecureeTech Recovery cherche vos fichiers supprimés, même après la Corbeille. La recherche est gratuite.",
                    Premium = "Avec Premium, récupérez autant de fichiers que vous voulez.",
                    Page = Site + "secureetech-recovery/", Telecharger = Api + "recovery/download", Achat = Site + "secureetech-recovery/", Desinstallation = "SecureeTech Recovery" },
            };
        }

        /// <summary>Les autres logiciels SecureeTech pour Windows, avec leur état sur cet ordinateur.</summary>
        public static List<Logiciel> Autres(string moi)
        {
            var l = Catalogue().Where(x => x.Id != moi).ToList();
            foreach (var x in l) x.Programme = Chercher(x.Desinstallation);
            return l;
        }

        static string Chercher(string nom)
        {
            const string cle = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall";
            foreach (var h in new[] { RegistryHive.LocalMachine, RegistryHive.CurrentUser })
                foreach (var v in new[] { RegistryView.Registry64, RegistryView.Registry32 })
                    try
                    {
                        using (var b = RegistryKey.OpenBaseKey(h, v))
                        using (var u = b.OpenSubKey(cle))
                        {
                            if (u == null) continue;
                            foreach (var n in u.GetSubKeyNames())
                                using (var k = u.OpenSubKey(n))
                                {
                                    var d = k == null ? null : k.GetValue("DisplayName") as string;
                                    if (d == null || !d.StartsWith(nom, StringComparison.OrdinalIgnoreCase)) continue;
                                    var i = (k.GetValue("DisplayIcon") as string ?? "").Split(',')[0].Trim().Trim('"');
                                    if (i.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) && File.Exists(i)) return i;
                                }
                        }
                    }
                    catch { }
            return null;
        }

        // ── mémoire commune : des dates seulement, dans un dossier que les installateurs ouvrent à tous les comptes du PC ──
        static string _dossier;
        static string Dossier
        {
            get
            {
                if (_dossier != null) return _dossier;
                var commun = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "SecureeTech", "Messages");
                try { if (Directory.Exists(commun)) { using (File.Open(Path.Combine(commun, "dates.txt"), FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.ReadWrite)) { } return _dossier = commun; } } catch { }
                var perso = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SecureeTech");
                try { Directory.CreateDirectory(perso); } catch { }
                return _dossier = perso;
            }
        }
        static Dictionary<string, long> Lire()
        {
            var d = new Dictionary<string, long>();
            try
            {
                foreach (var l in File.ReadAllLines(Path.Combine(Dossier, "dates.txt")))
                { var p = l.Split('='); long v; if (p.Length == 2 && long.TryParse(p[1], out v)) d[p[0]] = v; }
            }
            catch { }
            return d;
        }
        static bool Ecrire(Dictionary<string, long> d)
        {
            try { File.WriteAllLines(Path.Combine(Dossier, "dates.txt"), d.Select(x => x.Key + "=" + x.Value).ToArray()); return true; } catch { return false; }
        }
        static double Jours(Dictionary<string, long> d, string cle, DateTime t)
        {
            long v; if (!d.TryGetValue(cle, out v)) return double.MaxValue;
            var j = (t - new DateTime(v, DateTimeKind.Utc)).TotalDays;
            return j < -1 ? 0 : j;   // horloge reculée : on attend, on ne montre rien de plus
        }

        /// <summary>Le logiciel à proposer maintenant, ou null. À appeler à l'ouverture ; note aussi si ce logiciel-ci est Premium.</summary>
        public static Logiciel Choisir(string moi, bool premium)
        {
            try
            {
                var t = DateTime.UtcNow; var d = Lire(); long v;
                bool change = !d.TryGetValue("premium_" + moi, out v) || v != (premium ? 1 : 0);
                d["premium_" + moi] = premium ? 1 : 0;
                if (!d.ContainsKey("debut")) { d["debut"] = t.Ticks; change = true; }
                if (change && !Ecrire(d)) return null;   // sans mémoire, pas de message : il reviendrait à chaque ouverture
                if (premium || Jours(d, "debut", t) < JoursAuDebut || Jours(d, "dernier", t) < JoursEntreDeux) return null;
                return Autres(moi)
                    .Where(x => !(d.TryGetValue("premium_" + x.Id, out v) && v == 1 && x.Installe) && Jours(d, "vu_" + x.Id, t) >= JoursMemeLogiciel)
                    .OrderByDescending(x => Jours(d, "vu_" + x.Id, t)).ThenBy(x => x.Installe).FirstOrDefault();
            }
            catch { return null; }
        }

        /// <summary>À appeler juste avant d'afficher le message. Faux : un autre logiciel vient d'en montrer un, ou la date n'a pas pu être gardée.</summary>
        public static bool Afficher(string id)
        {
            var d = Lire(); var t = DateTime.UtcNow;
            if (Jours(d, "dernier", t) < JoursEntreDeux) return false;
            d["dernier"] = d["vu_" + id] = t.Ticks;
            return Ecrire(d);
        }

        public static string Texte(Logiciel x) { return x.Installe ? x.Premium : x.Texte; }
        public static string Bouton(Logiciel x) { return x.Installe ? "Voir la version Premium" : "Découvrir gratuitement"; }
        static string Suivi(string url, string moi) { var i = url.IndexOf('#'); var p = "?utm_source=" + moi + "&utm_medium=logiciel"; return i < 0 ? url + p : url.Substring(0, i) + p + url.Substring(i); }
        /// <summary>Adresse ouverte par le bouton du message.</summary>
        public static string Adresse(Logiciel x, string moi) { return Suivi(x.Installe ? x.Achat : x.Page, moi); }

        /// <summary>Ouvre le logiciel s'il est installé, sinon télécharge son installateur dans le navigateur.</summary>
        public static bool Lancer(string id, string moi)
        {
            var x = Autres(moi).FirstOrDefault(y => y.Id == id);
            if (x == null) return false;
            try
            {
                // L'Explorateur lance le logiciel au nom de l'utilisateur, sans les droits administrateur éventuels de celui-ci.
                if (x.Installe) Process.Start("explorer.exe", "\"" + x.Programme + "\"");
                else Process.Start(new ProcessStartInfo(x.Telecharger) { UseShellExecute = true });
                return true;
            }
            catch { return false; }
        }
    }
}
