using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace AgentVirtuel
{
    /// <summary>
    /// La bouée posée sur la barre des tâches (AgentVirtuel.exe -bouee, lancé à l'ouverture de Windows).
    /// Windows 11 n'accepte plus de barre d'outils : c'est une petite fenêtre transparente, gardée au-dessus de la barre.
    /// À gauche quand la place est libre (Windows 11, icônes au centre), sinon à côté de l'heure.
    /// </summary>
    internal sealed class Bouee : Form
    {
        static readonly string Fichier = Path.Combine(Program.Dossier, "bouee.txt");
        const string Fin = "Local\\AgentVirtuel_BoueeFin";

        public static string Etat { get { try { return File.Exists(Fichier) ? File.ReadAllText(Fichier).Trim() : ""; } catch { return ""; } } }
        static void Noter(string e) { try { File.WriteAllText(Fichier, e); } catch { } }
        public static bool Cachee { get { return Etat == "cachee"; } }
        /// <summary>Depuis la fenêtre de l'agent : afficher ou cacher.</summary>
        public static void Regler(bool montrer)
        {
            Noter(montrer ? "" : "cachee");
            if (!montrer) { try { using (var e = EventWaitHandle.OpenExisting(Fin)) e.Set(); } catch { } return; }
            Process.Start(new ProcessStartInfo(Application.ExecutablePath, "-bouee") { UseShellExecute = false });
        }

        public static void Lancer()
        {
            if (Cachee) return;
            bool premier;
            using (var m = new Mutex(true, "Local\\AgentVirtuel_Bouee", out premier))
            {
                if (!premier) return;
                Application.EnableVisualStyles();
                Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
                Application.ThreadException += (s, e) => Program.Noter("Bouée", e.Exception);
                using (var fin = new EventWaitHandle(false, EventResetMode.AutoReset, Fin))
                using (var b = new Bouee())
                {
                    var t = new Thread(() => { fin.WaitOne(); try { b.BeginInvoke(new Action(b.Close)); } catch { } }) { IsBackground = true };
                    b.Shown += (s, e) => t.Start();
                    Application.Run(b);
                }
                GC.KeepAlive(m);
            }
        }

        readonly Image _image;
        readonly System.Windows.Forms.Timer _t = new System.Windows.Forms.Timer { Interval = 700 };
        readonly ToolTip _bulle = new ToolTip { InitialDelay = 300 };
        readonly ContextMenuStrip _menu = new ContextMenuStrip { Font = new Font("Segoe UI", 11.5f), ShowImageMargin = false };
        Rectangle _place; bool _dessus, _visible;

        Bouee()
        {
            using (var s = new MemoryStream(Program.Ressource("bouee.png"))) _image = new Bitmap(Image.FromStream(s));
            FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual;
            Text = "Bouée de l'Agent virtuel"; AccessibleName = "Ouvrir l'Agent virtuel SecureeTech"; Cursor = Cursors.Hand; Size = new Size(1, 1); Location = new Point(-100, -100);
            _bulle.SetToolTip(this, "Un souci avec l'ordinateur ? Cliquez ici.");
            _menu.Items.Add("Ouvrir l'Agent virtuel", null, (s, e) => Ouvrir());
            _menu.Items.Add("Mettre de l'autre côté", null, (s, e) => { Noter(_aGauche ? "droite" : ""); Placer(); });
            _menu.Items.Add(new ToolStripSeparator());
            _menu.Items.Add("Ne plus afficher la bouée ici", null, (s, e) =>
            {
                Noter("cachee"); Close();
                MessageBox.Show("La bouée est enlevée de la barre des tâches.\r\n\r\nPour la remettre : ouvrez l'Agent virtuel, puis cliquez en bas sur « Afficher la bouée ».", "Agent virtuel SecureeTech", MessageBoxButtons.OK, MessageBoxIcon.Information);
            });
            _menu.Opening += (s, e) => _menu.Items[1].Visible = _libre;
            foreach (ToolStripItem i in _menu.Items) i.Padding = new Padding(6, 6, 14, 6);
            _t.Tick += (s, e) => Placer();
            Shown += (s, e) => { Placer(); _t.Start(); };
        }

        // jamais le focus : cliquer sur la bouée ne dérange pas la fenêtre en cours
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams { get { var c = base.CreateParams; c.ExStyle |= 0x08000000 | 0x80 | 0x80000 | 0x8; return c; } }

        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); _dessus = true; Dessiner(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); _dessus = false; Dessiner(); }
        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            if (e.Button == MouseButtons.Left) Ouvrir();
            else if (e.Button == MouseButtons.Right) { SetForegroundWindow(Handle); _menu.Show(new Point(_place.Left, _place.Top - 6), ToolStripDropDownDirection.AboveRight); }
        }
        static void Ouvrir() { try { Process.Start(new ProcessStartInfo(Application.ExecutablePath) { UseShellExecute = false }); } catch (Exception ex) { Program.Noter("Bouée", ex); } }

        bool _aGauche, _libre;
        void Placer()
        {
            try
            {
                var barre = FindWindow("Shell_TrayWnd", null); RECT r;
                int etat; bool plein = SHQueryUserNotificationState(out etat) == 0 && (etat == 3 || etat == 4 || etat == 2 && PleinEcran());
                if (barre == IntPtr.Zero || !GetWindowRect(barre, out r) || plein || !IsWindowVisible(barre)) { Cacher(); return; }
                int l = r.d - r.g, h = r.b - r.h; var ecran = Screen.FromHandle(barre).Bounds;
                var vu = Rectangle.Intersect(ecran, Rectangle.FromLTRB(r.g, r.h, r.d, r.b));
                bool cote = h > l; float z = Echelle(barre);
                if ((cote ? vu.Width : vu.Height) < 20 * z) { Cacher(); return; }   // barre masquée automatiquement
                int t = (int)Math.Min((cote ? l : h) - 6 * z, 40 * z), x, y;
                RECT q; var heure = FindWindowEx(barre, IntPtr.Zero, "TrayNotifyWnd", null);
                q = r; bool aHeure = heure != IntPtr.Zero && GetWindowRect(heure, out q);
                if (cote) { _aGauche = false; x = r.g + (l - t) / 2; y = (aHeure ? q.h : r.b - (int)(120 * z)) - t - (int)(6 * z); }
                else
                {
                    // à gauche seulement si la place est libre : barre centrée de Windows 11, après sa météo
                    _libre = Onze && Reg("TaskbarAl", 1) == 1; _aGauche = _libre && Etat != "droite";
                    x = _aGauche ? r.g + (int)((Reg("TaskbarDa", 1) == 1 ? 190 : 12) * z) : (aHeure ? q.g : r.d - (int)(260 * z)) - t - (int)(8 * z);
                    y = r.h + (h - t) / 2;
                }
                var p = new Rectangle(x, y, t, t);
                if (p != _place || !_visible) { _place = p; _visible = true; Dessiner(); }
                SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x1 | 0x2 | 0x10 | 0x40);
            }
            catch (Exception ex) { _t.Interval = 5000; Program.Noter("Bouée", ex); }
        }
        void Cacher() { if (!_visible) return; _visible = false; ShowWindow(Handle, 0); }

        static bool PleinEcran()
        {
            var f = GetForegroundWindow(); RECT r; if (f == IntPtr.Zero || f == GetShellWindow() || !GetWindowRect(f, out r)) return false;
            var c = new System.Text.StringBuilder(64); GetClassName(f, c, 64); var n = c.ToString(); if (n == "WorkerW" || n == "Progman" || n == "Shell_TrayWnd") return false;
            return Rectangle.FromLTRB(r.g, r.h, r.d, r.b).Contains(Screen.PrimaryScreen.Bounds);
        }
        static bool Onze { get { try { using (var k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion")) return int.Parse((string)k.GetValue("CurrentBuildNumber")) >= 22000; } catch { return false; } } }
        static int Reg(string n, int defaut) { try { using (var k = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced")) return Convert.ToInt32(k.GetValue(n, defaut)); } catch { return defaut; } }
        static float Echelle(IntPtr h) { try { var d = GetDpiForWindow(h); return d > 0 ? d / 96f : 1; } catch { return 1; } }

        // image avec de vrais bords transparents
        void Dessiner()
        {
            if (!_visible || _place.Width < 8) return;
            using (var b = new Bitmap(_place.Width, _place.Height, PixelFormat.Format32bppPArgb))
            {
                using (var g = Graphics.FromImage(b))
                {
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.PixelOffsetMode = PixelOffsetMode.HighQuality; g.SmoothingMode = SmoothingMode.AntiAlias;
                    using (var fond = new SolidBrush(Color.FromArgb(_dessus ? 70 : 2, 255, 255, 255))) g.FillEllipse(fond, 0, 0, b.Width - 1, b.Height - 1);
                    float m = _dessus ? 0 : b.Width * 0.05f; g.DrawImage(_image, m, m, b.Width - 2 * m, b.Height - 2 * m);
                }
                IntPtr ec = GetDC(IntPtr.Zero), dc = CreateCompatibleDC(ec), bm = b.GetHbitmap(Color.FromArgb(0)), av = SelectObject(dc, bm);
                try
                {
                    var o = new POINT(); var p = new POINT { x = _place.X, y = _place.Y }; var s = new POINT { x = b.Width, y = b.Height };
                    var f = new BLEND { op = 0, flags = 0, alpha = 255, format = 1 };
                    UpdateLayeredWindow(Handle, ec, ref p, ref s, dc, ref o, 0, ref f, 2);
                }
                finally { SelectObject(dc, av); DeleteObject(bm); DeleteDC(dc); ReleaseDC(IntPtr.Zero, ec); }
            }
        }

        [StructLayout(LayoutKind.Sequential)] struct RECT { public int g, h, d, b; }
        [StructLayout(LayoutKind.Sequential)] struct POINT { public int x, y; }
        [StructLayout(LayoutKind.Sequential, Pack = 1)] struct BLEND { public byte op, flags, alpha, format; }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, string n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
        [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int n);
        [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int l, int t, uint f);
        [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern IntPtr GetShellWindow();
        [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr d);
        [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr e, ref POINT p, ref POINT s, IntPtr d, ref POINT o, int c, ref BLEND b, int f);
        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr d);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr d);
        [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr d, IntPtr o);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
        [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int e);
    }
}
