using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;

namespace AgentVirtuel
{
    /// <summary>Le son de Windows : volume, sorties, volume de chaque logiciel.</summary>
    public static class Son
    {
        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerateur { }
        [ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")] class Politique { }
        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDeviceEnumerator { void EnumAudioEndpoints(int flux, int etat, out IMMDeviceCollection c); [PreserveSig] int GetDefaultAudioEndpoint(int flux, int role, out IMMDevice d); void GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice d); }
        [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDeviceCollection { void GetCount(out int n); void Item(int i, out IMMDevice d); }
        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IMMDevice { void Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); void OpenPropertyStore(int acces, out IPropertyStore s); void GetId([MarshalAs(UnmanagedType.LPWStr)] out string id); void GetState(out int e); }
        [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPropertyStore { void GetCount(out int n); void GetAt(int i, out Cle k); void GetValue(ref Cle k, out Valeur v); }
        [StructLayout(LayoutKind.Sequential)] struct Cle { public Guid g; public int n; }
        [StructLayout(LayoutKind.Sequential)] struct Valeur { public ushort vt, a, b, c; public IntPtr p, q; }
        [DllImport("ole32.dll")] static extern int PropVariantClear(ref Valeur v);
        [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioEndpointVolume { void a(IntPtr p); void b(IntPtr p); void c(out int n); void d(float v, ref Guid g); void SetScalar(float v, ref Guid g); void e(out float v); void GetScalar(out float v); void f(int c, float v, ref Guid g); void h(int c, float v, ref Guid g); void i(int c, out float v); void j(int c, out float v); void SetMute([MarshalAs(UnmanagedType.Bool)] bool m, ref Guid g); void GetMute([MarshalAs(UnmanagedType.Bool)] out bool m); }
        [ComImport, Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPolicyConfig { void a(); void b(); void c(); void d(); void e(); void f(); void g(); void h(); void i(); void j(); void SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role); }
        [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioSessionManager2 { void a(); void b(); void GetSessionEnumerator(out IAudioSessionEnumerator e); }
        [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IAudioSessionEnumerator { void GetCount(out int n); void GetSession(int i, [MarshalAs(UnmanagedType.IUnknown)] out object s); }
        [ComImport, Guid("87CE5498-68D6-44E5-9215-6DA47EF883D8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface ISimpleAudioVolume { void SetMasterVolume(float v, ref Guid g); void GetMasterVolume(out float v); void SetMute([MarshalAs(UnmanagedType.Bool)] bool m, ref Guid g); void GetMute([MarshalAs(UnmanagedType.Bool)] out bool m); }

        static Guid Rien = Guid.Empty;
        static IMMDevice Defaut(int flux)
        {
            IMMDevice d;
            return ((IMMDeviceEnumerator)new Enumerateur()).GetDefaultAudioEndpoint(flux, 1, out d) == 0 ? d : null;
        }
        static object Activer(IMMDevice d, Type t) { if (d == null) throw new InvalidOperationException("DIT:Je ne vois ni haut-parleur ni casque sur cet ordinateur. Vérifiez qu'il est bien branché."); var g = t.GUID; object o; d.Activate(ref g, 23, IntPtr.Zero, out o); return o; }
        static string Nom(IMMDevice d)
        {
            IPropertyStore s; d.OpenPropertyStore(0, out s);
            var k = new Cle { g = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), n = 14 };
            Valeur v; s.GetValue(ref k, out v);
            var r = v.vt == 31 ? Marshal.PtrToStringUni(v.p) : "";
            PropVariantClear(ref v);
            return r;
        }
        /// <param name="flux">0 : sorties, 1 : micros</param>
        public static bool Existe(int flux) { return Defaut(flux) != null; }
        public static string NomDefaut(int flux) { var d = Defaut(flux); return d == null ? "" : Nom(d); }
        public static bool Muet(int flux) { bool m; ((IAudioEndpointVolume)Activer(Defaut(flux), typeof(IAudioEndpointVolume))).GetMute(out m); return m; }
        public static int Volume(int flux) { float v; ((IAudioEndpointVolume)Activer(Defaut(flux), typeof(IAudioEndpointVolume))).GetScalar(out v); return (int)Math.Round(v * 100); }
        public static void Regler(int flux, bool muet, int volume)
        {
            var e = (IAudioEndpointVolume)Activer(Defaut(flux), typeof(IAudioEndpointVolume));
            e.SetMute(muet, ref Rien);
            if (volume >= 0) e.SetScalar(Math.Min(100, volume) / 100f, ref Rien);
        }
        /// <summary>Liste « identifiant|nom » des appareils branchés.</summary>
        public static string[] Liste(int flux)
        {
            IMMDeviceCollection c; ((IMMDeviceEnumerator)new Enumerateur()).EnumAudioEndpoints(flux, 1, out c);
            int n; c.GetCount(out n);
            var l = new List<string>();
            for (int i = 0; i < n; i++) { IMMDevice d; c.Item(i, out d); string id; d.GetId(out id); l.Add(id + "|" + Nom(d)); }
            return l.ToArray();
        }
        public static void Choisir(string id) { var p = (IPolicyConfig)new Politique(); for (int r = 0; r < 3; r++) p.SetDefaultEndpoint(id, r); }
        /// <summary>Nombre de logiciels coupés ; les remet au volume normal si demandé.</summary>
        public static int LogicielsCoupes(bool remettre)
        {
            var m = (IAudioSessionManager2)Activer(Defaut(0), typeof(IAudioSessionManager2));
            IAudioSessionEnumerator e; m.GetSessionEnumerator(out e);
            int n, c = 0; e.GetCount(out n);
            for (int i = 0; i < n; i++)
            {
                object s; e.GetSession(i, out s);
                var v = s as ISimpleAudioVolume; if (v == null) continue;
                float x; bool muet; v.GetMasterVolume(out x); v.GetMute(out muet);
                if (!muet && x > 0.04f) continue;
                c++;
                if (remettre) { v.SetMute(false, ref Rien); v.SetMasterVolume(1f, ref Rien); }
            }
            return c;
        }
    }

    /// <summary>Réglages de Windows qui n'existent pas en PowerShell : aides du clavier, écran, souris, contraste.</summary>
    public static class Win
    {
        [StructLayout(LayoutKind.Sequential)] struct Drapeaux { public int taille, drapeaux; }
        [StructLayout(LayoutKind.Sequential)] struct Filtres { public int taille, drapeaux, a, b, c, d; }
        [StructLayout(LayoutKind.Sequential)] struct Contraste { public int taille, drapeaux; public IntPtr theme; }
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(int a, int b, ref Drapeaux c, int d);
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(int a, int b, ref Filtres c, int d);
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(int a, int b, ref Contraste c, int d);
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(int a, int b, IntPtr c, int d);
        [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool SystemParametersInfo(int a, int b, string c, int d);
        [DllImport("user32.dll")] static extern short GetKeyState(int k);
        [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, int f, UIntPtr x);
        [DllImport("user32.dll")] static extern bool SwapMouseButton(bool b);
        [DllImport("user32.dll")] static extern bool SetDoubleClickTime(int ms);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, int m, IntPtr w, string l, int f, int t, out IntPtr r);
        [DllImport("dnsapi.dll")] static extern int DnsFlushResolverCache();

        /// <summary>Vrai seulement dans la version compilée pour les essais (-p:Essai=true), jamais dans celle des clients.</summary>
#if ESSAI
        public static bool Essai { get { return true; } }
#else
        public static bool Essai { get { return false; } }
#endif
        public static bool AideClavier()
        {
            var s = new Drapeaux { taille = 8 }; SystemParametersInfo(0x3A, 8, ref s, 0);
            var f = new Filtres { taille = 24 }; SystemParametersInfo(0x32, 24, ref f, 0);
            return (s.drapeaux & 1) != 0 || (f.drapeaux & 1) != 0;
        }
        public static void CouperAideClavier()
        {
            var s = new Drapeaux { taille = 8 }; SystemParametersInfo(0x3A, 8, ref s, 0); s.drapeaux &= ~(1 | 4); SystemParametersInfo(0x3B, 8, ref s, 3);
            var f = new Filtres { taille = 24 }; SystemParametersInfo(0x32, 24, ref f, 0); f.drapeaux &= ~(1 | 4); SystemParametersInfo(0x33, 24, ref f, 3);
            var t = new Drapeaux { taille = 8 }; SystemParametersInfo(0x34, 8, ref t, 0); t.drapeaux &= ~(1 | 4); SystemParametersInfo(0x35, 8, ref t, 3);
        }
        public static bool ContrasteActif() { var c = new Contraste { taille = Marshal.SizeOf(typeof(Contraste)) }; SystemParametersInfo(0x42, c.taille, ref c, 0); return (c.drapeaux & 1) != 0; }
        public static void ReglerContraste(bool actif)
        {
            var c = new Contraste { taille = Marshal.SizeOf(typeof(Contraste)) }; SystemParametersInfo(0x42, c.taille, ref c, 0);
            c.drapeaux = actif ? c.drapeaux | 1 : c.drapeaux & ~1; SystemParametersInfo(0x43, c.taille, ref c, 3);
        }
        // Lu dans un fil neuf : un fil déjà ouvert garde l'ancien état de la touche.
        public static bool Verrou(int touche) { bool r = false; var t = new Thread(() => r = (GetKeyState(touche) & 1) != 0); t.Start(); t.Join(); return r; }
        /// <summary>Appuie sur des touches ensemble (codes Windows).</summary>
        public static void Touches(params int[] k)
        {
            foreach (var x in k) keybd_event((byte)x, (byte)(x == 0x90 ? 0x45 : 0), x == 0x90 || x == 0x5B ? 1 : 0, UIntPtr.Zero);
            for (int i = k.Length - 1; i >= 0; i--) keybd_event((byte)k[i], (byte)(k[i] == 0x90 ? 0x45 : 0), (k[i] == 0x90 || k[i] == 0x5B ? 1 : 0) | 2, UIntPtr.Zero);
            Thread.Sleep(150);
        }
        // Animations de Windows : contenu des fenêtres, menus, listes déroulantes, défilement, sélection, bulles, puis réduction des fenêtres.
        static readonly int[] _effets = { 0x1042, 0x1002, 0x1004, 0x1006, 0x1014, 0x1016 };
        [DllImport("user32.dll", SetLastError = true)] static extern bool SystemParametersInfo(int a, int b, ref int c, int d);
        public static string LireEffets()
        {
            var s = ""; foreach (var a in _effets) { int v = 0; SystemParametersInfo(a, 0, ref v, 0); s += v != 0 ? "1" : "0"; }
            var m = new Drapeaux { taille = 8 }; SystemParametersInfo(0x48, 8, ref m, 0); return s + (m.drapeaux != 0 ? "1" : "0");
        }
        public static void MettreEffets(string e)
        {
            for (int i = 0; i < _effets.Length; i++) SystemParametersInfo(_effets[i] + 1, 0, new IntPtr(e[i] == '1' ? 1 : 0), 3);
            var m = new Drapeaux { taille = 8, drapeaux = e[6] == '1' ? 1 : 0 }; SystemParametersInfo(0x49, 8, ref m, 3);
        }
        public static void Souris(int vitesse) { SystemParametersInfo(0x71, 0, new IntPtr(vitesse), 3); }
        public static void Molette(int lignes) { SystemParametersInfo(0x69, lignes, IntPtr.Zero, 3); }
        public static void Boutons(bool inverses) { SwapMouseButton(inverses); }
        public static void DoubleClic(int ms) { SetDoubleClickTime(ms); }
        public static void Pointeurs() { SystemParametersInfo(0x57, 0, IntPtr.Zero, 0); }
        public static void Fond(string image) { SystemParametersInfo(0x14, 0, image, 3); }
        public static void EcranDeVeille(bool actif) { SystemParametersInfo(0x11, actif ? 1 : 0, IntPtr.Zero, 3); }
        // Quels programmes tiennent ce fichier ouvert (Restart Manager de Windows).
        [StructLayout(LayoutKind.Sequential)] struct RmId { public int pid; public System.Runtime.InteropServices.ComTypes.FILETIME debut; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct RmInfo { public RmId p; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string nom; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string service; public int type; public uint etat; public uint session; [MarshalAs(UnmanagedType.Bool)] public bool relance; }
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] static extern int RmStartSession(out uint h, int f, System.Text.StringBuilder cle);
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)] static extern int RmRegisterResources(uint h, uint n, string[] f, uint na, IntPtr a, uint ns, string[] s);
        [DllImport("rstrtmgr.dll")] static extern int RmGetList(uint h, out uint besoin, ref uint n, [In, Out] RmInfo[] l, ref uint raison);
        [DllImport("rstrtmgr.dll")] static extern int RmEndSession(uint h);
        public static int[] QuiUtilise(string f)
        {
            uint h; var r = new List<int>(); if (RmStartSession(out h, 0, new System.Text.StringBuilder(64)) != 0) return r.ToArray();
            try { if (RmRegisterResources(h, 1, new[] { f }, 0, IntPtr.Zero, 0, null) == 0) { uint b, n = 32, x = 0; var l = new RmInfo[32]; if (RmGetList(h, out b, ref n, l, ref x) == 0) for (int i = 0; i < n; i++) r.Add(l[i].p.pid); } } finally { RmEndSession(h); }
            return r.ToArray();
        }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool MoveFileEx(string a, string b, int f);
        public static bool SupprimerAuDemarrage(string f) { return MoveFileEx(f, null, 4); }
        public static void Prevenir(string quoi) { IntPtr r; SendMessageTimeout(new IntPtr(0xffff), 0x1A, IntPtr.Zero, quoi, 2, 3000, out r); }
        public static void ViderDns() { DnsFlushResolverCache(); }

        // ── écran ──
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct Mode
        {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string nom;
            public short v1, v2, taille, extra; public int champs, x, y, orientation, sortie;
            public short couleur, duplex, yres, tt, collate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string forme;
            public short log; public int bits, largeur, hauteur, drap, freq, a, b, c, d, e, f, g, h;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string n, int i, ref Mode m);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettings(ref Mode m, int f);
        static Mode Actuel() { var m = new Mode(); m.taille = (short)Marshal.SizeOf(typeof(Mode)); EnumDisplaySettings(null, -1, ref m); return m; }
        public static int[] Ecran() { var m = Actuel(); return new[] { m.largeur, m.hauteur, m.orientation }; }
        public static bool ReglerEcran(int l, int h)
        {
            var m = Actuel(); m.largeur = l; m.hauteur = h; m.champs = 0x180000;
            return ChangeDisplaySettings(ref m, 2) == 0 && ChangeDisplaySettings(ref m, 1) == 0;
        }
        public static bool Redresser()
        {
            var m = Actuel(); if (m.orientation == 0) return true;
            if (m.orientation % 2 == 1) { var x = m.largeur; m.largeur = m.hauteur; m.hauteur = x; }
            m.orientation = 0; m.champs = 0x180080;
            return ChangeDisplaySettings(ref m, 1) == 0;
        }
    }
}
