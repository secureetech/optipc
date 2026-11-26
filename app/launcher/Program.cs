using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;

namespace OptiPCDemarrage
{
    // Lanceur d'OptiPC a l'ouverture de session Windows.
    //
    // OptiPC demande les droits administrateur : inscrit directement dans la cle Run,
    // Windows le bloquerait (ou afficherait une fenetre de confirmation) a chaque demarrage.
    // Ce petit lanceur, sans droits, est inscrit dans la cle Run (il apparait donc dans
    // Gestionnaire des taches > Applications de demarrage, ou le client peut le desactiver)
    // et demarre la tache planifiee « OptiPC », qui lance OptiPC avec les droits, sans fenetre.
    //
    // Il sert aussi au clic droit « Suppression forcée avec OptiPC » de l'Explorateur :
    // il note le fichier choisi dans la file d'attente d'OptiPC (qui demande confirmation
    // avant de supprimer), sans fenetre de confirmation Windows a chaque clic.
    internal static class Program
    {
        const string NomTache = "OptiPC";
        const int AttenteMaxMs = 45000;
        const int PasMs = 3000;
        const int EssaisLancement = 3;

        static int Main(string[] args)
        {
            if (args.Length >= 2 && string.Equals(args[0], "-SupprimerDeForce", StringComparison.OrdinalIgnoreCase))
                return DemanderSuppression(args[1]);

            // La tache planifiee a peut-etre deja demarre OptiPC a l'ouverture de session.
            if (AttendreOptiPC(AttenteMaxMs)) return 0;
            for (int i = 0; i < EssaisLancement; i++)
            {
                LancerTache();
                if (AttendreOptiPC(15000)) return 0;
            }
            return 1;
        }

        // Clic droit de l'Explorateur : un lancement par fichier selectionne.
        static int DemanderSuppression(string chemin)
        {
            if (string.IsNullOrWhiteSpace(chemin)) return 1;
            if (!Deposer(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), chemin)
                && !Deposer(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), chemin)) return 1;
            if (OptiPCLance()) return 0; // OptiPC lit sa file d'attente chaque seconde
            for (int i = 0; i < EssaisLancement; i++)
            {
                LancerTache();
                if (AttendreOptiPC(15000)) return 0;
            }
            // Tache planifiee absente : lancement direct (Windows demande alors confirmation).
            try
            {
                var exe = Path.Combine(Path.GetDirectoryName(Process.GetCurrentProcess().MainModule.FileName), "OptiPC.exe");
                Process.Start(new ProcessStartInfo(exe) { UseShellExecute = true });
                return 0;
            }
            catch { return 1; }
        }

        static bool Deposer(string racine, string chemin)
        {
            try
            {
                var dossier = Path.Combine(racine, "OptiPC", "a-supprimer");
                Directory.CreateDirectory(dossier);
                File.WriteAllText(Path.Combine(dossier, Guid.NewGuid().ToString("N") + ".txt"), chemin, new System.Text.UTF8Encoding(false));
                return true;
            }
            catch { return false; }
        }

        static bool OptiPCLance()
        {
            int session = Process.GetCurrentProcess().SessionId;
            return Process.GetProcessesByName("OptiPC").Any(p =>
            {
                try { return p.SessionId == session; } catch { return false; }
            });
        }

        static bool AttendreOptiPC(int delaiMs)
        {
            var fin = DateTime.UtcNow.AddMilliseconds(delaiMs);
            while (true)
            {
                if (OptiPCLance()) return true;
                if (DateTime.UtcNow >= fin) return false;
                Thread.Sleep(PasMs);
            }
        }

        static void LancerTache()
        {
            try
            {
                var psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "schtasks.exe"),
                                               "/run /tn \"" + NomTache + "\"")
                {
                    CreateNoWindow = true,
                    UseShellExecute = false,
                    WindowStyle = ProcessWindowStyle.Hidden
                };
                using (var p = Process.Start(psi)) { p.WaitForExit(15000); }
            }
            catch { }
        }
    }
}
