using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace AgentVirtuel
{
    internal sealed class Fenetre : Form
    {
        const string Hote = "agent.local";
        readonly WebView2 _web = new WebView2 { Dock = DockStyle.Fill, DefaultBackgroundColor = Fond() };
        readonly Lazy<Moteur> _moteur = new Lazy<Moteur>(() => new Moteur(false));
        readonly Aide _aide = new Aide();
        CoreWebView2Environment _env;

        // Même couleur que la page, pour ne rien voir d'autre à l'ouverture : clair de 7 h à 19 h, noir ensuite.
        static Color Fond() { int h = DateTime.Now.Hour; return h >= 7 && h < 19 ? Color.FromArgb(247, 217, 196) : Color.FromArgb(15, 17, 20); }

        public Fenetre()
        {
            Text = "Agent virtuel SecureeTech";
            using (var s = new MemoryStream(Program.Ressource("agent.ico"))) Icon = new Icon(s);
            AutoScaleMode = AutoScaleMode.Dpi;
            StartPosition = FormStartPosition.Manual;
            var z = Screen.PrimaryScreen.WorkingArea;
            float d = DeviceDpi / 96f;
            int l = Math.Min((int)(600 * d), z.Width), h = Math.Min((int)(860 * d), z.Height - 20);
            MinimumSize = new Size(Math.Min((int)(380 * d), z.Width), Math.Min((int)(480 * d), z.Height));
            Bounds = new Rectangle(z.Left + (z.Width - l) / 2, z.Top + (z.Height - h) / 2, l, h);
            BackColor = Fond();
            Controls.Add(_web);
            Load += async (s, e) => await Ouvrir();
            FormClosed += (s, e) => { _aide.Dispose(); if (_moteur.IsValueCreated) Task.Run(() => _moteur.Value.Dispose()).Wait(1500); };
            Raccourci();
        }

        // Cliquer sur la bouée ouvre l'agent ; recliquer le range en bas de l'écran.
        public void Basculer() { if (GetForegroundWindow() == Handle) { WindowState = FormWindowState.Minimized; return; } if (WindowState != FormWindowState.Minimized && Visible && DateTime.Now - _perdu < TimeSpan.FromSeconds(4)) { WindowState = FormWindowState.Minimized; return; } Montrer(); }
        [System.Runtime.InteropServices.DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        DateTime _perdu = DateTime.Now;
        protected override void OnDeactivate(EventArgs e) { base.OnDeactivate(e); _perdu = DateTime.Now; }
        public void Montrer()
        {
            if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
            Activate(); TopMost = true; TopMost = false;
        }

        // L'icône du bureau, une seule fois : si le client la supprime, on ne la remet pas.
        void Raccourci()
        {
            try
            {
                var exe = Application.ExecutablePath;
                var temoin = Path.Combine(Program.Dossier, "raccourci.txt");
                if (exe.StartsWith(Path.GetTempPath(), StringComparison.OrdinalIgnoreCase) || exe.IndexOf("\\Temp\\", StringComparison.OrdinalIgnoreCase) >= 0) return;
                // Installé par OptiPC ou par son installateur : c'est l'installateur qui pose l'icône.
                if (exe.StartsWith(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), StringComparison.OrdinalIgnoreCase)) return;
                var lnk = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Agent virtuel SecureeTech.lnk");
                if (File.Exists(temoin) && File.ReadAllText(temoin) == exe) return;
                dynamic sh = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                dynamic r = sh.CreateShortcut(lnk);
                r.TargetPath = exe; r.WorkingDirectory = Path.GetDirectoryName(exe); r.IconLocation = exe + ",0"; r.Description = "Un souci avec l'ordinateur ? Cliquez ici."; r.Save();
                File.WriteAllText(temoin, exe);
            }
            catch (Exception ex) { Program.Noter("Icône du bureau", ex); }
        }

        async Task Ouvrir()
        {
            try
            {
                CoreWebView2Environment.SetLoaderDllFolderPath(Program.DossierLib);
                try { CoreWebView2Environment.GetAvailableBrowserVersionString(); }
                catch (Exception)
                {
                    if (MessageBox.Show(this, "Il manque un composant de Microsoft (WebView2) sur cet ordinateur.\r\n\r\nVoulez-vous ouvrir la page officielle de Microsoft pour l'installer ? Relancez ensuite l’Agent virtuel SecureeTech.", Text, MessageBoxButtons.YesNo, MessageBoxIcon.Information) == DialogResult.Yes)
                        Lancer("https://developer.microsoft.com/microsoft-edge/webview2/");
                    Close();
                    return;
                }
                _env = await CoreWebView2Environment.CreateAsync(null, Path.Combine(Program.Dossier, "WebView2"));
                await _web.EnsureCoreWebView2Async(_env);
                var c = _web.CoreWebView2;
                c.Settings.AreDevToolsEnabled = false;
                c.Settings.AreDefaultContextMenusEnabled = false;
                c.Settings.IsStatusBarEnabled = false;
                c.Settings.AreBrowserAcceleratorKeysEnabled = false;
                c.Settings.IsGeneralAutofillEnabled = false;
                c.Settings.IsPasswordAutosaveEnabled = false;
                c.AddWebResourceRequestedFilter("*", CoreWebView2WebResourceContext.All);
                c.WebResourceRequested += (s, e) =>
                {
                    // La fenêtre n'affiche que sa propre page : aucun contenu venu d'Internet.
                    var u = new Uri(e.Request.Uri);
                    if (u.Scheme == "data" || u.Scheme == "blob") return;
                    bool page = u.Host == Hote && (u.AbsolutePath == "/" || u.AbsolutePath == "/index.html");
                    e.Response = page
                        ? _env.CreateWebResourceResponse(new MemoryStream(Base.Page()), 200, "OK", "Content-Type: text/html; charset=utf-8\r\nCache-Control: no-store")
                        : _env.CreateWebResourceResponse(null, 404, "Not Found", "");
                };
                c.NavigationStarting += (s, e) => { Uri u; if (!Uri.TryCreate(e.Uri, UriKind.Absolute, out u) || u.Host != Hote) e.Cancel = true; };
                c.NewWindowRequested += (s, e) => e.Handled = true;
                c.WebMessageReceived += Recu;
                c.ProcessFailed += (s, e) => { Program.Noter("Affichage : " + e.ProcessFailedKind); try { if (e.ProcessFailedKind == CoreWebView2ProcessFailedKind.RenderProcessExited) c.Reload(); } catch { } };
                c.Navigate("https://" + Hote + "/index.html");
            }
            catch (Exception ex)
            {
                Program.Noter("Ouverture", ex);
                MessageBox.Show(this, "L’Agent virtuel SecureeTech n'a pas pu s'afficher.\r\n\r\n" + ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
                Close();
            }
        }

        async void Recu(object sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            string n = "0", rep;
            try
            {
                var d = Moteur.Json.Deserialize<Dictionary<string, object>>(e.WebMessageAsJson);
                Func<string, string> v = k => d.ContainsKey(k) && d[k] != null ? Convert.ToString(d[k]) : "";
                n = Convert.ToInt32(d["n"]).ToString();
                string quoi = v("quoi"), id = v("id"), p = v("p");
                if (quoi == "pret") { Base.Prete(); Base.Chercher(); return; }
                if (quoi == "ouvrir") rep = Lancer(id) ? "{\"ok\":true}" : Moteur.Echec("Windows n'a pas pu l'ouvrir.");
                else if (quoi == "journal") { var f = Path.Combine(Program.Dossier, "journal.txt"); rep = Moteur.Json.Serialize(new { ok = true, dit = File.Exists(f) ? File.ReadAllText(f) : "" }); }
                else if (quoi == "bouee") { if (id == "montrer" || id == "cacher") Bouee.Regler(id == "montrer"); rep = Moteur.Json.Serialize(new { ok = true, cachee = Bouee.Cachee }); }
                else if (quoi == "suite") rep = await Task.Run(() => Suites(id, p));
                else if (quoi == "choisir")
                {
                    if (id == "dossier")
                        using (var o = new FolderBrowserDialog { Description = "Choisissez le dossier qui refuse de s'ouvrir", ShowNewFolderButton = false })
                            rep = o.ShowDialog(this) == DialogResult.OK ? Moteur.Json.Serialize(new { ok = true, f = o.SelectedPath }) : "{\"ok\":false}";
                    else using (var o = new OpenFileDialog { Title = "Choisissez le fichier qui pose problème", CheckFileExists = true, DereferenceLinks = true, Filter = "Tous les fichiers|*.*", InitialDirectory = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads") })
                        rep = o.ShowDialog(this) == DialogResult.OK ? Moteur.Json.Serialize(new { ok = true, f = o.FileName }) : "{\"ok\":false}";
                }
                else if (quoi == "garder") { Garder(p); rep = "{\"ok\":true}"; }
                else if (v("adm") == "1") rep = await Task.Run(() => _aide.Appeler(quoi, id, p));
                else rep = await Task.Run(() => _moteur.Value.Appeler(quoi, id, p));
            }
            catch (Exception ex) { Program.Noter("Demande", ex); rep = Moteur.Echec("Une erreur est survenue.", ex.Message); }
            try { _web.CoreWebView2.PostWebMessageAsJson("{\"n\":" + n + ",\"r\":" + rep + "}"); } catch { }
        }

        // Les autres logiciels SecureeTech : liste, ouverture, et message de temps en temps (voir Promo.cs).
        static string Suites(string id, string p)
        {
            Func<SecureeTech.Commun.Logiciel, object> v = x => new { id = x.Id, nom = x.Nom, court = x.Court, titre = x.Titre, texte = SecureeTech.Commun.Promo.Texte(x), bouton = SecureeTech.Commun.Promo.Bouton(x), url = SecureeTech.Commun.Promo.Adresse(x, "agent"), installe = x.Installe, image = Convert.ToBase64String(Program.Ressource("suite." + x.Id + ".png")) };
            if (id == "liste") return Moteur.Json.Serialize(new { ok = true, l = SecureeTech.Commun.Promo.Autres("agent").Select(v).ToArray() });
            if (id == "message") { var x = SecureeTech.Commun.Promo.Choisir("agent", p.Contains("true")); return Moteur.Json.Serialize(new { ok = true, m = x == null ? null : v(x) }); }
            if (id.StartsWith("vu-")) return Moteur.Json.Serialize(new { ok = SecureeTech.Commun.Promo.Afficher(id.Substring(3)) });
            return Moteur.Json.Serialize(new { ok = SecureeTech.Commun.Promo.Lancer(id, "agent") });
        }

        // Remontées pour l'équipe : gardées sur le PC en attendant le serveur.
        static void Garder(string json) { try { File.WriteAllText(Path.Combine(Program.Dossier, "remontees.json"), json); } catch { } }

        // ── ouvrir un endroit de Windows, un site ou un logiciel ──
        static readonly HashSet<string> Permis = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "taskmgr.exe", "devmgmt.msc", "control.exe", "osk.exe", "calc.exe", "mspaint.exe", "notepad.exe", "cttune.exe", "winver.exe", "winword.exe", "excel.exe", "powerpnt.exe", "outlook.exe", "joy.cpl", "rstrui.exe", "explorer.exe", "cleanmgr.exe", "dfrgui.exe" };
        static bool Lancer(string u)
        {
            try
            {
                u = (u ?? "").Trim();
                if (Regex.IsMatch(u, @"^(https?://|ms-settings:|ms-windows-store:|ms-contact-support:|ms-screenclip:|microsoft\.windows\.camera:)[^\s""]*$", RegexOptions.IgnoreCase))
                { Process.Start(new ProcessStartInfo(u) { UseShellExecute = true }); return true; }
                var m = Regex.Match(u, @"^explorer(?:\.exe)? (shell:[\w ]+)$");
                if (m.Success) { Process.Start("explorer.exe", "\"" + m.Groups[1].Value + "\""); return true; }
                m = Regex.Match(u, @"^control (/name Microsoft\.\w+(?: /page \w+)?|(?:desk|mmsys)\.cpl,,@?\w+)$");
                if (m.Success) { Process.Start("control.exe", m.Groups[1].Value); return true; }
                if (Permis.Contains(u)) { Process.Start(new ProcessStartInfo(u) { UseShellExecute = true }); return true; }
                if (u == "OptiPC" || u == "SecureeTech PDF" || u == "SecureeTech Recovery") return Suite(u);
            }
            catch (Exception ex) { Program.Noter("Ouvrir " + u, ex); }
            return false;
        }
        static bool Suite(string nom)
        {
            foreach (var r in new[] { Environment.SpecialFolder.CommonPrograms, Environment.SpecialFolder.Programs, Environment.SpecialFolder.CommonDesktopDirectory, Environment.SpecialFolder.DesktopDirectory })
            {
                var d = Environment.GetFolderPath(r);
                if (!Directory.Exists(d)) continue;
                string l = null;
                try { l = Directory.GetFiles(d, nom + "*.lnk", SearchOption.AllDirectories).FirstOrDefault(); } catch { }
                if (l != null) { Process.Start(new ProcessStartInfo(l) { UseShellExecute = true }); return true; }
            }
            return false;
        }
    }
}
