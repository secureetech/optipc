using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

namespace AgentVirtuel
{
    /// <summary>
    /// Réparations qui demandent les droits administrateur. Windows pose sa question une seule fois par session ;
    /// l'aide s'arrête dès que la fenêtre se ferme. Elle n'accepte que les réparations prévues dans le moteur, par leur nom.
    /// </summary>
    internal sealed class Aide : IDisposable
    {
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetNamedPipeClientProcessId(IntPtr h, out uint id);
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool GetNamedPipeServerProcessId(IntPtr h, out uint id);

        NamedPipeServerStream _tuyau;
        StreamReader _lire;
        StreamWriter _ecrire;
        readonly object _verrou = new object();

        public string Appeler(string quoi, string id, string p)
        {
            lock (_verrou)
            {
                try
                {
                    if (_tuyau == null || !_tuyau.IsConnected)
                    {
                        Fermer();
                        var e = Lancer();
                        if (e != null) return e;
                    }
                    _ecrire.WriteLine(Moteur.Json.Serialize(new { quoi, id, p }));
                    var r = _lire.ReadLine();
                    if (r != null) return r;
                    Fermer();
                    return Moteur.Echec("La réparation s'est arrêtée avant la fin.");
                }
                catch (Exception ex) { Program.Noter("Aide", ex); Fermer(); return Moteur.Echec("La réparation s'est arrêtée avant la fin."); }
            }
        }

        string Lancer()
        {
            var nom = "AgentVirtuel_" + Guid.NewGuid().ToString("N");
            _tuyau = new NamedPipeServerStream(nom, PipeDirection.InOut, 1, PipeTransmissionMode.Byte, PipeOptions.Asynchronous);
            Process pr;
            try { pr = Process.Start(new ProcessStartInfo(Application.ExecutablePath, "-aide " + nom + " " + Convert.ToBase64String(Encoding.UTF8.GetBytes(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData)))) { UseShellExecute = true, Verb = "runas" }); }
            catch (System.ComponentModel.Win32Exception)
            {
                Fermer();
                return Moteur.Json.Serialize(new { ok = false, refus = true, dit = "Windows a besoin de votre accord pour cette réparation. Rien n'a été changé." });
            }
            var a = _tuyau.BeginWaitForConnection(null, null);
            if (!a.AsyncWaitHandle.WaitOne(30000)) { Fermer(); return Moteur.Echec("Windows n'a pas lancé la réparation."); }
            _tuyau.EndWaitForConnection(a);
            uint client;
            if (!GetNamedPipeClientProcessId(_tuyau.SafePipeHandle.DangerousGetHandle(), out client) || (pr != null && client != pr.Id)) { Fermer(); return Moteur.Echec("Windows n'a pas lancé la réparation."); }
            _lire = new StreamReader(_tuyau, new UTF8Encoding(false), false, 4096, true);
            _ecrire = new StreamWriter(_tuyau, new UTF8Encoding(false), 4096, true) { AutoFlush = true };
            return null;
        }

        void Fermer() { try { if (_tuyau != null) _tuyau.Dispose(); } catch { } _tuyau = null; _lire = null; _ecrire = null; }
        public void Dispose() { Fermer(); }

        // ── côté administrateur ──
        public static void Servir(string nom)
        {
            try
            {
                using (var t = new NamedPipeClientStream(".", nom, PipeDirection.InOut))
                {
                    t.Connect(15000);
                    // On n'obéit qu'à une fenêtre Agent virtuel SecureeTech : le même fichier que celui-ci.
                    uint s;
                    if (!GetNamedPipeServerProcessId(t.SafePipeHandle.DangerousGetHandle(), out s)) return;
                    using (var pr = Process.GetProcessById((int)s))
                        if (!string.Equals(pr.MainModule.FileName, Process.GetCurrentProcess().MainModule.FileName, StringComparison.OrdinalIgnoreCase)) return;
                    using (var m = new Moteur(true))
                    using (var l = new StreamReader(t, new UTF8Encoding(false), false, 4096, true))
                    using (var e = new StreamWriter(t, new UTF8Encoding(false), 4096, true) { AutoFlush = true })
                    {
                        string x;
                        while ((x = l.ReadLine()) != null)
                        {
                            var d = Moteur.Json.Deserialize<Dictionary<string, object>>(x);
                            e.WriteLine(m.Appeler(Convert.ToString(d["quoi"]), Convert.ToString(d["id"]), Convert.ToString(d["p"])).Replace("\r", "").Replace("\n", " "));
                        }
                    }
                }
            }
            catch (IOException) { }
            catch (Exception ex) { Program.Noter("Aide administrateur", ex); }
        }
    }
}
