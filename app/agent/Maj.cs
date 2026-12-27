using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Runtime.InteropServices;
using System.Security.Cryptography.X509Certificates;
using System.Threading;

namespace AgentVirtuel
{
    /// <summary>
    /// Mise à jour sans question (AgentVirtuel.exe -maj), par la tâche planifiée que crée l'installateur, avec le compte système.
    /// Rien n'est fait pendant que le client se sert de l'agent. L'installateur n'est lancé que s'il est signé par H2OCONSULTING.
    /// </summary>
    internal static class Maj
    {
        const string Api = "https://api.secureetech.com/v1/agent/", Ouvert = "Global\\AgentVirtuel_Ouvert";
        /// <summary>Gardé par la fenêtre tant qu'elle est ouverte.</summary>
        public static Mutex Signaler() { try { return new Mutex(false, Ouvert); } catch { return null; } }
        static bool EnCours { get { Mutex m; try { if (!Mutex.TryOpenExisting(Ouvert, out m)) return false; m.Dispose(); return true; } catch (UnauthorizedAccessException) { return true; } catch { return false; } } }

        public static void Lancer()
        {
            var exe = System.Windows.Forms.Application.ExecutablePath;
            // Le téléchargement se fait dans le dossier du logiciel, où seul un administrateur peut écrire.
            var dossier = Path.Combine(Path.GetDirectoryName(exe), "maj");
            if (EnCours) return;
            var v = typeof(Maj).Assembly.GetName().Version.ToString(3);
            string rep;
            using (var w = new WebClient()) rep = w.DownloadString(Api + "update?version=" + v);
            var d = new System.Web.Script.Serialization.JavaScriptSerializer().Deserialize<System.Collections.Generic.Dictionary<string, object>>(rep);
            object o; Version nouvelle;
            if (!d.TryGetValue("update_available", out o) || !true.Equals(o) || !d.TryGetValue("latest", out o) || !Version.TryParse(o as string, out nouvelle) || nouvelle <= new Version(v)) return;
            Directory.CreateDirectory(dossier);
            var f = Path.Combine(dossier, "AgentVirtuel-Setup.exe");
            using (var w = new WebClient()) w.DownloadFile(Api + "download", f);
            if (!Signe(f)) { File.Delete(f); return; }
            if (EnCours) return;
            Process.Start(new ProcessStartInfo(f, "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART") { UseShellExecute = false });
        }

        public static bool Signe(string f)
        {
            var i = new FICHIER { taille = (uint)Marshal.SizeOf(typeof(FICHIER)), chemin = f };
            var p = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(FICHIER)));
            try
            {
                Marshal.StructureToPtr(i, p, false);
                var d = new DONNEES { taille = (uint)Marshal.SizeOf(typeof(DONNEES)), ui = 2, choix = 1, fichier = p, options = 0x80 };
                var a = new Guid("00AAC56B-CD44-11d0-8CC2-00C04FC295EE");
                if (WinVerifyTrust(IntPtr.Zero, ref a, ref d) != 0) return false;
                using (var c = new X509Certificate2(X509Certificate.CreateFromSignedFile(f))) return c.Subject.IndexOf("H2OCONSULTING", StringComparison.OrdinalIgnoreCase) >= 0;
            }
            catch { return false; }
            finally { Marshal.FreeHGlobal(p); }
        }
        [DllImport("wintrust.dll")] static extern int WinVerifyTrust(IntPtr h, ref Guid a, ref DONNEES d);
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct FICHIER { public uint taille; [MarshalAs(UnmanagedType.LPWStr)] public string chemin; public IntPtr h, sujet; }
        [StructLayout(LayoutKind.Sequential)] struct DONNEES { public uint taille; public IntPtr a, b; public uint ui, revocation, choix; public IntPtr fichier; public uint action; public IntPtr etat, url; public uint options, contexte; public IntPtr reglages; }
    }
}
