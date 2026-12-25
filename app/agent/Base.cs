using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Text;
using System.Threading.Tasks;

namespace AgentVirtuel
{
    /// <summary>
    /// Les réponses et les questions viennent du serveur quand elles sont plus récentes que celles du logiciel.
    /// Elles servent au lancement suivant et marchent sans Internet. Ce sont des textes : les réparations, elles, restent dans le logiciel.
    /// </summary>
    internal static class Base
    {
        const string Adresse = "https://api.secureetech.com/v1/agent/base";
        const int Format = 1;
        static readonly string Fichier = Path.Combine(Program.Dossier, "base.json"), Essai = Path.Combine(Program.Dossier, "base.essai");

        public static byte[] Page()
        {
            var html = Encoding.UTF8.GetString(Program.Ressource("ui/index.html"));
            try
            {
                // La page n'a pas confirmé son ouverture la dernière fois : cette base est mauvaise, on l'enlève.
                if (File.Exists(Essai)) { File.Delete(Fichier); File.Delete(Essai); }
                if (File.Exists(Fichier))
                {
                    var b = File.ReadAllText(Fichier);
                    if (Version(b) > Interne()) { File.WriteAllText(Essai, ""); html = html.Replace("/*BASE-EN-LIGNE*/", "window.BASE_EN_LIGNE=" + b.Replace("<", "\\u003c") + ";"); }
                }
            }
            catch (Exception ex) { Program.Noter("Base", ex); }
            return Encoding.UTF8.GetBytes(html);
        }
        public static void Prete() { try { File.Delete(Essai); } catch { } }

        public static void Chercher()
        {
            Task.Run(() =>
            {
                try
                {
                    var actuel = Interne();
                    if (File.Exists(Fichier)) actuel = Math.Max(actuel, Version(File.ReadAllText(Fichier)));
                    var q = (HttpWebRequest)WebRequest.Create(Adresse + "?v=" + actuel);
                    q.Timeout = 20000; q.AllowAutoRedirect = false; q.AutomaticDecompression = DecompressionMethods.GZip; q.UserAgent = "AgentVirtuel";
                    using (var r = (HttpWebResponse)q.GetResponse())
                    {
                        if (r.StatusCode != HttpStatusCode.OK) return;
                        using (var s = new StreamReader(r.GetResponseStream(), Encoding.UTF8))
                        {
                            var b = s.ReadToEnd();
                            if (b.Length > 100000 && b.Length < 20000000 && Version(b) > actuel) File.WriteAllText(Fichier, b);
                        }
                    }
                }
                catch (WebException) { }
                catch (Exception ex) { Program.Noter("Base en ligne", ex); }
            });
        }

        static long Interne() { return long.Parse(Encoding.UTF8.GetString(Program.Ressource("base.version")).Trim()); }
        static long Version(string json)
        {
            var d = Moteur.Json.Deserialize<Dictionary<string, object>>(json);
            return Convert.ToInt32(d["min"]) <= Format && d.ContainsKey("F") && d.ContainsKey("Q") && d.ContainsKey("PIDX") ? Convert.ToInt64(d["v"]) : 0;
        }
    }
}
