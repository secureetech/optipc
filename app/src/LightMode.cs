using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;

namespace OptiPC
{
    /// <summary>
    /// Mode « PC léger » (11/12/2026) : sur un ordinateur modeste, OptiPC se fait tout petit
    /// pour ne jamais figer ni planter le PC.
    ///  - Réglage : Automatique (par défaut) / Toujours / Jamais (fichier pc-leger.txt).
    ///  - Automatique : actif si le PC a 4 Go de mémoire ou moins, ou 2 cœurs ou moins,
    ///    ou si la surveillance voit la mémoire du PC saturée ou OptiPC trop gourmand.
    ///  - Actif : OptiPC passe en priorité « inactive » et n'utilise qu'un seul cœur,
    ///    l'interface coupe ses animations et ralentit ses graphiques.
    ///  - Ce bridage ne commence qu'une fois le moteur démarré (17/12/2026) : appliqué dès
    ///    le lancement, il rendait le démarrage interminable sur les PC modestes.
    /// </summary>
    internal static class LightMode
    {
        static readonly string ModeFile = Path.Combine(Log.DataDir, "pc-leger.txt");
        static bool _watchdogHit;
        static int _strikes;
        static TimeSpan _lastCpu;
        static DateTime _lastSample = DateTime.MinValue;
        static volatile bool _engineStarted;

        /// <summary>Le moteur a démarré : le bridage du mode léger peut s'appliquer.</summary>
        public static void EngineStarted() { _engineStarted = true; Apply(); }

        public static string Mode
        {
            get
            {
                try { var m = File.ReadAllText(ModeFile).Trim().ToLowerInvariant(); if (m == "on" || m == "off") return m; } catch { }
                return "auto";
            }
            set
            {
                var m = value == "on" || value == "off" ? value : "auto";
                try { File.WriteAllText(ModeFile, m); } catch { }
                Apply();
            }
        }

        public static double RamGb { get { var m = Mem(); return m == null ? 0 : m.ullTotalPhys / 1073741824.0; } }
        public static int Cores { get { return Environment.ProcessorCount; } }
        public static bool WeakPc { get { var r = RamGb; return (r > 0 && r <= 4.2) || Cores <= 2; } }

        public static bool Active
        {
            get
            {
                var m = Mode;
                if (m == "on") return true;
                if (m == "off") return false;
                return WeakPc || _watchdogHit;
            }
        }

        public static string Reason
        {
            get
            {
                if (Mode == "on") return "Activé dans les paramètres";
                if (Mode == "off") return "";
                if (WeakPc) return "PC modeste détecté (" + Math.Round(RamGb, 1) + " Go de mémoire, " + Cores + " cœur" + (Cores > 1 ? "s" : "") + ")";
                if (_watchdogHit) return "Activé automatiquement : PC très chargé";
                return "";
            }
        }

        /// <summary>Priorité et cœurs utilisés par OptiPC selon le mode.</summary>
        public static void Apply()
        {
            try
            {
                var p = Process.GetCurrentProcess();
                if (Active && _engineStarted)
                {
                    p.PriorityClass = ProcessPriorityClass.Idle;
                    // Un seul cœur pour OptiPC : les autres restent libres pour le client.
                    if (Cores >= 2) p.ProcessorAffinity = (IntPtr)1;
                }
                else
                {
                    p.PriorityClass = ProcessPriorityClass.BelowNormal;
                    p.ProcessorAffinity = (IntPtr)(Cores >= 64 ? -1L : (1L << Cores) - 1);
                }
            }
            catch (Exception ex) { Log.Error("Mode PC leger", ex); }
        }

        /// <summary>
        /// Surveillance, appelée chaque seconde : un échantillon toutes les 5 s. Si pendant 30 s
        /// la mémoire du PC est saturée (92 % ou plus) ou qu'OptiPC prend plus de 60 % du
        /// processeur, le mode léger s'active (en mode Automatique) jusqu'à la fermeture d'OptiPC.
        /// </summary>
        public static void Watch()
        {
            try
            {
                var now = DateTime.Now;
                if ((now - _lastSample).TotalSeconds < 5) return;
                var cpu = Process.GetCurrentProcess().TotalProcessorTime;
                bool first = _lastSample == DateTime.MinValue;
                double pct = first ? 0 : (cpu - _lastCpu).TotalMilliseconds / ((now - _lastSample).TotalMilliseconds * Cores) * 100.0;
                _lastCpu = cpu; _lastSample = now;
                if (first || _watchdogHit || Mode != "auto" || WeakPc) return;
                var m = Mem();
                bool heavy = (m != null && m.dwMemoryLoad >= 92) || pct >= 60;
                _strikes = heavy ? _strikes + 1 : 0;
                if (_strikes >= 6)
                {
                    _watchdogHit = true;
                    Log.Write("Mode PC leger active automatiquement (memoire " + (m == null ? "?" : m.dwMemoryLoad + " %") + ", OptiPC " + Math.Round(pct) + " %)");
                    Apply();
                }
            }
            catch { }
        }

        public static object Info()
        {
            return new { mode = Mode, active = Active, reason = Reason, weak = WeakPc, ramGb = Math.Round(RamGb, 1), cores = Cores };
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        sealed class MEMORYSTATUSEX
        {
            public uint dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
            public uint dwMemoryLoad;
            public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile, ullTotalVirtual, ullAvailVirtual, ullAvailExtendedVirtual;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX lpBuffer);

        static MEMORYSTATUSEX Mem()
        {
            try { var m = new MEMORYSTATUSEX(); return GlobalMemoryStatusEx(m) ? m : null; } catch { return null; }
        }
    }
}
