using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

namespace AgentVirtuel
{
    internal static class Program
    {
        public static readonly string Dossier = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AgentVirtuel");
        const string Signal = "Local\\AgentVirtuel_Afficher";

        [STAThread]
        static void Main(string[] args)
        {
            try { Directory.CreateDirectory(Dossier); } catch { }
            AppDomain.CurrentDomain.UnhandledException += (s, e) => Noter("Processus", e.ExceptionObject as Exception);
            try { System.Net.ServicePointManager.SecurityProtocol |= System.Net.SecurityProtocolType.Tls12; } catch { }

            // Mode « aide » : lancé par la fenêtre après l'accord du client, pour les seules réparations qui demandent les droits administrateur.
            int i = Array.IndexOf(args, "-aide");
            if (i >= 0 && i + 1 < args.Length) 
            {
                // Le compte administrateur peut être différent : la licence se lit chez le client (elle est signée et liée à ce PC).
                try { if (i + 2 < args.Length) Environment.SetEnvironmentVariable("AGENT_LAD", System.Text.Encoding.UTF8.GetString(Convert.FromBase64String(args[i + 2]))); } catch { }
                Aide.Servir(args[i + 1]); return;
            }
#if ESSAI
            // Essai automatique (GitHub) : lit tout, sans rien changer, et écrit le résultat.
            int e0 = Array.IndexOf(args, "-essai");
            if (e0 >= 0 && e0 + 1 < args.Length) { Essai(args[e0 + 1], args.Skip(e0 + 2).ToArray()); return; }
#endif

            if (args.Contains("-maj")) { try { Maj.Lancer(); } catch (Exception ex) { Noter("Mise à jour", ex); } return; }
            if (args.Contains("-bouee")) { Bouee.Lancer(); return; }

            Extraire();
            bool premier;
            using (var mutex = new Mutex(true, "Local\\AgentVirtuel_Instance", out premier))
            {
                if (!premier)
                {
                    try { using (var ev = EventWaitHandle.OpenExisting(Signal)) ev.Set(); } catch { }
                    return;
                }
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
                Application.ThreadException += (s, e) => Noter("Fenêtre", e.Exception);
                var ouvert = Maj.Signaler();
                Demarrer();
                GC.KeepAlive(ouvert); GC.KeepAlive(mutex);
            }
        }

        // Séparé de Main : les bibliothèques WebView2 doivent être extraites avant que ce code soit chargé.
        [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.NoInlining)]
        static void Demarrer()
        {
            using (var ev = new EventWaitHandle(false, EventResetMode.AutoReset, Signal))
            {
                var f = new Fenetre();
                var t = new Thread(() => { while (true) { ev.WaitOne(); try { f.BeginInvoke(new Action(f.Basculer)); } catch { } } }) { IsBackground = true };
                f.Shown += (s, e) => { if (!t.IsAlive) t.Start(); };
                Application.Run(f);
            }
        }

        public static byte[] Ressource(string nom)
        {
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream(nom))
            {
                if (s == null) return null;
                using (var m = new MemoryStream()) { s.CopyTo(m); return m.ToArray(); }
            }
        }

        public static string DossierLib;
        static void Extraire()
        {
            try
            {
                var asm = Assembly.GetExecutingAssembly();
                DossierLib = Path.Combine(Dossier, "bin", asm.GetName().Version.ToString());
                Directory.CreateDirectory(DossierLib);
                foreach (var n in asm.GetManifestResourceNames().Where(n => n.StartsWith("deps/")))
                {
                    var cible = Path.Combine(DossierLib, n.Substring(5));
                    var o = Ressource(n);
                    if (File.Exists(cible) && File.ReadAllBytes(cible).SequenceEqual(o)) continue;
                    File.WriteAllBytes(cible, o);
                }
            }
            catch (Exception ex) { Noter("Extraction", ex); }
            AppDomain.CurrentDomain.AssemblyResolve += (s, e) =>
            {
                var p = Path.Combine(DossierLib, new AssemblyName(e.Name).Name + ".dll");
                return File.Exists(p) ? Assembly.LoadFrom(p) : null;
            };
        }

#if ESSAI
        static void Essai(string sortie, string[] demandes)
        {
            using (var w = new StreamWriter(sortie, false, new System.Text.UTF8Encoding(false)))
            using (var m = new Moteur(Array.IndexOf(demandes, "ADMIN") >= 0))
                foreach (var d in demandes.Where(d => d != "ADMIN"))
                {
                    var p = d.Split(new[] { '|' }, 3); var t = System.Diagnostics.Stopwatch.StartNew();
                    w.WriteLine(p[0] + " " + p[1] + " " + t.ElapsedMilliseconds + "ms " + m.Appeler(p[0], p[1], p.Length > 2 ? p[2] : "") + " (" + t.ElapsedMilliseconds + " ms)"); w.Flush();
                }
        }

#endif
        static readonly object Verrou = new object();
        public static void Noter(string ou, Exception ex) { Noter(ou + " : " + (ex == null ? "?" : ex.ToString())); }
        public static void Noter(string m)
        {
            try
            {
                lock (Verrou)
                {
                    var f = Path.Combine(Dossier, "journal.txt");
                    if (File.Exists(f) && new FileInfo(f).Length > 1000000) File.Delete(f);
                    File.AppendAllText(f, "[" + DateTime.Now.ToString("dd/MM/yyyy HH:mm:ss") + "] " + m + "\r\n");
                }
            }
            catch { }
        }
    }
}
